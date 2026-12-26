-- Big UPS: the two UPS units of the game carry more power and charge faster.
--
-- What the game has (header dump, build 27393617):
--   ADCTUps / ADCTUpsLarge are distributors (ADCTDistributor -> ADCTUtilityActor). Own fields: BackupSeconds,
--   ChargeKW, WearPerFullDischarge, Charge, bOnBattery, LoadKW, BatteryDrawKW. The 8 kW / 30 kW of the game text is
--   ADCTUtilityActor.CapacityKW (offset 0x318), the same field the transformers use. Measured on a running UPS
--   (17 Dec 2026): CapacityKW is read live and divides the discharge (draw / CapacityKW / BackupSeconds). That it is
--   also the overload limit is NOT measured yet (see README). The mod logs the values it finds and changes.
--
-- What this mod changes (solo or co-op host):
--   * CapacityKW of every UPS  -> setting ups_kw / ups_large_kw
--   * ChargeKW   of every UPS  -> the game's own value times ups_charge_factor / ups_large_charge_factor
-- BackupSeconds and WearPerFullDischarge are NOT touched (Marvin's decision 17 Dec 2026).
-- The values are not saved in the save game (as with transformers): the mod sets them again after loading and
-- checks every two seconds for new devices. Nothing is kept across a world: only object paths, never objects.
-- Co-op guest with this mod: the host simulates the UPS, and CapacityKW is not in the ModKit's list of values the game
-- sends to guests. So the guest's own copy gets the HOST's capacity (coop.lua), for what this PC shows. ChargeKW is left
-- alone there: only the host charges.

local VERSION = "1.1.0"

-- Defaults = the shipped config.json, so the mod works the same without it.
local DEFAULTS = { ups_kw = 40, ups_large_kw = 150, ups_charge_factor = 5, ups_large_charge_factor = 5 }

-- The most special class first (ADCTUpsLarge is an ADCTUps too). `game` = value named in the game text, used
-- only to warn when a device has something else (game update?). Limits are the same as in mod.json: never below
-- the game's value, at most 10 times.
local KINDS = {
  { class = "DCTUpsLarge", name = "large UPS", kw_key = "ups_large_kw", charge_key = "ups_large_charge_factor", game_kw = 30 },
  { class = "DCTUps", name = "UPS", kw_key = "ups_kw", charge_key = "ups_charge_factor", game_kw = 8 },
}

-- Co-op: role of this PC and the host's settings for guests (see coop.lua).
local coop = assert(loadfile(DCT.mod.dir .. "/coop.lua", "t", setmetatable({ DCT = DCT }, { __index = _G })))()

local cfg = DCT.config(DEFAULTS)
local S = {}            -- checked settings
local state = {}        -- object path -> { base_charge, set_kw, set_charge }   (forgotten with every new world)
local warned = {}

local function valid(o)
  local ok, r = pcall(function() return o ~= nil and o:IsValid() end)
  return ok and r == true
end

-- A number from the config, clamped to lo..hi; a correction is logged as WARN.
local function number_setting(key, lo, hi)
  local v = tonumber(cfg[key])
  if v == nil then
    DCT.warn("%s is not a number (%s), using %s", key, tostring(cfg[key]), tostring(DEFAULTS[key]))
    v = DEFAULTS[key]
  end
  local s = math.min(math.max(v, lo), hi)
  if s ~= v then DCT.warn("%s %s is outside %g..%g, using %g", key, tostring(v), lo, hi, s) end
  return s
end

local function read_settings()
  S.kw, S.factor = {}, {}
  for _, k in ipairs(KINDS) do
    S.kw[k.kw_key] = number_setting(k.kw_key, k.game_kw, k.game_kw * 10)
    S.factor[k.charge_key] = number_setting(k.charge_key, 1, 10)
  end
end

local function is_a(obj, short)
  local c = DCT.object("/Script/AITycoon." .. short)
  if not valid(c) then return false end
  local ok, r = pcall(function() return obj:IsA(c) end)
  return ok and r == true
end

local function has_authority(actor)
  local ok, r = pcall(function() return actor:HasAuthority() end)
  return ok and r == true
end

local function kind_of(u)
  for _, k in ipairs(KINDS) do
    if is_a(u, k.class) then return k end
  end
end

local function path_of(u)
  local ok, full = pcall(function() return u:GetFullName() end)
  if not ok or type(full) ~= "string" then return nil end
  return full:match("^%S+%s+(.+)$")
end

local function close(a, b) return math.abs(a - b) < 0.01 end

-- Sets capacity and charge power of every UPS. Returns: devices found, values changed, and a text for the log with
-- what was read (before) and what was set (after) of the first device of each kind.
local function apply()
  if coop.role() ~= "host" then return 0, 0, "" end
  local found, changed, seen, notes = 0, 0, {}, {}
  for _, u in ipairs(DCT.find_all("DCTUps") or {}) do
    local path = valid(u) and has_authority(u) and path_of(u)
    local k = path and kind_of(u)
    if k then
      found = found + 1
      local st = state[path]
      if not st then st = {}; state[path] = st end

      local okC, cap = pcall(function() return u.CapacityKW end)
      local okG, chg = pcall(function() return u.ChargeKW end)
      local want_kw = S.kw[k.kw_key]

      if okC and type(cap) == "number" then
        if not (st.set_kw and close(cap, st.set_kw)) and not close(cap, k.game_kw) and not warned[k.kw_key] then
          warned[k.kw_key] = true
          DCT.warn("a %s had %g kW, expected the game's %g kW (game update, or CapacityKW is not the UPS limit?)",
            k.name, cap, k.game_kw)
        end
        if not close(cap, want_kw) and pcall(function() u.CapacityKW = want_kw end) then
          changed = changed + 1
          st.set_kw = want_kw
        end
      end

      if okG and type(chg) == "number" then
        -- The game's own value is what the device had before this mod touched it; if the game put another value
        -- back (not the one set here), that one is the new base.
        if st.set_charge == nil or not close(chg, st.set_charge) then st.base_charge = chg end
        local want = st.base_charge * S.factor[k.charge_key]
        if not close(chg, want) and pcall(function() u.ChargeKW = want end) then
          changed = changed + 1
          st.set_charge = want
        elseif close(chg, want) then
          st.set_charge = want
        end
      end

      if not seen[k.class] then
        seen[k.class] = true
        local okA, cap2 = pcall(function() return u.CapacityKW end)
        local okB, chg2 = pcall(function() return u.ChargeKW end)
        local okS, bs = pcall(function() return u.BackupSeconds end)
        notes[#notes + 1] = string.format("%s: capacity %s -> %s kW, charge %s -> %s kW, backup %s s (unchanged)",
          k.name, okC and tostring(cap) or "?", okA and tostring(cap2) or "?",
          okG and tostring(chg) or "?", okB and tostring(chg2) or "?", okS and tostring(bs) or "?")
      end
    end
  end
  return found, changed, table.concat(notes, "; ")
end

-- Co-op guest: the host's capacities on this PC's copies of the UPS. Returns how many were changed.
local function apply_guest()
  local host = coop.host_values(#KINDS)
  if not host then return 0 end
  local kw = {}
  for i, k in ipairs(KINDS) do kw[k.class] = math.min(math.max(host[i], k.game_kw), k.game_kw * 10) end
  local changed = 0
  for _, u in ipairs(DCT.find_all("DCTUps") or {}) do
    local k = valid(u) and kind_of(u)
    local okC, cap = pcall(function() return u.CapacityKW end)
    if k and okC and type(cap) == "number" and not close(cap, kw[k.class])
      and pcall(function() u.CapacityKW = kw[k.class] end) then changed = changed + 1 end
  end
  return changed
end

-- Only while a setting differs from the game (otherwise nothing to do, nothing to check).
local function needed()
  for _, k in ipairs(KINDS) do
    if not close(S.kw[k.kw_key], k.game_kw) or not close(S.factor[k.charge_key], 1) then return true end
  end
  return next(state) ~= nil   -- after Ctrl+F7 back to the game's values: set them back once
end

local function describe()
  return string.format("UPS %g kW (charge x%g), large UPS %g kW (charge x%g)", S.kw.ups_kw, S.factor.ups_charge_factor,
    S.kw.ups_large_kw, S.factor.ups_large_charge_factor)
end

read_settings()
DCT.log("Big UPS %s (start): %s", VERSION, describe())

-- Ctrl+F7 (DCT ModKit hot reload): read config.json again and apply at once.
DCT.on("data_reloaded", function()
  local fresh = DCT.config(DEFAULTS)
  for key, v in pairs(fresh) do cfg[key] = v end
  read_settings()
  local found, changed, notes = apply()
  DCT.log("Big UPS %s (Ctrl+F7): %s; %d devices, %d values set. %s", VERSION, describe(), found, changed, notes)
end)

-- A new world begins (a save starts loading): forget the world before. Only paths were kept.
pcall(DCT.on_spawn, "DCTGameState", function() state = {}; coop.reset() end)

-- After loading a game: set the values and log what was found (this is also the measurement).
DCT.on("game_ready", function()
  if coop.role() == "guest" then
    DCT.log("Big UPS: co-op guest, the host decides; %d capacities set to the host's values", apply_guest())
    return
  end
  local found, changed, notes = apply()
  DCT.log("Big UPS: %d devices found, %d values set. %s", found, changed, notes)
end)

-- Co-op: when another player is in the game, the host is told once per world that guests need the mod to see the values
-- (not measured on a guest, README). Not told when nothing is changed.
local told = false
pcall(DCT.on_spawn, "DCTGameState", function() told = false end)
local function coop_notice()
  if told or not coop.others_present() then return end
  told = true
  DCT.log("Big UPS: other players are in this game. The values apply to everyone; guests without the mod may still see the game's 8 / 30 kW (not measured).")
  local de = DCT.language() == "de"
  pcall(DCT.toast, de and "Big UPS: Mitspieler im Spiel. Die Werte gelten fuer alle, Mitspieler ohne Mod sehen evtl. noch 8/30 kW."
    or "Big UPS: other players in the game. The values apply to everyone; guests without the mod may still see 8/30 kW.", "info")
end

-- UPS built later, and any the game resets: checked every two seconds (few devices, cheap).
DCT.every(2000, function()
  local role = coop.role()
  if role == "guest" then
    apply_guest()
  elseif role == "host" then
    local values = {}
    for i, k in ipairs(KINDS) do values[i] = S.kw[k.kw_key] end
    coop.share(values)
    if needed() then
      apply()
      coop_notice()
    end
  end
end)
