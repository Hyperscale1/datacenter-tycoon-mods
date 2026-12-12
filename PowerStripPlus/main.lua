-- Power Strip Plus: power distributors ("power strips") carry more.
--
-- The game limits a distributor by its size, which you upgrade in the game:
-- 20 / 50 / 200 / 400 kW (DCTCableSettings.SplitterSizes, measured 12 Dec 2026).
-- This mod sets these four values. The game reads them live: the device shows the
-- new limit, and the overload warning moves with it (checked in game).
--
-- The game uses this one table for every distributor kind, so network switches
-- (measured) and probably coolant and water manifolds of the same size get the
-- same new value. Nothing goes into the save: a save only stores each
-- distributor's size, not the kW.
--
-- Changes game values, so it only acts with authority (solo or co-op host): the
-- DCT ModKit applies tweaks of host_only mods only then and puts the game's own
-- values back otherwise.

local VERSION = "1.0.0"

-- Defaults = the shipped config.json, so the mod works the same without it.
local DEFAULTS = { tier1_kw = 20, tier2_kw = 50, tier3_kw = 200, tier4_kw = 1200 }

-- Allowed range per size, the same as the "settings" list in mod.json. The
-- launcher only offers these values, but config.json can be edited by hand, so
-- they are checked here too. Never below the game's value, at most 10 times.
local LIMITS = { { 20, 200 }, { 50, 500 }, { 200, 2000 }, { 400, 4000 } }

local cfg = DCT.config(DEFAULTS)

-- Reads the four sizes from the config, clamped to LIMITS and never smaller
-- than the size below (otherwise an upgrade would lower the limit).
local function sizes_from_config()
  local sizes = {}
  for i = 1, 4 do
    local key = "tier" .. i .. "_kw"
    local lo, hi = LIMITS[i][1], LIMITS[i][2]
    local v = tonumber(cfg[key])
    if v == nil then
      DCT.warn("%s is not a number (%s), using %d", key, tostring(cfg[key]), DEFAULTS[key])
      v = DEFAULTS[key]
    end
    local s = math.min(math.max(v, lo), hi)
    if s ~= v then DCT.warn("%s %s is outside %d..%d, using %g", key, tostring(v), lo, hi, s) end
    if i > 1 and s < sizes[i - 1] then
      DCT.warn("%s %g is smaller than size %d, using %g", key, s, i - 1, sizes[i - 1])
      s = sizes[i - 1]
    end
    sizes[i] = s
  end
  return sizes
end

local function register(reason)
  local sizes = sizes_from_config()
  local set = {}
  for i = 1, 4 do set["SplitterSizes[" .. i .. "]"] = sizes[i] end
  DCT.tweak({ target = "settings:DCTCableSettings", set = set })
  DCT.log("%s %s (%s): sizes %s kW", "Power Strip Plus", VERSION, reason, table.concat(sizes, " / "))
end

register("start")

-- Ctrl+F7 (DCT ModKit hot reload) drops every tweak made from Lua: read
-- config.json again and register the values anew.
DCT.on("data_reloaded", function()
  local fresh = DCT.config(DEFAULTS)
  for k, v in pairs(fresh) do cfg[k] = v end
  register("Ctrl+F7")
end)

-- Writes what the game uses now into UE4SS.log, once per loaded game.
DCT.on("game_ready", function()
  local s = DCT.settings("DCTCableSettings")
  if not s then DCT.warn("DCTCableSettings not found"); return end
  local now = {}
  s.SplitterSizes:ForEach(function(i, e) now[#now + 1] = string.format("%g", e:get()) end)
  if #now ~= 4 then
    DCT.warn("the game has %d distributor sizes, this mod knows 4 (game update?)", #now)
  end
  if DCT.has_authority() then
    DCT.log("game uses %s kW", table.concat(now, " / "))
  else
    DCT.log("not active as co-op guest (the host decides); game values %s kW", table.concat(now, " / "))
  end
end)
