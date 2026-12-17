-- Cable Management: more cables per shelf, stackable shelves.
-- Changes game values, so it only acts with authority (solo or co-op host).
--
-- main.lua stays small: the feature logic lives in logic.lua and can be
-- reloaded while the game runs (developer channel, only with "dev": true).

-- Defaults = the shipped config.json, so the mod works the same without it
-- (config.json is optional for the DCT ModKit; packed ZIPs may leave it out).
local cfg = DCT.config({
  more_cables = true,
  cable_values = { ShelfLaneWidth = 25, BundleGap = 0 },   -- only these two, limited in logic.lua
  stacking = true,
  max_stack = 2,
  stack_levels = false,     -- failed experiment, stays off
  stack_wall_heights = true,
  cable_lift = true,
  lift_up_key = "PAGE_UP",
  lift_down_key = "PAGE_DOWN",
  lang = "auto",
  dev = false,
})

local dir = DCT.mod.dir
local L = nil       -- current logic module
local state = {}    -- survives reloads of logic.lua (remembered original values)

local function call(name, ...)
  if not (L and type(L[name]) == "function") then return false, "logic.lua has no " .. name end
  return pcall(L[name], ...)
end

local function load_logic()
  if L then call("unapply", "reload") end
  local env = setmetatable({ DCT = DCT, CFG = cfg, STATE = state, MOD_DIR = dir }, { __index = _G })
  local chunk, err = loadfile(dir .. "/logic.lua", "t", env)
  if not chunk then DCT.warn("logic.lua not loaded: %s", tostring(err)); return false end
  local ok, mod = pcall(chunk)
  if not ok or type(mod) ~= "table" then DCT.warn("logic.lua failed: %s", tostring(mod)); return false end
  L = mod
  DCT.log("logic.lua %s loaded (more_cables %s, stacking %s max %s, dev %s)", tostring(L.VERSION),
    tostring(cfg.more_cables), tostring(cfg.stacking), tostring(cfg.max_stack), tostring(cfg.dev))
  return true
end

-- Developer channel ---------------------------------------------------------
-- One command per line in _dev/cmd.txt:
--   reload        reload config.json and logic.lua (reverts, then re-applies)
--   apply         apply now          unapply   revert to the game's values
--   run <name>    run _dev/<name>.lua (a probe), result -> _dev/<name>.out.json
--   dump          ModKit dump of settings and data assets -> DCTMods/_dump
local dev_dir = dir .. "/_dev"

local function dev_out(fmt, ...)
  local msg = select("#", ...) > 0 and string.format(fmt, ...) or tostring(fmt)
  local f = io.open(dev_dir .. "/out.txt", "ab")
  if f then f:write(os.date("%H:%M:%S "), msg, "\n"); f:close() end
  DCT.log("dev: %s", msg)
end

local function write(path, s)
  local f = io.open(path, "wb")
  if not f then return false end
  f:write(s); f:close()
  return true
end

local function run_probe(name)
  if not name:match("^[%w_]+$") then return "bad probe name" end
  local path = dev_dir .. "/" .. name .. ".lua"
  local lines = {}
  local env = setmetatable({
    DCT = DCT, CFG = cfg, STATE = state, MOD_DIR = dir, L = L,
    out = function(fmt, ...)
      lines[#lines + 1] = select("#", ...) > 0 and string.format(fmt, ...) or tostring(fmt)
    end,
  }, { __index = _G })
  local chunk, err = loadfile(path, "t", env)
  if not chunk then return "load error: " .. tostring(err) end
  local ok, res = pcall(chunk)
  local doc = { ok = ok, lines = lines, result = ok and res or tostring(res) }
  local jok, text = pcall(DCT.json.encode, doc, true)
  if not jok then text = DCT.json.encode({ ok = ok, lines = lines, result = tostring(res), encode_error = tostring(text) }, true) end
  write(dev_dir .. "/" .. name .. ".out.json", text)
  return (ok and "ok" or "ERROR") .. ", " .. #lines .. " lines"
end

local function reload_cfg()
  local fresh = DCT.config({})
  for k, v in pairs(fresh) do cfg[k] = v end
end

local function dev_poll()
  local f = io.open(dev_dir .. "/cmd.txt", "rb")
  if not f then return end
  local src = f:read("a")
  f:close()
  if not src or src:match("^%s*$") then return end
  write(dev_dir .. "/cmd.txt", "")
  for line in src:gmatch("[^\r\n]+") do
    local cmd, arg = line:match("^%s*(%S+)%s*(.-)%s*$")
    if cmd == "reload" then
      reload_cfg()
      local ok = load_logic()
      local aok, res = call("apply", "dev reload")
      dev_out("reload: %s, apply: %s %s", tostring(ok), tostring(aok), tostring(res))
    elseif cmd == "apply" or cmd == "unapply" or cmd == "status" then
      local ok, res = call(cmd, "dev")
      dev_out("%s: %s%s", cmd, ok and "" or "ERROR ", tostring(res))
    elseif cmd == "run" then
      dev_out("run %s: %s", arg, run_probe(arg))
    elseif cmd == "dump" then
      local ok, res = pcall(function()
        local inspector = require("dctmk.inspector")
        local out = dir .. "/../_dump"
        local s = inspector.dump_all(out, DCT.json)
        return string.format("%d settings, %d assets", #s.settings, #s.assets)
      end)
      dev_out("dump: %s%s", ok and "" or "ERROR ", tostring(res))
    elseif cmd then
      dev_out("unknown command: %s", cmd)
    end
  end
end

-- Wiring --------------------------------------------------------------------
-- Commands left over from an earlier session are dropped, not run (12.12.2026:
-- a stale test command changed a value before the mod saw the game's original).
if cfg.dev then write(dev_dir .. "/cmd.txt", "") end
load_logic()

-- Wall shelf heights early (0.11.0): shelves register their cable levels while a save
-- loads, before "game ready". The code patch patches/tower_levels.json needs the 48 cm
-- entry by then, so it is set at mod load and after every map load as well.
local function early(reason)
  local ok, res = call("early_heights", reason)
  if not ok then DCT.warn("early heights (%s): %s", reason, tostring(res))
  elseif res then DCT.log("%s", tostring(res)) end
end
pcall(early, "mod load")
DCT.on("map_loaded", function() early("map loaded") end)

-- The code patch must also be active before the first save's shelves register. DCT ModKit
-- 0.2.0 syncs code patches only at "map loaded"/"game ready"; on a fresh game start that
-- came about one second AFTER the save had loaded (measured 12.12.2026, 21:22), so towers
-- of the first loaded save registered without the patch. So ask the kit to sync once all
-- mods are loaded: the kit reads patches/*.json only AFTER main.lua (a sync requested from
-- main.lua itself found no patch yet, measured 21:25). Uses a ModKit internal: with another
-- ModKit version this does nothing and the patch only acts from the second load of a session.
DCT.on("mods_loaded", function()
  local ok, e = pcall(function() require("dctmk.kit").request_reapply() end)
  if ok then DCT.log("early code patch sync requested")
  else DCT.warn("early code patch sync not possible: %s", tostring(e)) end
end)

if cfg.dev then
  DCT.every(1000, function()
    local ok, e = pcall(dev_poll)
    if not ok then DCT.warn("dev channel: %s", tostring(e)) end
  end)
end

local function apply(reason)
  local ok, res = call("apply", reason)
  if ok then DCT.log("%s", tostring(res)) else DCT.warn("apply (%s): %s", reason, tostring(res)) end
end

DCT.on("game_ready", function() apply("game ready") end)
DCT.on("data_reloaded", function() reload_cfg(); apply("Ctrl+F7") end)

-- Co-op: everything is set on the host only and nothing is measured with a guest (README). The host is told once per
-- world when another player is in the game, because guests (without the mod) may see raised cables on the wrong
-- height, and a guest who removes the upper shelf of a stack drops its cables to the floor.
local told = false
pcall(DCT.on_spawn, "DCTGameState", function() told = false end)
DCT.every(3000, function()
  if told or not DCT.world() or not DCT.has_authority() then return end
  local ok, n = pcall(function() return DCT.game_state().PlayerArray:GetArrayNum() end)
  if not (ok and type(n) == "number" and n > 1) then return end
  told = true
  DCT.log("co-op: other players are in this game. Not measured with guests: raised cables may look like ~1 m high to them, and a guest who removes the upper shelf of a stack drops its cables to the floor.")
  local text
  if DCT.language() == "de" then
    text = "Cable Management: Mitspieler im Spiel. Angehobene Kabel sehen sie evtl. auf ca. 1 m. Baut ein Mitspieler das obere Regal ab, fallen die Kabel auf den Boden."
  else
    text = "Cable Management: other players in the game. They may see raised cables at about 1 m. If a guest removes the upper shelf, its cables fall to the floor."
  end
  pcall(DCT.toast, text, "warning")
end)
