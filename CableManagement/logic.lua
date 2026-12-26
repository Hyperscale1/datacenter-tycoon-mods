-- Cable Management logic (reloadable). Globals from main.lua: DCT, CFG, STATE, MOD_DIR, COOP.
local M = { VERSION = "1.1.0" }

-- Floor shelves (cable and pipe). Wall shelves are not stacked (design decision, 12.12.2026).
local STACK_DEFS = {
  "/Game/DCT/Data/DA_Build_CableShelf.DA_Build_CableShelf",
  "/Game/DCT/Data/DA_Build_CableShelf_1x1.DA_Build_CableShelf_1x1",
  "/Game/DCT/Data/DA_Build_PipeShelf.DA_Build_PipeShelf",
  "/Game/DCT/Data/DA_Build_PipeShelf_1x1.DA_Build_PipeShelf_1x1",
}
local SHELF_HEIGHT = 48          -- FootprintExtent.Z 24 * 2 (measured)
local SHELF_CLASSES = { "DCTCableShelf", "DCTPipeShelf" }
local shelves_below      -- defined further down

local EDIT_RESULT = { [0] = "Ok", "NotFound", "NoCable", "NotAllowed", "LockedByOther", "Stale",
  "TooManyPoints", "BadPoint", "OutOfReach", "PointBlocked", "NoWay", "SearchLimit", "TooLong",
  "FoldsBack", "NoChange", "ShelfFull", "NoShelf" }
local EDIT_OP = { [0] = "SetCorners", "MoveCorner", "MoveRun", "InsertCorner", "DeleteCorner",
  "Straighten", "AutoRoute", "Undo", "ShelfOn", "ShelfOff", "UndoToAuto" }
local KIND = { [0] = "Power", "Cooling", "Data", "Water", "Drain", "MV", "HV" }

-- Targets are kept as names, never as objects. Data assets are unloaded and
-- reloaded between worlds (only 2 of 4 shelf definitions exist right after a game
-- start), and writing to a stale one crashed the game twice on loading a save
-- (12.12.2026, 17:51 and 17:57: access violation in UE4SS).
local CABLE = { kind = "settings", name = "DCTCableSettings" }
local function asset(path) return { kind = "asset", name = path } end

local function resolve(t)
  if t.kind == "settings" then return DCT.settings(t.name) end
  return DCT.object(t.name)
end

local function key_of(t, path) return t.kind .. ":" .. t.name .. "|" .. path end

STATE.originals = STATE.originals or {}   -- key -> { t, path, value }
STATE.order = STATE.order or {}

-- Sets a value and remembers the game's original once. False if not loaded.
local function set(t, path, value)
  local obj = resolve(t)
  if not obj then return false end
  local k = key_of(t, path)
  if STATE.originals[k] == nil then
    STATE.originals[k] = { t = t, path = path, value = DCT.get(obj, path) }
    STATE.order[#STATE.order + 1] = k
  end
  DCT.set(obj, path, value)
  return true
end

local function original(t, path)
  local o = STATE.originals[key_of(t, path)]
  if o then return o.value end
  return DCT.get(resolve(t), path)
end

-- Arrays: the original is kept as a plain Lua list and written back element-wise.
STATE.arrays = STATE.arrays or {}   -- key -> { t, path, list }

local function read_list(arr)
  local t = {}
  arr:ForEach(function(i, e) t[#t + 1] = e:get() end)
  return t
end

local function write_list(arr, list)
  arr:Empty()
  for i, v in ipairs(list) do arr[i] = v end
end

local function set_array(t, path, list)
  local obj = resolve(t)
  if not obj then return false end
  local k = key_of(t, path)
  local arr = DCT.get(obj, path)
  if STATE.arrays[k] == nil then STATE.arrays[k] = { t = t, path = path, list = read_list(arr) } end
  write_list(arr, list)
  return true
end

local function original_list(t, path)
  local o = STATE.arrays[key_of(t, path)]
  if o then return o.list end
  return read_list(DCT.get(resolve(t), path))
end

-- Limits (1.0.2) ------------------------------------------------------------------
-- The DCT Launcher only offers these ranges (mod.json "settings"), but config.json can be
-- edited by hand. A 40 cm lane crashed the game (12.12.2026), so the lane is never wider
-- than the shelf cell. Only these DCTCableSettings values are changed, nothing else.
local CABLE_LIMITS = {
  ShelfLaneWidth = { lo = 20, hi = 25, default = 25 },  -- game: 20
  BundleGap = { lo = 0, hi = 0.4, default = 0 },        -- game: 0.4
}
local MAX_STACK = 2   -- only 2 was tested: the game draws cables on the lowest and the top shelf only

local function limited(name, raw, lo, hi, default, whole)
  local v = tonumber(raw)
  if v == nil or v ~= v then
    DCT.warn("config %s = %s is not a number, using %s", name, tostring(raw), tostring(default))
    return default
  end
  local c = math.min(hi, math.max(lo, v))
  if whole then c = math.floor(c + 0.5) end
  if c ~= v then
    DCT.warn("config %s = %s is not allowed (%s..%s%s), using %s", name, tostring(v), tostring(lo), tostring(hi),
      whole and ", whole numbers" or "", tostring(c))
  end
  return c
end

-- Checks config values without touching the game (also called by dev probes).
function M.checked(cfg)
  local out = { cable_values = {} }
  local vals = cfg.cable_values
  if vals ~= nil and type(vals) ~= "table" then
    DCT.warn("config cable_values is not a table, ignored")
    vals = nil
  end
  for name, raw in pairs(vals or {}) do
    local lim = CABLE_LIMITS[name]
    if lim then
      out.cable_values[name] = limited("cable_values." .. tostring(name), raw, lim.lo, lim.hi, lim.default)
    else
      DCT.warn("config cable_values.%s is not supported, ignored", tostring(name))
    end
  end
  out.max_stack = cfg.max_stack == nil and MAX_STACK or limited("max_stack", cfg.max_stack, 1, MAX_STACK, MAX_STACK, true)
  return out
end

-- Writes the checked values back into CFG: the rest of the module sees valid values, and
-- each correction is logged once per load of config.json (not on every apply).
local function check_config()
  local c = M.checked(CFG)
  CFG.cable_values, CFG.max_stack = c.cable_values, c.max_stack
end

-- Part 1: more cables -----------------------------------------------------------
local function apply_cables(log)
  local s = resolve(CABLE)
  if not s then log[#log + 1] = "DCTCableSettings not found"; return end
  local vals = CFG.cable_values or {}
  local keys = {}
  for k in pairs(vals) do if CABLE_LIMITS[k] then keys[#keys + 1] = k end end
  table.sort(keys)
  for _, path in ipairs(keys) do
    local lim = CABLE_LIMITS[path]
    local value = math.min(lim.hi, math.max(lim.lo, tonumber(vals[path]) or lim.default))
    local orig = original(CABLE, path)
    set(CABLE, path, value)
    log[#log + 1] = string.format("%s %s -> %s", path, tostring(orig), tostring(DCT.get(s, path)))
  end
end

-- Part 2: stacking ---------------------------------------------------------------
-- Measured 12.12.2026: the build aim trace runs on Visibility (channel 3), and a
-- floor shelf's "Bounds" box ignores Visibility, so the aim passes through the
-- shelf to the floor. Shelves are WorldDynamic, and only WorldStatic counts as
-- ground. So: Bounds blocks Visibility, and floor shelves need no ground.
local VIS, BLOCK = 3, 2
STATE.coll = STATE.coll or {}   -- actor full name -> { orig, cur } (no object references)

-- Removed shelves stay a moment with bGone = true (shrink effect) before they are
-- destroyed; they are skipped (crash 12.12.2026 18:17:48 right after a removal).
-- 1.0.3: the 1x1 floor shelves have classes of their own (BP_DCT_CableShelf_1x1_C seen in game build 27393617;
-- BP_DCT_PipeShelf_1x1_C by the same naming, not seen); before, the mod did not count them as floor shelves.
local FLOOR_SHELF_CLASS = { BP_DCT_CableShelf_C = true, BP_DCT_PipeShelf_C = true,
  BP_DCT_CableShelf_1x1_C = true, BP_DCT_PipeShelf_1x1_C = true }
local function is_floor_shelf(a)
  local ok, cls = pcall(function() return a:GetClass():GetFName():ToString() end)
  if not (ok and FLOOR_SHELF_CLASS[cls]) then return false end
  local okg, gone = pcall(function() return a.bGone end)
  return okg and gone ~= true
end

-- Height limit (measured 12.12.2026: switching bAllowStacking off while aiming
-- did not stop a 4th shelf). Instead the top shelf of a full column does not
-- block Visibility: the aim passes through it, so there is nothing to build on.
-- Every floor shelf with fewer than max_stack-1 shelves below it is aimable.
local function max_stack() return math.min(MAX_STACK, math.max(1, math.floor(tonumber(CFG.max_stack) or 2))) end

local function all_floor_shelves()
  local out, seen = {}, {}
  for _, cls in ipairs(SHELF_CLASSES) do
    for _, a in ipairs(DCT.find_all(cls)) do
      local full = a:GetFullName()
      if not seen[full] and is_floor_shelf(a) then
        seen[full] = true
        local ok, l = pcall(function() return a:K2_GetActorLocation() end)
        if ok then out[#out + 1] = { actor = a, full = full, x = l.X, y = l.Y, z = l.Z } end
      end
    end
  end
  return out
end

local function count_below(list, s)
  local n = 0
  for _, o in ipairs(list) do
    if o ~= s and math.abs(o.x - s.x) < 13 and math.abs(o.y - s.y) < 13 and o.z < s.z - 1 then n = n + 1 end
  end
  return n
end

shelves_below = function(x, y, z)
  return count_below(all_floor_shelves(), { x = x, y = y, z = z })
end

-- Shelf components belong to one world. After loading another save they are
-- gone, and touching them crashes the game (measured 12.12.2026, 17:51: access
-- violation in UE4SS). So the list is dropped untouched when the world changes.
local function world_id()
  local gs = DCT.game_state()
  if not gs then return nil end
  local ok, n = pcall(function() return gs:GetFullName() end)
  return ok and n or nil
end

local function check_world()
  local w = world_id()
  if w == nil then return false end
  if STATE.coll_world ~= w then
    STATE.coll = {}
    STATE.coll_world = w
    STATE.aim_mode = false
  end
  return true
end

-- Sets each floor shelf's Visibility response by the rule above.
local function refresh_aim()
  if not check_world() then return 0, 0, 0 end
  local list = all_floor_shelves()
  local aimable, tops = 0, 0
  local alive = {}
  for _, s in ipairs(list) do
    alive[s.full] = true
    local c = s.actor.Bounds
    if c and c:IsValid() then
      local e = STATE.coll[s.full]
      if not e then
        e = { orig = c:GetCollisionResponseToChannel(VIS) }
        STATE.coll[s.full] = e
      end
      local want = (STATE.aim_mode and count_below(list, s) < max_stack() - 1) and BLOCK or e.orig
      if e.cur ~= want then
        c:SetCollisionResponseToChannel(VIS, want)
        e.cur = want
      end
      if want == BLOCK then aimable = aimable + 1 else tops = tops + 1 end
    end
  end
  for full in pairs(STATE.coll) do
    if not alive[full] then STATE.coll[full] = nil end   -- removed shelves
  end
  return aimable, tops, #list
end

-- Measured 12.12.2026: right after a game start only 2 of the 4 floor shelf
-- definitions are loaded; the others appear later. Missing ones are retried.
local function apply_defs()
  local n = 0
  for _, p in ipairs(STACK_DEFS) do
    local d = DCT.object(p)
    if d then
      if DCT.get(d, "Placement.bAllowStacking") ~= true or DCT.get(d, "Placement.bSupportsBuilding") ~= true
        or (CFG.stack_no_ground ~= false and DCT.get(d, "Placement.bRequireGround") ~= false) then
        local t = asset(p)
        set(t, "Placement.bAllowStacking", true)
        set(t, "Placement.bSupportsBuilding", true)
        if CFG.stack_no_ground ~= false then set(t, "Placement.bRequireGround", false) end
      end
      n = n + 1
    end
  end
  STATE.defs_found = n
  return n
end

-- Measured 12.12.2026: cables are drawn at the nearest height the game knows
-- (floor shelf levels 6/22/38, wall shelves at 94/204 + those levels). A lifted
-- cable at 70.6 cm was drawn at ~102 (wall shelf 94 + 6). So the heights of the
-- upper shelves are added as wall shelf heights (48 cm per shelf).
-- Appended, not sorted (0.11.0): the game keys wall shelf cable levels by the INDEX
-- in this list (slot 6 + 3*index). Sorting 48 to the front shifted the slots of wall
-- shelves that had registered while loading (94 cm = index 0) onto the 48 cm entry.
-- The code patch patches/tower_levels.json gives raised floor shelves the slots of the
-- 48 cm entry, so it must be in the list before a save loads (see M.early_heights).
local function apply_wall_heights(log)
  if CFG.stack_wall_heights == false then return end
  local base = original_list(CABLE, "WallShelfHeights")
  local seen, list = {}, {}
  for _, h in ipairs(base) do seen[h] = true; list[#list + 1] = h end
  for k = 1, max_stack() - 1 do
    local h = SHELF_HEIGHT * k
    if not seen[h] then seen[h] = true; list[#list + 1] = h end
  end
  if not set_array(CABLE, "WallShelfHeights", list) then
    log[#log + 1] = "WallShelfHeights: settings not loaded"
    return
  end
  log[#log + 1] = "WallShelfHeights " .. table.concat(base, ",") .. " -> " .. table.concat(read_list(resolve(CABLE).WallShelfHeights), ",")
end

local function apply_stacking(log)
  local n = apply_defs()
  -- Cable levels of stacked shelves: the shelf's own levels repeated every 48 cm.
  if CFG.stack_levels == true then
    local cs = resolve(CABLE)
    local base = original_list(CABLE, "ShelfLevelHeights")
    local levels = {}
    for k = 0, max_stack() - 1 do
      for _, h in ipairs(base) do levels[#levels + 1] = h + SHELF_HEIGHT * k end
    end
    set_array(CABLE, "ShelfLevelHeights", levels)
    log[#log + 1] = "ShelfLevelHeights " .. table.concat(base, ",") .. " -> " .. table.concat(read_list(cs.ShelfLevelHeights), ",")
    for _, path in ipairs(CFG.stack_level_levers or {}) do
      if CABLE_LIMITS[path] then
        DCT.warn("stack_level_levers: %s is limited, ignored", tostring(path))
      else
        local orig = original(CABLE, path)
        set(CABLE, path, orig * max_stack())
        log[#log + 1] = string.format("%s %s -> %s", path, tostring(orig), tostring(DCT.get(cs, path)))
      end
    end
  end
  apply_wall_heights(log)
  STATE.aim_mode = false
  local ok, aimable, tops = pcall(refresh_aim)
  if not ok then log[#log + 1] = "refresh_aim: " .. tostring(aimable); aimable, tops = 0, 0 end
  if not STATE.spawn_hooked then
    STATE.spawn_hooked = true
    -- 1.0.3: shelves that appear close together are handled together, once. Loading a save spawns
    -- every shelf of it; handled one by one, each shelf looked at all shelves three times (cost grows
    -- with the square of the shelves, and DCT ModKit 0.5.1 and newer checks every object it finds).
    -- Only names are kept, never the objects (they must not be held over a wait).
    for _, cls in ipairs(SHELF_CLASSES) do
      pcall(DCT.on_spawn, cls, function(a)
        local ok, full = pcall(function() return a:GetFullName() end)
        if not ok then return end
        STATE.spawned = STATE.spawned or {}
        STATE.spawned[#STATE.spawned + 1] = full
        -- One timer per batch. A timer that never came back is given up after 5 s.
        if STATE.spawn_timer_at and os.time() - STATE.spawn_timer_at < 5 then return end
        STATE.spawn_timer_at = os.time()
        DCT.after(300, function()
          STATE.spawn_timer_at = nil
          local names = STATE.spawned or {}
          STATE.spawned = {}
          local mm = STATE.M
          if mm and mm.on_shelves_spawned then mm.on_shelves_spawned(names)
          elseif mm and mm.on_shelf_spawn then
            for _, n in ipairs(names) do mm.on_shelf_spawn(n) end
          end
        end)
      end)
    end
  end
  STATE.stack_on = true
  log[#log + 1] = string.format("stacking on for %d floor shelf definitions (max %d); shelves aimable only in build mode",
    n, max_stack())
end

-- Shelves that appeared (names). One look at all shelves for the whole batch.
function M.on_shelves_spawned(names)
  local list = all_floor_shelves()
  local by = {}
  for _, s in ipairs(list) do by[s.full] = s end
  local mine = {}
  for _, full in ipairs(names or {}) do
    local s = by[full]
    if s then mine[#mine + 1] = s end   -- others: not a floor shelf, or already gone
  end
  if #mine == 0 then return end
  if STATE.stack_on then pcall(refresh_aim) end
  if M.snapshot_columns then pcall(M.snapshot_columns) end
  -- A single shelf: the player placed it. Many at once: a save was loaded; then only a summary,
  -- and at most 5 lines about shelves above the limit.
  local single = #mine == 1
  local stacked, above = 0, 0
  for _, me in ipairs(mine) do
    local below = count_below(list, me)
    if below > 0 then stacked = stacked + 1 end
    if below >= max_stack() then
      above = above + 1
      if above <= 5 then
        DCT.warn("floor shelf placed ABOVE the limit: z %.1f, %d below (max %d)", me.z, below, max_stack())
      end
    elseif single and (CFG.dev or below > 0) then
      DCT.log("floor shelf placed at z %.1f (%d below)", me.z, below)
    end
  end
  if not single then
    DCT.log("%d floor shelves appeared (%d stacked, %d above the limit)", #mine, stacked, above)
  end
end

function M.on_shelf_spawn(full)
  M.on_shelves_spawned({ full })
end

-- The local player's controller (in co-op the host also holds the guests' ones).
local function local_player()
  for _, pc in ipairs(DCT.find_all("DCTPlayerController")) do
    local ok, is_local = pcall(function() return pc:IsLocalController() end)
    if ok and is_local then return pc end
  end
  return nil
end

-- Does the local player hold a floor shelf in build mode right now?
local function holding_floor_shelf()
  local pc = local_player()
  if not pc then return false end
  local b = pc.Builder
  if not b or not b:IsValid() then return false end
  local ok, active = pcall(function() return b:IsSessionActive() end)
  if not (ok and active) then return false end
  local okt, tool = pcall(function() return b:GetTool() end)   -- 0 Place, 1 Remove, 2 Move
  if not okt or tool ~= 0 then return false end
  local def = b.Definition
  if not def or not def:IsValid() then return false end
  local name = def:GetFullName()
  for _, p in ipairs(STACK_DEFS) do if name:find(p, 1, true) then return true end end
  return false
end

-- Measured 12.12.2026: while the shelf Bounds block Visibility, cables can no
-- longer be laid on any shelf (the cable tool aims with the same trace). So the
-- shelves are aimable only while a floor shelf is in hand in build mode.
local function limit_tick()
  if not (STATE.stack_on and CFG.stacking) then return end
  local holding = holding_floor_shelf()
  STATE.tick_n = (STATE.tick_n or 0) + 1
  if holding ~= STATE.aim_mode then
    STATE.aim_mode = holding
    refresh_aim()
    if CFG.dev then DCT.log("build mode with floor shelf: %s", tostring(holding)) end
  end
  if holding or STATE.tick_n % 20 == 0 then   -- assets can (re)appear any time
    local before = STATE.defs_found or 0
    if apply_defs() ~= before then
      DCT.log("stacking on for %d of %d floor shelf definitions", STATE.defs_found, #STACK_DEFS)
    end
  end
end

-- Diagnostics: every cable edit result and build result goes to the log ----------
local function hook_once(name, path, pre, post)
  STATE.hooks = STATE.hooks or {}
  if STATE.hooks[name] then return end
  local ok, e = pcall(DCT.hook, path, pre, post)
  STATE.hooks[name] = ok
  if not ok then DCT.warn("hook %s: %s", name, tostring(e)) end
end

local function wire_diagnostics()
  -- Handlers call M.* through STATE so a reloaded logic.lua takes over.
  STATE.M = M
  hook_once("edit", "/Script/AITycoon.DCTPlayerController:ServerEditCable", function(self, target, kind, points, op)
    local m = STATE.M; if m and m.on_edit then m.on_edit(kind, points, op) end
  end)
  hook_once("result", "/Script/AITycoon.DCTPlayerController:ClientCableEditResult", nil,
    function(self, target, kind, req, result, report)
      local m = STATE.M; if m and m.on_result then m.on_result(target, kind, result, report) end
    end)
  hook_once("build", "/Script/BaquBuild.BaquBuilderComponent:ClientBuildResult", nil,
    function(self, ok, placement, reason)
      local m = STATE.M; if m and m.on_build then m.on_build(ok, placement, reason) end
    end)
end

local function v(p)
  local ok, r = pcall(function() return p:get() end)
  if ok then return r end
  return p
end

function M.on_edit(kind, points, op)
  local k, o = v(kind), v(op)
  DCT.log("cable edit: %s %s", tostring(EDIT_OP[o] or o), tostring(KIND[k] or k))
end

function M.on_result(target, kind, result, report)
  local r, k = v(result), v(kind)
  local t = "?"
  pcall(function() t = v(target):GetFName():ToString() end)
  DCT.log("cable result: %s (%s, %s)", tostring(EDIT_RESULT[r] or r), tostring(KIND[k] or k), t)
end

function M.on_build(ok, placement, reason)
  local text = ""
  pcall(function() text = v(reason):ToString() end)
  local okv, placed = v(ok), v(placement)
  if CFG.dev then DCT.log("build result: %s %s %s", tostring(okv), placed and "place" or "other", text) end
  if okv and not placed and STATE.stack_on then
    -- removal (or move): look at the stacks once the removed shelf is gone
    DCT.after(2000, function()
      local m = STATE.M
      if m and m.after_removal then
        local okr, e = pcall(m.after_removal)
        if not okr then DCT.warn("after_removal: %s", tostring(e)) end
      end
    end)
  end
end

-- Part 3: cables onto stacked shelves -------------------------------------------
-- Measured 12.12.2026: the game's own cable planner only ever uses the bottom
-- shelf of a stack (also with more level heights; that broke all shelves). But it
-- keeps hand-set cable points: they are drawn, saved and loaded again. So a key
-- moves the shelf run of the cable the player looks at one shelf up or down.
local TXT = {
  en = {
    up = "Cable moved to the top shelf (%d of %d)", down = "Cable moved to the bottom shelf (%d of %d)",
    none = "No cable on a floor shelf in view", top = "Cable is already on the top shelf here",
    bottom = "Cable is already on the bottom shelf", gap = "Every part of this cable run needs a stack of the same height",
    guest = "Only the host can move cables (Cable Management)",
    dropped = "A shelf was removed from a stack: the game put the cables of that spot on the floor. Save and load once, then the shelf below works again.",
    dropped_guest = "A shelf was removed from a stack: the game put the cables of that spot on the floor. The shelf below works again after the host saves and loads.",
    dropped_patched = "A shelf was removed from a stack: the other shelves keep their cables (code patch). Cables that lay on the removed shelf were pulled out, lay them again.",
  },
  de = {
    up = "Kabel aufs oberste Regal gelegt (%d von %d)", down = "Kabel aufs unterste Regal gelegt (%d von %d)",
    none = "Kein Kabel auf einem Bodenregal im Blick", top = "Das Kabel liegt hier schon auf dem obersten Regal",
    bottom = "Das Kabel liegt schon auf dem untersten Regal", gap = "Unter dem ganzen Kabelstück muss ein gleich hoher Turm stehen",
    guest = "Nur der Host kann Kabel umlegen (Cable Management)",
    dropped = "Regal aus einem Turm abgebaut: Das Spiel hat die Kabel dieser Stelle auf den Boden gelegt. Einmal speichern und neu laden, dann ist das Regal darunter wieder nutzbar.",
    dropped_guest = "Regal aus einem Turm abgebaut: Das Spiel hat die Kabel dieser Stelle auf den Boden gelegt. Das Regal darunter ist wieder nutzbar, wenn der Host gespeichert und neu geladen hat.",
    dropped_patched = "Regal aus einem Turm abgebaut: Die anderen Regale behalten ihre Kabel (Code-Patch). Kabel, die auf dem abgebauten Regal lagen, hat das Spiel herausgezogen, bitte neu verlegen.",
  },
}

local function lang()
  local want = tostring(CFG.lang or "auto"):lower()
  if TXT[want] then return TXT[want] end
  if STATE.lang_code == nil then
    STATE.lang_code = "en"
    local lib = DCT.object("/Script/Engine.Default__KismetInternationalizationLibrary")
    if lib then
      local ok, s = pcall(function() return lib:GetCurrentLanguage():ToString() end)
      local c = ok and tostring(s):lower():match("^(%a%a)") or nil
      if c and TXT[c] then STATE.lang_code = c end
    end
  end
  return TXT[STATE.lang_code] or TXT.en
end

local function toast(msg, kind)
  DCT.log("%s", msg)
  local sub = DCT.find("BaquSteamMPSubsystem")
  if not sub then return end
  local okt, ft = pcall(FText, msg)
  if okt then pcall(function() sub:PushNotification(ft, kind or 0) end) end
end

-- Columns of floor shelves: same XY, levels by height above the lowest one.
local function columns()
  local cols = {}
  for _, s in ipairs(all_floor_shelves()) do
    local key = string.format("%.0f,%.0f", s.x, s.y)
    local c = cols[key]
    if not c then c = { x = s.x, y = s.y, shelves = {}, half = 50, yaw = 0 }; cols[key] = c end
    c.shelves[#c.shelves + 1] = s
    local ok, h = pcall(function() return s.actor.Cells * s.actor.CellSize / 2 end)
    if ok then c.half = h end
    local ok2, yaw = pcall(function() return s.actor:K2_GetActorRotation().Yaw end)
    if ok2 then c.yaw = yaw end
  end
  local list = {}
  for _, c in pairs(cols) do
    c.base = math.huge
    for _, s in ipairs(c.shelves) do if s.z < c.base then c.base = s.z end end
    c.has = {}
    for _, s in ipairs(c.shelves) do c.has[math.floor((s.z - c.base) / SHELF_HEIGHT + 0.5)] = true end
    c.cos, c.sin = math.cos(math.rad(-c.yaw)), math.sin(math.rad(-c.yaw))
    list[#list + 1] = c
  end
  return list
end

local function column_at(cols, x, y)
  for _, c in ipairs(cols) do
    local dx, dy = x - c.x, y - c.y
    local lx, ly = dx * c.cos - dy * c.sin, dx * c.sin + dy * c.cos
    if math.abs(lx) <= c.half + 1 and math.abs(ly) <= 13 then return c end
  end
  return nil
end

-- Is p a point on a shelf level? -> column, level index k, height h within the shelf
local function on_shelf(cols, p)
  local c = column_at(cols, p[1], p[2])
  if not c then return nil end
  local rel = p[3] - c.base
  local k = math.floor(rel / SHELF_HEIGHT)
  local h = rel - k * SHELF_HEIGHT
  if k < 0 or h < 3 or h > 45 or not c.has[k] then return nil end
  return c, k, h
end

-- Every cable whose points the game keeps on actors (racks, distributors, consumers).
local function cables()
  local out = {}
  local function read(arr)
    local t = {}
    arr:ForEach(function(i, e) local v = e:get(); t[#t + 1] = { v.X, v.Y, v.Z } end)
    return t
  end
  for _, r in ipairs(DCT.find_all("DCTServerRack")) do
    for _, p in ipairs({ "PowerCablePoints", "CoolingCablePoints", "DataCablePoints" }) do
      local ok, pts = pcall(function() return read(r[p]) end)
      if ok and #pts >= 2 then out[#out + 1] = { obj = r, get = function() return r[p] end, rep = "OnRep_CablePoints", pts = pts } end
    end
  end
  for _, d in ipairs(DCT.find_all("DCTDistributor")) do
    local ok, pts = pcall(function() return read(d.InputCablePoints) end)
    if ok and #pts >= 2 then out[#out + 1] = { obj = d, get = function() return d.InputCablePoints end, rep = "OnRep_Input", pts = pts } end
  end
  for _, comp in ipairs(DCT.find_all("DCTCableInputsComponent")) do
    pcall(function()
      local n = comp.States:GetArrayNum()
      for i = 1, n do
        local ok, pts = pcall(function() return read(comp.States[i].Points) end)
        if ok and #pts >= 2 then
          out[#out + 1] = { obj = comp, get = function() return comp.States[i].Points end, rep = "OnRep_States", pts = pts }
        end
      end
    end)
  end
  return out
end

local function sub(a, b) return { a[1] - b[1], a[2] - b[2], a[3] - b[3] } end
local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
local function clamp01(t) return t < 0 and 0 or (t > 1 and 1 or t) end

-- Distance between the view ray (o, unit d) and segment a-b.
local function ray_seg(o, d, a, b)
  local u = sub(b, a)
  local c = dot(u, u)
  local t = 0
  if c > 1e-6 then
    local w = sub(o, a)
    local bb, dd, ee = dot(d, u), dot(d, w), dot(u, w)
    local den = c - bb * bb
    if den > 1e-6 then t = clamp01((ee - bb * dd) / den) else t = 0 end
  end
  local q = { a[1] + t * u[1], a[2] + t * u[2], a[3] + t * u[3] }
  local s = math.max(0, dot(sub(q, o), d))
  local p = { o[1] + s * d[1], o[2] + s * d[2], o[3] + s * d[3] }
  if c > 1e-6 then
    t = clamp01(dot(sub(p, a), u) / c)
    q = { a[1] + t * u[1], a[2] + t * u[2], a[3] + t * u[3] }
  end
  local r = sub(p, q)
  return math.sqrt(dot(r, r)), s
end

local function view_ray()
  local pc = local_player()
  if not pc then return nil end
  local cam = pc.PlayerCameraManager
  if not cam or not cam:IsValid() then return nil end
  local l = cam:GetCameraLocation()
  local r = cam:GetCameraRotation()
  local p, y = math.rad(r.Pitch), math.rad(r.Yaw)
  return { l.X, l.Y, l.Z }, { math.cos(p) * math.cos(y), math.cos(p) * math.sin(y), math.sin(p) }
end

function M.lift(dir)
  local T = lang()
  if not DCT.has_authority() then toast(T.guest, 2); return "guest" end
  local o, d = view_ray()
  if not o then return "no camera" end
  local cols = columns()
  -- nearest shelf segment in view
  local best, bdist
  for _, cab in ipairs(cables()) do
    for i = 1, #cab.pts - 1 do
      local a, b = cab.pts[i], cab.pts[i + 1]
      local ca, ka = on_shelf(cols, a)
      local cb, kb = on_shelf(cols, b)
      if ca and cb and ka == kb then
        local dist, along = ray_seg(o, d, a, b)
        if dist < 35 and along < 800 and (not bdist or dist < bdist) then best, bdist = { cab = cab, i = i, k = ka }, dist end
      end
    end
  end
  if not best then toast(T.none, 2); return "no cable in view" end
  local cab, k = best.cab, best.k
  -- the run: consecutive points on the same shelf level around the segment
  local first, last = best.i, best.i + 1
  while first > 1 do
    local c, kk = on_shelf(cols, cab.pts[first - 1])
    if c and kk == k then first = first - 1 else break end
  end
  while last < #cab.pts do
    local c, kk = on_shelf(cols, cab.pts[last + 1])
    if c and kk == k then last = last + 1 else break end
  end
  -- Measured 12.12.2026: per spot the game knows the bottom shelf (its own planner)
  -- and the top shelf (cable points above the bottom are drawn and re-fitted onto
  -- the top shelf of the stack; 70.6 cm on a 3-stack was drawn at 103 cm and later
  -- moved to 118.6 cm). So the key switches a run between bottom and top shelf.
  -- Every 10 cm of the run needs a stack of the same height.
  local top
  for i = first, last - 1 do
    local a, b = cab.pts[i], cab.pts[i + 1]
    local len = math.sqrt(dot(sub(b, a), sub(b, a)))
    local steps = math.max(1, math.ceil(len / 10))
    for s = 0, steps do
      local t = s / steps
      local c = column_at(cols, a[1] + t * (b[1] - a[1]), a[2] + t * (b[2] - a[2]))
      if not c then toast(T.gap, 2); return "gap" end
      local ctop = 0
      for kk in pairs(c.has) do if kk > ctop then ctop = kk end end
      if top == nil then top = ctop elseif ctop ~= top then toast(T.gap, 2); return "gap" end
    end
  end
  top = top or 0
  local target = dir > 0 and top or 0
  if target == k then
    if dir > 0 then toast(T.top, 2); return "top" end
    toast(T.bottom, 2); return "bottom"
  end
  local height = top + 1
  -- write the new heights in place, then let the game redraw the cable
  local arr = cab.get()
  for i = first, last do
    local c, kk, h = on_shelf(cols, cab.pts[i])
    local e = arr[i]
    e.Z = c.base + target * SHELF_HEIGHT + h
  end
  local ok, err = pcall(function() cab.obj[cab.rep](cab.obj) end)
  if not ok then DCT.warn("%s: %s", cab.rep, tostring(err)) end
  local name = "?"
  pcall(function() name = cab.obj:GetFName():ToString() end)
  DCT.log("lift %s points %d-%d: level %d -> %d", name, first, last, k + 1, target + 1)
  toast(string.format(dir > 0 and T.up or T.down, target + 1, height), 1)
  return "ok"
end

-- Measured 12.12.2026: removing the upper shelf of a stack makes the game drop
-- every cable of that spot to the floor, and the shelf below is ignored by the
-- cable system until the save is loaded again. The mod warns when it happens.
local function column_counts()
  local t = {}
  for _, s in ipairs(all_floor_shelves()) do
    local key = string.format("%.0f,%.0f", s.x, s.y)
    t[key] = (t[key] or 0) + 1
  end
  return t
end

function M.snapshot_columns()
  STATE.cols = column_counts()
end

-- True while this mod's code patch patches/tower_levels.json is active (DCT ModKit 0.2.0).
-- With it, a raised floor shelf has cable levels of its own (like a 48 cm wall shelf), so
-- removing one shelf of a stack no longer takes the cable cells of the others with it.
local function patch_active()
  local ok, res = pcall(function()
    for _, g in ipairs(require("dctmk.patches").groups or {}) do
      if g.mod == "CableManagement" and g.file == "tower_levels.json" then return g.state == "active" end
    end
    return false
  end)
  return ok and res == true
end
M.patch_active = patch_active

function M.after_removal()
  local now = column_counts()
  local hit = false
  local patched = patch_active()
  for key, before in pairs(STATE.cols or {}) do
    local n = now[key] or 0
    if before >= 2 and n >= 1 and n < before then
      hit = true
      DCT.log("stack at %s: %d -> %d shelves (%s)", key, before, n,
        patched and "code patch active: the other shelves keep their cells" or "cables of that spot dropped by the game")
    end
  end
  STATE.cols = now
  if hit then
    local T = lang()
    toast(patched and T.dropped_patched or (COOP.role() == "guest" and T.dropped_guest or T.dropped), 2)
  end
end

-- Cables lifted earlier are drawn at the wrong height until the wall heights
-- above are set; so after applying, every cable with a point on an upper shelf
-- is drawn again (same points).
function M.redraw_lifted()
  local cols = columns()
  local n = 0
  for _, cab in ipairs(cables()) do
    local up = false
    for _, p in ipairs(cab.pts) do
      local c, k = on_shelf(cols, p)
      if c and k >= 1 then up = true; break end
    end
    if up and pcall(function() cab.obj[cab.rep](cab.obj) end) then n = n + 1 end
  end
  return n
end

local function bind_keys()
  if STATE.keys_bound or CFG.cable_lift == false then return end
  STATE.keys_bound = true
  for _, kd in ipairs({ { CFG.lift_up_key or "PAGE_UP", 1 }, { CFG.lift_down_key or "PAGE_DOWN", -1 } }) do
    local ok, e = pcall(DCT.key, kd[1], nil, function()
      local m = STATE.M
      if m and m.lift and CFG.cable_lift ~= false then
        local okl, r = pcall(m.lift, kd[2])
        if not okl then DCT.warn("lift: %s", tostring(r)) end
      end
    end)
    if not ok then DCT.warn("key %s not bound: %s", tostring(kd[1]), tostring(e)) end
  end
end

-- Entry points ---------------------------------------------------------------------
-- Only the wall shelf heights, early: at mod load and after every map load, before a
-- save's shelves register (they do so before "game ready"). Needed by the code patch.
function M.early_heights(reason)
  check_config()
  if not CFG.stacking then return nil end
  local log = {}
  apply_wall_heights(log)
  if #log == 0 then return nil end
  return string.format("early (%s): %s", tostring(reason), table.concat(log, "; "))
end

function M.apply(reason)
  check_config()
  local guest = COOP.role() == "guest" or not DCT.has_authority()
  STATE.applied = not guest
  if guest and not STATE.host_settings then
    M.unapply("co-op guest")   -- drops the early wall shelf heights again
    return "co-op guest: nothing changed (no settings from the host)"
  end
  if reason == "game ready" then
    -- A save was just loaded: shelf components of the old world are gone.
    STATE.coll, STATE.coll_world, STATE.aim_mode = {}, nil, false
  end
  M.unapply("re-apply")
  local log = {}
  if CFG.more_cables then apply_cables(log) end
  if CFG.stacking then apply_stacking(log) end
  if CFG.stacking and CFG.cable_lift ~= false then
    bind_keys()
    log[#log + 1] = string.format("cable lift on %s/%s", tostring(CFG.lift_up_key or "PAGE_UP"), tostring(CFG.lift_down_key or "PAGE_DOWN"))
  end
  wire_diagnostics()
  if CFG.stacking then
    pcall(M.snapshot_columns)
    local okr, n = pcall(M.redraw_lifted)
    log[#log + 1] = "redrawn lifted cables: " .. tostring(okr and n or ("ERR " .. tostring(n)))
  end
  if #log == 0 then log[1] = "both parts off" end
  return string.format("applied%s (%s): %s", guest and " as co-op guest" or "", tostring(reason), table.concat(log, "; "))
end

function M.unapply(reason)
  local n = 0
  for i = #STATE.order, 1, -1 do
    local o = STATE.originals[STATE.order[i]]
    local obj = o and resolve(o.t)          -- fresh lookup; unloaded = already original
    if obj and pcall(DCT.set, obj, o.path, o.value) then n = n + 1 end
  end
  STATE.originals, STATE.order = {}, {}
  for k, o in pairs(STATE.arrays) do
    local obj = resolve(o.t)
    if obj and pcall(write_list, DCT.get(obj, o.path), o.list) then n = n + 1 end
    STATE.arrays[k] = nil
  end
  if check_world() then
    for _, s in ipairs(all_floor_shelves()) do   -- fresh actors only
      local e = STATE.coll[s.full]
      if e and e.cur ~= nil and e.cur ~= e.orig then
        local c = s.actor.Bounds
        if c and c:IsValid() and pcall(function() c:SetCollisionResponseToChannel(VIS, e.orig) end) then n = n + 1 end
      end
    end
  end
  STATE.coll = {}
  STATE.stack_on = false
  return string.format("reverted %d values (%s)", n, tostring(reason))
end

function M.status()
  local parts = {}
  for _, k in ipairs(STATE.order) do
    local o = STATE.originals[k]
    local obj = resolve(o.t)
    local ok, cur = false, "not loaded"
    if obj then ok, cur = pcall(DCT.get, obj, o.path) end
    parts[#parts + 1] = string.format("%s: %s -> %s", k:match("([^/%.]+|.*)$") or k, tostring(o.value), tostring(cur))
  end
  return #parts .. " changed: " .. table.concat(parts, "; ")
end

function M.tick()
  limit_tick()
end

-- One timer for the whole game session; it always calls the newest logic.lua.
STATE.M = M
if not STATE.timer then
  STATE.timer = true
  DCT.every(150, function()
    local m = STATE.M
    if not (m and m.tick) then return end
    local ok, e = pcall(m.tick)
    if not ok and e ~= STATE.tick_error then DCT.warn("tick: %s", tostring(e)) end
    STATE.tick_error = (not ok) and e or nil
  end)
end

return M
