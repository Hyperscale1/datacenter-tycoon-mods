-- Fast Feet: your own character walks and sprints faster.
--
-- How the game moves the character (read from the game's machine code on 14 Dec 2026 and
-- checked in the game: at x1.5 the log shows walking 160 -> 240 and sprinting 400 -> 600 cm/s):
-- UDCTCharacterMovementComponent::GetMaxSpeed() blends
-- MaxWalkSpeed (walking, 160 cm/s) and SprintSpeed (sprinting, 400 cm/s), then multiplies
-- the result by a strafe / backward factor and by the drink boost of the character
-- (SpeedBoostMultiplier, coffee = 1.2). The character's own tick reads the same two values
-- for the head bob and the sprint field of view, so both stay in step when both values are
-- scaled by the same factor.
--
-- This mod multiplies exactly these two values on the movement component of your own
-- character by "speed_factor". Nothing is written to the save: the values live on the
-- movement component, which the game creates anew for every loaded game.
--
-- Rules the mod keeps:
--   * only the character you control yourself (IsLocallyControlled), never another player's, unless "coop_guests" is on;
--   * single player or co-op host; as a co-op guest only when the host's "coop_guests" is on, with the HOST's speeds;
--   * "coop_host" = false: only while nobody else is in the game.
--
-- Why guests need the host ("coop_guests", default off): the host simulates every guest's walking with its own copy of
-- the guest's character and corrects the guest when the two differ. A guest that only changes its own PC would be thrown
-- back all the time. So both sides use the same speeds: the host changes its copies of the guests' characters and
-- shares the two speeds (coop.lua), the guest's mod sets them on its own character. Speeds, not the factor: should the
-- game send the host's value to the guest, it is not multiplied a second time. A guest WITHOUT the mod is slower on its
-- own PC than on the host and would be corrected too: turn it on only when everybody has the mod.
--
-- The values are checked once a second. A value the game changed itself (a new character,
-- a game update that sets the speed at run time) is taken as the new base value, so the
-- factor never stacks on top of itself. Switching off puts the base values back.

local VERSION = "1.1.0"

-- Defaults = the shipped config.json, so the mod works the same without it.
local DEFAULTS = { speed_factor = 1.5, coop_host = true, coop_guests = false, toggle_key = "F8" }

-- Allowed range of the factor, the same as the "settings" list in mod.json. The launcher
-- only offers these values, but config.json can be edited by hand, so they are checked here too.
local FACTOR_MIN, FACTOR_MAX = 1.0, 2.0

-- Sanity limits (cm/s) for what is read from the game. A value outside them (wrong object,
-- game update) is left alone.
local WALK_LIMIT, SPRINT_LIMIT = 1500, 3000

-- Co-op: role of this PC and the host's settings for guests (see coop.lua).
local coop = assert(loadfile(DCT.mod.dir .. "/coop.lua", "t", setmetatable({ DCT = DCT }, { __index = _G })))()

local cfg = DCT.config(DEFAULTS)

local function factor_from_config()
  local v = tonumber(cfg.speed_factor)
  if v == nil then
    DCT.warn("speed_factor is not a number (%s), using %g", tostring(cfg.speed_factor), DEFAULTS.speed_factor)
    v = DEFAULTS.speed_factor
  end
  local f = math.min(math.max(v, FACTOR_MIN), FACTOR_MAX)
  if f ~= v then DCT.warn("speed_factor %g is outside %g..%g, using %g", v, FACTOR_MIN, FACTOR_MAX, f) end
  return f
end

-- Only numbers, strings and booleans live here, never engine objects: they must not be
-- kept across a world change.
local state = {
  factor = factor_from_config(),
  enabled = true,   -- the toggle key; not saved
  recs = {},        -- movement component name -> { walk0, sprint0, walk1, sprint1 }
  reported = nil,   -- last "active / inactive" line written to the log
  last_err = nil,
  rebases = 0,
  lang_code = nil,
}

-- Texts ------------------------------------------------------------------------------

local TXT = {
  en = {
    on = "Fast Feet on (x%s)",
    off = "Fast Feet off",
    guest = "Fast Feet: the host decides about your speed",
    coop = "Fast Feet: off while others play with you (setting \"Also active as co-op host\")",
  },
  de = {
    on = "Fast Feet an (x%s)",
    off = "Fast Feet aus",
    guest = "Fast Feet: Der Host entscheidet über dein Tempo",
    coop = "Fast Feet: aus, solange andere mitspielen (Einstellung \"Auch als Koop-Host aktiv\")",
  },
}

local function lang()
  if state.lang_code == nil then
    state.lang_code = "en"
    local lib = DCT.object("/Script/Engine.Default__KismetInternationalizationLibrary")
    if lib then
      local ok, s = pcall(function() return DCT.value(lib:GetCurrentLanguage()) end)
      local c = ok and tostring(s):lower():match("^(%a%a)") or nil
      if c and TXT[c] then state.lang_code = c end
    end
  end
  return TXT[state.lang_code] or TXT.en
end

-- 1.5 -> "1.5", 2 -> "2"; the German texts get a decimal comma.
local function fmt(n)
  local s = string.format("%.2f", n)
  s = s:gsub("0+$", "")
  s = s:gsub("%.$", "")
  if state.lang_code == "de" then s = s:gsub("%.", ",") end
  return s
end

local function toast(msg, kind)
  DCT.log("%s", msg)
  local sub = DCT.find("BaquSteamMPSubsystem")
  if not sub then return end
  local okt, ft = pcall(FText, msg)
  if okt then pcall(function() sub:PushNotification(ft, kind or 0) end) end
end

-- Who may be changed, and when ---------------------------------------------------------

local function is_valid(o)
  if o == nil then return false end
  local ok, v = pcall(function() return o:IsValid() end)
  return ok and v == true
end

-- Is anybody else in this game? Measured in single player (14.12.2026):
--  * BaquSteamMPSubsystem:IsInSession() is true,
--  * there are two BaquPlayerState objects, both bIsHost = true, slot 0, one of them without a pawn.
-- So neither tells single player from co-op. What should: a guest's player state has
-- bIsHost = false, and a guest's character is not controlled locally. Not tried with a real guest.
-- Returns true / false, or nil when it could not be read (the caller then errs on the safe side).
local function others_present()
  local ok, found = pcall(function()
    for _, ps in ipairs(DCT.find_all("BaquPlayerState")) do
      if is_valid(ps) and not tostring(DCT.value(ps:GetFullName())):find("Default__", 1, true) then
        if ps.bIsHost == false then return true end
      end
    end
    for _, ch in ipairs(DCT.find_all("DCTCharacter")) do
      if is_valid(ch) and not tostring(DCT.value(ch:GetFullName())):find("Default__", 1, true) then
        if ch:IsLocallyControlled() ~= true then return true end
      end
    end
    return false
  end)
  if ok then return found end
  return nil
end

-- true, or false and a short reason ("off", "guest", "coop"). A guest only follows the host's speeds.
local function allowed()
  if coop.role() == "guest" then
    local host = coop.host_values(2)
    state.from_host = host and host[1] > 0 and host[2] > 0 and { walk = host[1], sprint = host[2] } or nil
    if not state.from_host then return false, "guest" end
    return true
  end
  state.from_host = nil
  if not state.enabled then return false, "off" end
  if not DCT.has_authority() then return false, "guest" end
  if cfg.coop_host == false and others_present() ~= false then return false, "coop" end
  return true
end

-- The movement components of the characters this player controls (normally one). all = true (host with "coop_guests"):
-- the guests' characters too.
local function own_movements(all)
  local out = {}
  for _, ch in ipairs(DCT.find_all("DCTCharacter")) do
    local own = false
    local ok, mv = pcall(function()
      -- The class default object is no character in the world.
      if tostring(DCT.value(ch:GetFullName())):find("Default__", 1, true) then return nil end
      own = ch:IsLocallyControlled() == true
      if not (own or all) then return nil end
      return ch.CharacterMovement
    end)
    if ok and is_valid(mv) then
      local okn, name = pcall(function() return DCT.value(mv:GetFullName()) end)
      if okn and type(name) == "string" then out[#out + 1] = { name = name, mv = mv, own = own } end
    end
  end
  return out
end

-- Following and restoring the two speed values ----------------------------------------

local function near(a, b) return math.abs(a - b) < 0.01 end

-- Both values or nil. Never one without the other: walking faster but sprinting at the old
-- speed would shrink the sprint.
local function read_pair(mv)
  local ok, walk, sprint = pcall(function() return mv.MaxWalkSpeed, mv.SprintSpeed end)
  if ok and type(walk) == "number" and type(sprint) == "number" then return walk, sprint end
  return nil
end

-- The base value of one speed ("walk" or "sprint"): what the game has now, unless the value
-- is still the one this mod set last time. Second result: the game changed it by itself.
local function plan(rec, key, cur, limit)
  local last = rec[key .. "1"]
  local changed = last ~= nil and not near(cur, last)
  if last == nil or changed then rec[key .. "0"] = cur end
  local base = rec[key .. "0"]
  if base <= 0 or base > limit then return nil, changed end
  return base, changed
end

local function follow(name, mv, rec)
  local walk, sprint = read_pair(mv)
  if walk == nil then
    if not rec.warned then
      rec.warned = true
      DCT.warn("MaxWalkSpeed / SprintSpeed cannot be read on %s (game update?), leaving it alone", name)
    end
    return
  end
  local bw, cw = plan(rec, "walk", walk, WALK_LIMIT)
  local bs, cs = plan(rec, "sprint", sprint, SPRINT_LIMIT)
  if not (bw and bs) then
    if not rec.warned then
      rec.warned = true
      DCT.warn("speed values out of the expected range (walk %g, sprint %g), leaving them alone", walk, sprint)
    end
    return
  end
  local f, hs = state.factor, state.from_host
  local tw, ts = bw * f, bs * f
  if hs then   -- guest: the host's speeds, never slower than the game and never more than the highest factor
    tw = math.min(math.max(hs.walk, bw), bw * FACTOR_MAX)
    ts = math.min(math.max(hs.sprint, bs), bs * FACTOR_MAX)
    f = tw / bw
  end
  rec.walk1, rec.sprint1 = tw, ts
  if not near(walk, tw) then mv.MaxWalkSpeed = tw end
  if not near(sprint, ts) then mv.SprintSpeed = ts end
  if not rec.logged then
    rec.logged = true
    DCT.log("character: walking %g -> %g, sprinting %g -> %g cm/s (x%g)", bw, tw, bs, ts, f)
  elseif (cw or cs) and state.rebases < 6 then
    state.rebases = state.rebases + 1
    DCT.log("the game changed a speed value itself (walk %g, sprint %g), following it (%d/6)", walk, sprint, state.rebases)
  end
end

-- Puts back the base values, but only where the value is still the one this mod set.
local function restore(mv, rec)
  local walk, sprint = read_pair(mv)
  if walk == nil then return end
  if rec.walk0 and rec.walk1 and near(walk, rec.walk1) then mv.MaxWalkSpeed = rec.walk0 end
  if rec.sprint0 and rec.sprint1 and near(sprint, rec.sprint1) then mv.SprintSpeed = rec.sprint0 end
end

local function report_state(run, why)
  local now
  if run then now = state.from_host and "active (the host's speeds)" or string.format("active (x%g)", state.factor) else now = "inactive: " .. tostring(why) end
  if now ~= state.reported then
    state.reported = now
    DCT.log("%s", now)
  end
end

local function tick()
  local run, why = allowed()
  local seen = {}
  local host = coop.role() == "host"
  local guests_too = run and host and cfg.coop_guests == true
  local own_rec = nil
  for _, m in ipairs(own_movements(host)) do
    local run = run and (guests_too or m.own)
    seen[m.name] = true
    local rec = state.recs[m.name]
    if run then
      if rec == nil then
        rec = {}
        state.recs[m.name] = rec
      end
      follow(m.name, m.mv, rec)
      if m.own then own_rec = rec end
    elseif rec ~= nil then
      restore(m.mv, rec)
      state.recs[m.name] = nil
    end
  end
  -- Components that are gone (world change) are forgotten.
  for name in pairs(state.recs) do
    if not seen[name] then state.recs[name] = nil end
  end
  -- 0 / 0 when guests get nothing. The entry is only made when "coop_guests" is on; one that exists is kept up to date.
  if host and not guests_too then coop.share({ 0, 0 }, true)
  elseif own_rec and own_rec.walk1 then coop.share({ own_rec.walk1, own_rec.sprint1 }) end
  report_state(run, why)
end

-- Errors go to the log once, not every second.
local function safe_tick()
  local ok, err = pcall(tick)
  if ok then
    state.last_err = nil
  else
    if tostring(err) ~= state.last_err then DCT.warn("tick: %s", tostring(err)) end
    state.last_err = tostring(err)
  end
end

-- Switch on / off by key --------------------------------------------------------------

local function toggle()
  if coop.role() == "guest" then toast(lang().guest, 2) return end
  state.enabled = not state.enabled
  safe_tick()
  local T = lang()
  local run, why = allowed()
  if run then
    toast(string.format(T.on, fmt(state.factor)), 1)
  elseif why == "off" then
    toast(T.off, 0)
  elseif why == "guest" then
    toast(T.guest, 2)
  else
    toast(T.coop, 2)
  end
end

-- Start ---------------------------------------------------------------------------------

-- Once a second is enough: a new character is changed within a second of the load.
DCT.every(1000, safe_tick)

local okk, errk = pcall(DCT.key, tostring(cfg.toggle_key), nil, toggle)
if not okk then DCT.warn("key %s not bound: %s", tostring(cfg.toggle_key), tostring(errk)) end

-- Ctrl+F7 (DCT ModKit hot reload): read config.json again; the next tick applies the new factor.
DCT.on("data_reloaded", function()
  local fresh = DCT.config(DEFAULTS)
  for k, v in pairs(fresh) do cfg[k] = v end
  state.factor = factor_from_config()
  DCT.log("config.json read again: speed factor x%g", state.factor)
end)

-- Writes what the game looks like into UE4SS.log, once per loaded game.
DCT.on("game_ready", function()
  coop.reset()
  DCT.log("game ready: authority=%s, others present=%s, factor x%g, toggle key %s",
    tostring(DCT.has_authority()), tostring(others_present()), state.factor, tostring(cfg.toggle_key))
end)

DCT.log("Fast Feet %s loaded: factor x%g, co-op host %s", VERSION, state.factor, tostring(cfg.coop_host ~= false))
