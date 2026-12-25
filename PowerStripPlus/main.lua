-- Power Strip Plus: power distributors ("power strips"), combiners and transformers carry more.
--
-- 1. Distributors. The game limits a distributor by its size, which you upgrade in the game:
--    20 / 50 / 200 / 400 kW (DCTCableSettings.SplitterSizes, measured 12 Dec 2026). This mod sets these four
--    values. The game reads them live; it uses this one table for every distributor kind, so network switches
--    (measured) and probably coolant and water manifolds of the same size get the same new value.
--
-- 2. Combiners. Power, MV and HV combiners get up to 10 inputs instead of 5 (setting, default 5 = game).
--    How the game does it (read in the game code, build 27393617, and checked in the game, 15 Dec 2026):
--    ADCTCombiner::BeginPlay spawns one ADCTCombinerInlet per entry of an internal list of five places
--    (only with authority), sets its Combiner and Slot, calls the inlet's setup (= OnRep_Combiner), finishes the
--    spawn and adds it to Inlets. This mod does the same for inputs 6 to 10 and then moves them to their own
--    places. The game counts them (power, status line, "x / 10 IN" on the screen), saves their cables with
--    InputSide = Slot, and on loading plugs a cable into Inlets[InputSide] only if that inlet exists: without the
--    mod (or with fewer inputs) such a cable is simply not plugged in again, without a crash (seen in the game).
--    Timing: the actor BeginPlay hook of UE4SS runs inside the combiner's BeginPlay before the game made its five
--    inputs, so the extra inputs are made at the next moment that comes before a save plugs its cables in: the
--    game's "build registry changed" call to all distributors (DCTDistributor:HandleBuildRegistryChanged, seen
--    right after every combiner of a loading save), the BeginPlay of the next actor, or a timer for combiners
--    built in a running game. Both hooks are only registered when more than 5 inputs are set, and only with the
--    BeginPlay hook of DCT ModKit 0.6.0 (without it the extra inputs stay off: their cables would be lost).
--    No kW limit of a combiner was found in the game code, and it passes on what its sources give (measured
--    without load: 100 kW from two gas turbines; with the size 1 limit at 1 kW the power combiner still offered its
--    full 3 kW). Not tested under load.
--
-- 3. Transformers. A transformer, large transformer and substation pass on at most their CapacityKW
--    (50 / 160 / 800 kW in the game). The game reads it live from the device (measured on a 50 kW transformer:
--    set to 80 it offered 80 kW, set to 200 the 100 kW of its two turbines; without load). It is not saved: the
--    mod sets it again on every device after loading and checks every two seconds for new ones. Default = game.
--
-- Co-op: the host decides and simulates. The game sends none of these values to guests (each PC uses its own copy), so a
-- guest with this mod gets the HOST's settings (coop.lua) for what its PC shows: the same distributor and transformer
-- limits, and inputs 6 to 10 on their places. It never makes inputs and never uses its own config.json. Without the
-- host's settings the distributor table stays as in the game there.

local VERSION = "1.2.0"

-- Defaults = the shipped config.json, so the mod works the same without it.
local DEFAULTS = {
  tier1_kw = 20, tier2_kw = 50, tier3_kw = 200, tier4_kw = 1200,
  combiner_inputs = 5,
  transformer_kw = 50, transformer_large_kw = 160, substation_kw = 800,
}

-- Allowed range per distributor size, the same as the "settings" list in mod.json. The launcher only offers
-- these values, but config.json can be edited by hand, so they are checked here too. Never below the game's
-- value, at most 10 times.
local LIMITS = { { 20, 200 }, { 50, 500 }, { 200, 2000 }, { 400, 4000 } }

local GAME_INPUTS, MAX_INPUTS = 5, 10

-- Places of the inputs 6 to 10, relative to the combiner (cm), and the way each socket faces (yaw). The game's
-- five inputs sit at the front (x 20, y -50 / -25 / 0 / 25 / 50, z 7), the output at the back (x -20, y 0);
-- the body is about 124 cm wide. Measured on power and MV combiners (same model). Order: both ends first, then
-- the back, so 7 and 9 inputs look even.
local EXTRA_PLACES = {
  { x = 0, y = -62, z = 7, yaw = -90 },   -- input 6: end
  { x = 0, y = 62, z = 7, yaw = 90 },     -- input 7: other end
  { x = -20, y = -50, z = 7, yaw = 180 }, -- input 8: back, outer
  { x = -20, y = 50, z = 7, yaw = 180 },  -- input 9: back, outer
  { x = -20, y = -25, z = 7, yaw = 180 }, -- input 10: back, inner
}

-- Combiner kinds that get more inputs (air and water combiners keep five).
local COMBINER_CLASSES = { "DCTPowerCombiner", "DCTMediumVoltageCombiner", "DCTHighVoltageCombiner" }

-- Transformer kinds: the most special class first (ADCTSubstation and ADCTTransformerLarge are transformers too).
local TRANSFORMERS = {
  { class = "DCTSubstation", key = "substation_kw", game = 800, name = "substation" },
  { class = "DCTTransformerLarge", key = "transformer_large_kw", game = 160, name = "large transformer" },
  { class = "DCTTransformer", key = "transformer_kw", game = 50, name = "transformer" },
}

-- Co-op: role of this PC and the host's settings for guests (see coop.lua).
local coop = assert(loadfile(DCT.mod.dir .. "/coop.lua", "t", setmetatable({ DCT = DCT }, { __index = _G })))()

local cfg = DCT.config(DEFAULTS)
local S = {}   -- checked settings: sizes, inputs, kw[key]

local function valid(o)
  local ok, r = pcall(function() return o ~= nil and o:IsValid() end)
  return ok and r == true
end

-- A number from the config, clamped to lo..hi (whole numbers if `whole`); a correction is logged as WARN.
local function number_setting(key, lo, hi, whole)
  local v = tonumber(cfg[key])
  if v == nil then
    DCT.warn("%s is not a number (%s), using %s", key, tostring(cfg[key]), tostring(DEFAULTS[key]))
    v = DEFAULTS[key]
  end
  local s = math.min(math.max(v, lo), hi)
  if s ~= v then
    DCT.warn("%s %s is outside %g..%g, using %g", key, tostring(v), lo, hi, s)
  end
  if whole and s ~= math.floor(s) then
    local r = math.floor(s + 0.5)
    DCT.warn("%s %g is not a whole number, using %d", key, s, r)
    s = r
  end
  return s
end

-- Reads the four sizes from the config, clamped to LIMITS and never smaller than the size below (otherwise an
-- upgrade would lower the limit).
local function sizes_from_config()
  local sizes = {}
  for i = 1, 4 do
    local key = "tier" .. i .. "_kw"
    local s = number_setting(key, LIMITS[i][1], LIMITS[i][2])
    if i > 1 and s < sizes[i - 1] then
      DCT.warn("%s %g is smaller than size %d, using %g", key, s, i - 1, sizes[i - 1])
      s = sizes[i - 1]
    end
    sizes[i] = s
  end
  return sizes
end

local inputs_blocked = false   -- no BeginPlay hook (DCT ModKit before 0.6.0): extra inputs stay off

local function read_settings()
  S.sizes = sizes_from_config()
  S.inputs = number_setting("combiner_inputs", GAME_INPUTS, MAX_INPUTS, true)
  if inputs_blocked then S.inputs = GAME_INPUTS end
  S.kw = {}
  for _, t in ipairs(TRANSFORMERS) do S.kw[t.key] = number_setting(t.key, t.game, t.game * 10) end
end

-- Native classes stay loaded for the whole game; looked up when needed, never kept across a world.
local function class_of(short)
  local c = DCT.object("/Script/AITycoon." .. short)
  return valid(c) and c or nil
end

local function is_a(obj, short)
  local c = class_of(short)
  if not c then return false end
  local ok, r = pcall(function() return obj:IsA(c) end)
  return ok and r == true
end

local function has_authority(actor)
  local ok, r = pcall(function() return actor:HasAuthority() end)
  return ok and r == true
end

---------------------------------------------------------------------------------------------------------------
-- 1. Distributors

-- Only sizes the game's table has (a shorter table after a game update would otherwise grow by reading past its end).
-- The ModKit keeps the table given to DCT.tweak and reads it on every apply, so `sizes_set` can be changed later.
local sizes_set, sizes_n = nil, 0

local function set_sizes(sizes)
  if not sizes_set then return end
  local changed = false
  for i = 1, sizes_n do
    local key = "SplitterSizes[" .. i .. "]"
    local want = sizes and sizes[i] or nil          -- nil: the game's own value
    if sizes_set[key] ~= want then sizes_set[key], changed = want, true end
  end
  if not changed then return end
  if DCT.reapply then DCT.reapply() else require("dctmk.kit").request_reapply() end   -- DCT.reapply: ModKit 0.8.0
end

local function register_sizes()
  local s = DCT.settings("DCTCableSettings")
  local okN, num = pcall(function() return s.SplitterSizes:GetArrayNum() end)
  local n = (okN and type(num) == "number") and math.min(num, 4) or 4
  if okN and num ~= 4 then
    DCT.warn("the game has %s distributor sizes, this mod knows 4 (game update?): setting %d", tostring(num), n)
  end
  local set = {}
  for i = 1, n do set["SplitterSizes[" .. i .. "]"] = S.sizes[i] end
  sizes_set, sizes_n = set, n
  if n > 0 then DCT.tweak({ target = "settings:DCTCableSettings", set = set }) end
end

---------------------------------------------------------------------------------------------------------------
-- 2. Combiners

local pending = {}        -- combiners waiting for their five game inputs: object path -> true (never the object)
local pending_n = 0
local busy = false
local warned_places = false
local made_loading = 0    -- extra inputs made since the last "game ready" (while a save loads)

local function is_combiner(actor)
  for _, c in ipairs(COMBINER_CLASSES) do
    if is_a(actor, c) then return true end
  end
  return false
end

local function inlet_count(comb)
  local ok, n = pcall(function() return comb.Inlets:GetArrayNum() end)
  return ok and n or -1
end

-- The game's first input should sit at x 20, y -50; if not, the model changed (game update): say so once.
local function check_places(comb)
  if warned_places then return end
  local ok, l = pcall(function() return comb.Inlets[1].RootComponent.RelativeLocation end)
  if ok and l and (math.abs(l.X - 20) > 2 or math.abs(l.Y + 50) > 2 or math.abs(l.Z - 7) > 2) then
    warned_places = true
    DCT.warn("input 1 of a combiner sits at %.0f,%.0f,%.0f instead of 20,-50,7 (game update?): the extra inputs may sit oddly",
      l.X, l.Y, l.Z)
  end
end

-- Gives a combiner `total` inputs, made the way ADCTCombiner::BeginPlay makes its own. Only adds, never removes.
local function add_inputs(comb, total)
  local n = inlet_count(comb)
  if n < GAME_INPUTS or n >= total then return 0 end
  local gs = DCT.object("/Script/Engine.Default__GameplayStatics")
  local cls = class_of("DCTCombinerInlet")
  if not (valid(gs) and cls) then
    DCT.warn("GameplayStatics or DCTCombinerInlet not found: no extra inputs")
    return 0
  end
  check_places(comb)
  local l, r = comb:K2_GetActorLocation(), comb:K2_GetActorRotation()
  local h = math.rad(r.Yaw) / 2
  local xf = { Rotation = { X = 0, Y = 0, Z = math.sin(h), W = math.cos(h) }, Translation = { X = l.X, Y = l.Y, Z = l.Z },
    Scale3D = { X = 1, Y = 1, Z = 1 } }
  local made = 0
  while n < total do
    local slot = n                        -- Slot is 0-based and equals the index in Inlets (the save relies on it)
    local place = EXTRA_PLACES[slot - GAME_INPUTS + 1]
    local inlet
    local ok, e = pcall(function()
      -- 1 = always spawn, Owner = the combiner, 1 = multiply with root scale (as the game spawns its inputs)
      inlet = gs:BeginDeferredActorSpawnFromClass(comb, cls, xf, 1, comb, 1)
      if not valid(inlet) then error("the game made no input", 0) end
      inlet.Combiner = comb
      inlet.Slot = slot
      inlet:OnRep_Combiner()             -- the game's setup: kind, socket, name "… · input N", attached to the combiner
      gs:FinishSpawningActor(inlet, xf, 1)
    end)
    if not ok then
      DCT.warn("input %d of %s: %s", slot + 1, comb:GetFName():ToString(), tostring(e))
      if valid(inlet) then pcall(function() inlet:K2_DestroyActor() end) end
      break
    end
    if inlet_count(comb) ~= n then
      -- something added inputs while this one was made (should not happen): keep theirs, drop this one
      DCT.warn("inputs of %s changed while input %d was made: stopped", comb:GetFName():ToString(), slot + 1)
      pcall(function() inlet:K2_DestroyActor() end)
      break
    end
    local okA, eA = pcall(function() comb.Inlets[n + 1] = inlet end)
    if not okA or inlet_count(comb) ~= n + 1 then
      DCT.warn("input %d of %s could not be added (%s): stopped", slot + 1, comb:GetFName():ToString(), tostring(eA))
      pcall(function() inlet:K2_DestroyActor() end)
      break
    end
    pcall(function()
      inlet:K2_SetActorRelativeLocation({ X = place.x, Y = place.y, Z = place.z }, false, {}, true)
      inlet:K2_SetActorRelativeRotation({ Pitch = 0, Yaw = place.yaw, Roll = 0 }, false, {}, true)
    end)
    n = n + 1
    made = made + 1
  end
  if made > 0 then pcall(function() comb:OnRep_Inlets() end) end
  return made
end

-- Co-op guest: the inputs come from the host, and the game puts 6 to 10 where it puts its last own input. Moves this
-- PC's copies to their places (world place, so it does not matter whether they are attached here). Returns how many.
local function place_guest_inputs(total)
  local moved = 0
  for _, c in ipairs(COMBINER_CLASSES) do
    for _, comb in ipairs(total > GAME_INPUTS and DCT.find_all(c) or {}) do
      local n = math.min(inlet_count(comb), total)
      pcall(function()
        local l, yaw = comb:K2_GetActorLocation(), comb:K2_GetActorRotation().Yaw
        local cos, sin = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
        for i = GAME_INPUTS + 1, n do
          local inlet, p = comb.Inlets[i], EXTRA_PLACES[i - GAME_INPUTS]
          if valid(inlet) then                       -- empty until the host's input has arrived here
            local want = { X = l.X + p.x * cos - p.y * sin, Y = l.Y + p.x * sin + p.y * cos, Z = l.Z + p.z }
            local now = inlet:K2_GetActorLocation()
            if math.abs(now.X - want.X) > 1 or math.abs(now.Y - want.Y) > 1 or math.abs(now.Z - want.Z) > 1 then
              inlet:K2_SetActorLocationAndRotation(want, { Pitch = 0, Yaw = yaw + p.yaw, Roll = 0 }, false, {}, true)
              moved = moved + 1
            end
          end
        end
      end)
    end
  end
  return moved
end

-- Works through the combiners that waited for their five game inputs. Called from several places.
local function process_pending()
  if pending_n == 0 or busy then return end
  busy = true
  for path in pairs(pending) do
    local comb = DCT.object(path)          -- looked up again: gone after a world change
    if not valid(comb) then
      pending[path] = nil; pending_n = pending_n - 1
    elseif inlet_count(comb) >= GAME_INPUTS then
      pending[path] = nil; pending_n = pending_n - 1
      local ok, made = pcall(add_inputs, comb, S.inputs)
      if not ok then DCT.warn("extra inputs: %s", tostring(made))
      elseif made > 0 then made_loading = made_loading + made end
    end
  end
  busy = false
end

local function on_begin_play(actor)
  if S.inputs <= GAME_INPUTS then return end
  if pending_n > 0 and not busy then process_pending() end
  local okN, full = pcall(function() return actor:GetFullName() end)
  if not okN or type(full) ~= "string" or not full:find("Combiner", 1, true) then return end
  if full:find("CombinerInlet", 1, true) or full:find("Default__", 1, true) then return end
  if not has_authority(actor) or not is_combiner(actor) then return end
  local path = full:match("^%S+%s+(.+)$")  -- "Class /Game/...:PersistentLevel.Name" -> object path
  if not path then return end
  if not pending[path] then
    pending[path] = true
    pending_n = pending_n + 1
  end
  -- A combiner built in a running game: nothing else may come soon, so a timer finishes it.
  DCT.after(200, process_pending)
end

-- Both hooks only when more than five inputs are set (the registry hook runs for every distributor on every
-- build, also while a save loads); a hook stays registered until the game ends.
local hook_state = "not needed"
local function ensure_hooks()
  if hook_state ~= "not needed" then return end
  local okB, eB = pcall(DCT.on_begin_play, on_begin_play)
  if not okB or eB == false or type(DCT.on_begin_play) ~= "function" then
    -- Without it the extra inputs would only come after a save plugged its cables in: those cables would be lost.
    inputs_blocked = true
    S.inputs = GAME_INPUTS
    hook_state = "off"
    DCT.warn("no BeginPlay hook (%s; needs DCT ModKit 0.6.0 or newer): extra combiner inputs are off", tostring(eB))
    return
  end
  -- As pre hook: one Lua call per distributor and change (the ModKit adds an empty pre hook to a post-only hook).
  -- The game calls this only after the combiner's BeginPlay has made its five inputs.
  local ok, e = pcall(DCT.hook, "/Script/AITycoon.DCTDistributor:HandleBuildRegistryChanged", function()
    if pending_n > 0 then process_pending() end
  end)
  hook_state = (ok and e ~= nil and e ~= false) and "on" or ("FAILED " .. tostring(e))
  if hook_state ~= "on" then
    DCT.warn("hook on HandleBuildRegistryChanged failed (%s): a combiner loaded last may lose cables on inputs 6-%d",
      tostring(e), S.inputs)
  end
end

-- Every combiner in the world gets the set number of inputs (start of a game, Ctrl+F7, safety net).
local function fill_all_combiners()
  if S.inputs <= GAME_INPUTS or busy or coop.role() ~= "host" then return 0, 0 end
  busy = true                            -- the new inputs' BeginPlay must not start process_pending meanwhile
  local found, made = 0, 0
  for _, c in ipairs(COMBINER_CLASSES) do
    for _, comb in ipairs(DCT.find_all(c) or {}) do
      if valid(comb) and has_authority(comb) then
        found = found + 1
        local ok, m = pcall(add_inputs, comb, S.inputs)
        if ok then made = made + m else DCT.warn("extra inputs: %s", tostring(m)) end
      end
    end
  end
  busy = false
  return found, made
end

---------------------------------------------------------------------------------------------------------------
-- 3. Transformers

local unexpected = {}

local function kind_of_transformer(t)
  for _, k in ipairs(TRANSFORMERS) do
    if is_a(t, k.class) then return k end
  end
end

-- Sets CapacityKW of every transformer to the setting of its kind. Returns how many were changed.
local function apply_transformers()
  if coop.role() ~= "host" then return 0 end
  local changed = 0
  for _, t in ipairs(DCT.find_all("DCTTransformer") or {}) do
    if valid(t) and has_authority(t) then
      local k = kind_of_transformer(t)
      local want = k and S.kw[k.key]
      local okC, cur = pcall(function() return t.CapacityKW end)
      if want and okC and type(cur) == "number" and math.abs(cur - want) > 0.01 then
        if math.abs(cur - k.game) > 0.01 and not unexpected[k.key] then
          -- neither the game's value nor one this mod set before: maybe a game update changed it
          local known = false
          for _, v in pairs(S.prev_kw or {}) do if math.abs(cur - v) < 0.01 then known = true end end
          if not known then
            unexpected[k.key] = true
            DCT.warn("a %s had %g kW, expected the game's %g kW (game update?); setting %g kW", k.name, cur, k.game, want)
          end
        end
        if pcall(function() t.CapacityKW = want end) then changed = changed + 1 end
      end
    end
  end
  return changed
end

---------------------------------------------------------------------------------------------------------------
-- Co-op

local function shared_values()
  return { S.sizes[1], S.sizes[2], S.sizes[3], S.sizes[4], S.inputs, S.kw.transformer_kw, S.kw.transformer_large_kw,
    S.kw.substation_kw }
end

local function between(v, lo, hi) return math.min(math.max(v, lo), hi) end

-- Guest: this PC's copies get the host's settings, within the same limits as everywhere in this mod.
local function apply_guest()
  local v = coop.host_values(8)
  if not v then set_sizes(nil) return end
  local sizes = {}
  for i = 1, 4 do sizes[i] = between(v[i], LIMITS[i][1], LIMITS[i][2]) end
  set_sizes(sizes)
  place_guest_inputs(between(v[5], GAME_INPUTS, MAX_INPUTS))
  local kw = { transformer_kw = v[6], transformer_large_kw = v[7], substation_kw = v[8] }
  for _, t in ipairs(DCT.find_all("DCTTransformer") or {}) do
    local k = valid(t) and kind_of_transformer(t)
    if k then
      local want = between(kw[k.key], k.game, k.game * 10)
      pcall(function() if math.abs(t.CapacityKW - want) > 0.01 then t.CapacityKW = want end end)
    end
  end
end

-- Only while a transformer setting differs from the game or differed before Ctrl+F7.
local function transformers_needed()
  for _, t in ipairs(TRANSFORMERS) do
    if math.abs(S.kw[t.key] - t.game) > 0.01 then return true end
    if S.prev_kw and math.abs((S.prev_kw[t.key] or t.game) - t.game) > 0.01 then return true end
  end
  return false
end

---------------------------------------------------------------------------------------------------------------
-- Start, reload, game ready

local function describe()
  local kw = {}
  for _, t in ipairs({ "transformer_kw", "transformer_large_kw", "substation_kw" }) do kw[#kw + 1] = string.format("%g", S.kw[t]) end
  return string.format("sizes %s kW, combiner inputs %d, transformers %s kW", table.concat(S.sizes, " / "), S.inputs,
    table.concat(kw, " / "))
end

read_settings()
register_sizes()
if S.inputs > GAME_INPUTS then ensure_hooks() end
DCT.log("%s %s (start): %s; registry hook %s", "Power Strip Plus", VERSION, describe(), hook_state)

-- Ctrl+F7 (DCT ModKit hot reload) drops every tweak made from Lua: read config.json again and register anew.
-- More inputs are added at once; fewer inputs take effect after loading a save (inputs are never removed live).
DCT.on("data_reloaded", function()
  local before = S.inputs
  S.prev_kw = S.kw
  local fresh = DCT.config(DEFAULTS)
  for k, v in pairs(fresh) do cfg[k] = v end
  read_settings()
  register_sizes()
  if S.inputs > GAME_INPUTS then ensure_hooks() end
  local found, made = fill_all_combiners()
  local changed = transformers_needed() and apply_transformers() or 0
  if DCT.world() then S.prev_kw = nil end   -- the transformers of this world have the new values now
  DCT.log("%s %s (Ctrl+F7): %s; %d inputs added to %d combiners, %d transformers set%s", "Power Strip Plus", VERSION,
    describe(), made, found, changed,
    S.inputs < before and " (fewer inputs: takes effect after loading a save)" or "")
end)

-- A new world begins (a save starts loading): forget the world before. The game state itself is not kept.
pcall(DCT.on_spawn, "DCTGameState", function()
  pending, pending_n = {}, 0
  made_loading = 0
  coop.reset()
  set_sizes(S.sizes)   -- after a game as guest: the own settings again, before the next save needs them
end)

-- After loading a game: what the game uses now (UE4SS.log), then the safety net for combiners and transformers.
DCT.on("game_ready", function()
  local s = DCT.settings("DCTCableSettings")
  local now = {}
  local okN, num = pcall(function() return s.SplitterSizes:GetArrayNum() end)
  if not s then
    DCT.warn("DCTCableSettings not found")
  elseif okN then
    for i = 1, math.min(num, 8) do now[#now + 1] = string.format("%g", s.SplitterSizes[i]) end
  end
  if #now ~= 4 then
    DCT.warn("the game has %s distributor sizes, this mod knows 4 (game update?)", tostring(num))
  end
  if coop.role() == "guest" then
    DCT.log("co-op guest: the host decides (own settings are not used)")
    apply_guest()
    return
  end
  local loading = made_loading
  made_loading = 0
  local found, made = fill_all_combiners()
  local changed = transformers_needed() and apply_transformers() or 0
  local comb = S.inputs <= GAME_INPUTS and "combiners as in the game (5 inputs)"
    or string.format("combiners: %d, %d inputs each, extra inputs made while loading %d, now %d", found, S.inputs, loading, made)
  DCT.log("game uses %s kW; %s; transformers set: %d", table.concat(now, " / "), comb, changed)
end)

-- Transformers built later, and any the game resets: checked every two seconds (a few devices, cheap).
DCT.every(2000, function()
  local role = coop.role()
  if role == "guest" then
    apply_guest()
  elseif role == "host" then
    coop.share(shared_values())
    if transformers_needed() then apply_transformers() end
  end
end)

-- Co-op: the host is told once per world when another player is in the game, because guests need the mod too to see the
-- same values (not measured on a guest, README).
local told = false
pcall(DCT.on_spawn, "DCTGameState", function() told = false end)
DCT.every(3000, function()
  if told or coop.role() ~= "host" or not coop.others_present() then return end
  told = true
  DCT.log("Power Strip Plus: other players are in this game. Limits apply to everyone; guests without the mod may see the game's limits (not measured)%s.",
    S.inputs > GAME_INPUTS and ", and combiner inputs 6-10 may sit in the wrong place for them" or "")
  local de = DCT.language() == "de"
  local extra = S.inputs > GAME_INPUTS
  local text
  if de then
    text = "Power Strip Plus: Mitspieler im Spiel. Die Grenzen gelten fuer alle, Mitspieler ohne Mod sehen evtl. die Spielwerte"
      .. (extra and " und die Zusatz-Eingaenge 6-10 evtl. an falscher Stelle." or ".")
  else
    text = "Power Strip Plus: other players in the game. Limits apply to everyone; guests without the mod may see the game's values"
      .. (extra and " and inputs 6-10 may sit in the wrong place." or ".")
  end
  pcall(DCT.toast, text, "info")
end)
