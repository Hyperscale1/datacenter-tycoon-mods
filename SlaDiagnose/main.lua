-- SLA Diagnose: shows why cloud customer SLAs break.
-- Read-only: it never writes game values. It reads them, shows toasts and
-- writes its own files inside this mod folder (reports/, _dev/).
--
-- main.lua stays small on purpose. The logic lives in diag.lua and can be
-- reloaded while the game runs (developer channel), so changes do not need a
-- game restart.

local cfg = DCT.config({
  lang = "auto",      -- "auto" = game language, or "en" / "de"
  toasts = true,      -- show in-game toasts
  report_key = "F6",  -- key for the full report
  sample_ms = 1000,   -- how often contracts and racks are checked
  dev = false,        -- developer channel: commands in _dev/cmd.txt
})

-- sample_ms is not in the launcher's settings list, but config.json can be edited by hand:
-- a text stopped the checks (the timer could not start), a tiny value checked far too often. So: 250..10000 ms.
do
  local v = tonumber(cfg.sample_ms)
  local c = math.floor(math.min(10000, math.max(250, v or 1000)) + 0.5)
  if v == nil or c ~= v then
    DCT.warn("config sample_ms = %s is not allowed (250..10000 ms), using %d", tostring(cfg.sample_ms), c)
  end
  cfg.sample_ms = c
end

local dir = DCT.mod.dir
local M = nil       -- current diag module
local state = {}    -- survives reloads of diag.lua (statistics, last events)

local function load_diag()
  local env = setmetatable({ DCT = DCT, CFG = cfg, STATE = state, MOD_DIR = dir }, { __index = _G })
  local chunk, err = loadfile(dir .. "/diag.lua", "t", env)
  if not chunk then DCT.warn("diag.lua not loaded: %s", tostring(err)); return false end
  local ok, mod = pcall(chunk)
  if not ok or type(mod) ~= "table" then DCT.warn("diag.lua failed: %s", tostring(mod)); return false end
  M = mod
  DCT.log("diag.lua %s loaded (lang %s, dev %s)", tostring(M.VERSION), tostring(cfg.lang), tostring(cfg.dev))
  return true
end

-- Calls a function of diag.lua; errors are caught and returned as text.
local function call(name, ...)
  if not (M and type(M[name]) == "function") then return false, "diag.lua has no " .. name end
  local ok, res = pcall(M[name], ...)
  return ok, res
end

-- Developer channel ---------------------------------------------------------
-- One command per line in _dev/cmd.txt; only the names below are accepted.
local DEV_COMMANDS = { probe = true, report = true, toast = true, sample = true }
local dev_dir = dir .. "/_dev"

local function dev_out(fmt, ...)
  local msg = string.format(fmt, ...)
  local f = io.open(dev_dir .. "/out.txt", "ab")
  if f then f:write(os.date("%H:%M:%S "), msg, "\n"); f:close() end
  DCT.log("dev: %s", msg)
end

local function dev_poll()
  local f = io.open(dev_dir .. "/cmd.txt", "rb")
  if not f then return end
  local src = f:read("a")
  f:close()
  if not src or src:match("^%s*$") then return end
  local w = io.open(dev_dir .. "/cmd.txt", "wb")
  if w then w:close() end
  for line in src:gmatch("[^\r\n]+") do
    local cmd, arg = line:match("^%s*(%S+)%s*(.-)%s*$")
    if cmd == "reload" then
      dev_out("reload: %s", tostring(load_diag()))
    elseif cmd and DEV_COMMANDS[cmd] then
      local ok, res = call(cmd, arg)
      dev_out("%s: %s%s", cmd, ok and "" or "ERROR ", tostring(res))
    elseif cmd then
      dev_out("unknown command: %s", cmd)
    end
  end
end

-- Wiring --------------------------------------------------------------------
load_diag()

local last_tick_error = nil
DCT.every(cfg.sample_ms, function()
  if cfg.dev then
    local ok, e = pcall(dev_poll)
    if not ok then DCT.warn("dev channel: %s", tostring(e)) end
  end
  local ok, res = call("tick")
  if not ok then
    -- Log each distinct error once instead of every second.
    if res ~= last_tick_error then DCT.warn("tick: %s", tostring(res)) end
    last_tick_error = res
  else
    last_tick_error = nil
  end
end)

local ok_key, key_err = pcall(DCT.key, cfg.report_key, nil, function()
  local ok, res = call("report", "key")
  if not ok then DCT.warn("report: %s", tostring(res)) end
end)
if not ok_key then DCT.warn("key %s not bound: %s", tostring(cfg.report_key), tostring(key_err)) end

DCT.on("game_ready", function(gs)
  local ok, res = call("on_game_ready", gs)
  if not ok then DCT.warn("game_ready: %s", tostring(res)) end
end)
