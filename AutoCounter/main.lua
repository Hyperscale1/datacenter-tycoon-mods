-- Auto Counteroffer: when a rival company wants to poach one of your employees, the mod answers with the game's own
-- counteroffer (the same as the "Counteroffer" button of the banner). Host only.
--
-- What the game has (header dump, build 27393617) and what was measured on 17 Dec 2026 (single player, as host):
--   UDCTStaffComponent.Poach = FDCTPoachOffer { EmployeeId, Rival, CounterSalary, ExpiresAt }. Measured: with no offer
--   EmployeeId is -1 (Rival "", CounterSalary 0, ExpiresAt 0). ExpiresAt is on the staff clock (UDCTStaffComponent.Clock).
--   ADCTPlayerController:ServerAnswerPoach(true) on the host's controller = counteroffer. Measured with an offer that was
--   written into Poach by a test (the game's own offer could not be waited for): the employee's salary became
--   CounterSalary (182 -> 227.5 = x1.25 = DCTStaffSettings.PoachCounterRaise), MoodTarget +10, LoyalUntil = Clock + 3600 s
--   (PoachLoyalMinutes 60), Poach was empty again at once, no money was taken at that moment.
--
-- What this mod does: every second (host only) it looks at Poach. A new open offer (EmployeeId >= 0 and ExpiresAt is
-- later than Clock) is answered once with ServerAnswerPoach(true). It checks one second later that the offer is gone and
-- tells you (toast and log) who stays and what the salary is now. The counteroffer is not free: the employee's salary
-- goes up by the game's raise (25 %) for good, every time. It costs what the game charges for it, nothing is made up.
-- If the offer is still there after the answer, it asks once more and then leaves the offer to you.
-- Nothing is written to the save, nothing is kept across a world (only plain values).

local VERSION = "1.0.1"
local DEFAULTS = { enabled = true, notify = true, toggle_key = "F9", lang = "auto" }
local cfg = DCT.config(DEFAULTS)

local TEXT = {
  en = {
    kept = "%s stays: counteroffer sent (rival: %s). Salary %.0f -> %.0f.",
    kept_plain = "Counteroffer sent for %s (rival %s).",
    closed = "The offer for %s is closed, but the salary did not change. Did another player answer it?",
    failed = "The counteroffer for %s did not go through. The offer is still open: answer it yourself.",
    on = "Auto counteroffer: on",
    off = "Auto counteroffer: off",
    guest = "Auto counteroffer: only the host answers offers.",
  },
  de = {
    kept = "%s bleibt: Gegenangebot geschickt (Rivale: %s). Gehalt %.0f -> %.0f.",
    kept_plain = "Gegenangebot für %s geschickt (Rivale %s).",
    closed = "Das Angebot für %s ist zu, das Gehalt ist aber gleich geblieben. Hat ein Mitspieler geantwortet?",
    failed = "Das Gegenangebot für %s ging nicht durch. Das Angebot ist noch offen: bitte selbst beantworten.",
    on = "Auto-Gegenangebot: an",
    off = "Auto-Gegenangebot: aus",
    guest = "Auto-Gegenangebot: nur der Host beantwortet Angebote.",
  },
}

local function T()
  local want = tostring(cfg.lang or "auto"):lower()
  if not TEXT[want] then want = DCT.language() end
  return TEXT[want] or TEXT.en
end

local function valid(o)
  local ok, r = pcall(function() return o ~= nil and o:IsValid() end)
  return ok and r == true
end

local function num(v) return tonumber(v) end

local function toast(msg, kind)
  if cfg.notify == false then return end
  pcall(DCT.toast, msg, kind or "info")
end

local function staff()
  local c = DCT.find("DCTStaffComponent")
  return valid(c) and c or nil
end

-- One reading, plain values only. nil without a staff component.
local function read()
  local c = staff()
  if not c then return nil end
  local r = {}
  local ok = pcall(function()
    local p = c.Poach
    r.id, r.cs, r.exp, r.clock = num(p.EmployeeId), num(p.CounterSalary), num(p.ExpiresAt), num(c.Clock)
    r.rival = DCT.value(p.Rival)
  end)
  if not ok or r.id == nil or r.clock == nil then return nil end
  -- the employee, found by ID; the array is only read up to its length
  local n = 0
  pcall(function() n = c.Employees:GetArrayNum() end)
  for i = 1, n do
    local okm, who = pcall(function()
      local e = c.Employees[i]
      if num(e.ID) == r.id then return { name = DCT.value(e.Name), salary = num(e.Salary) } end
    end)
    if okm and who then r.who = who break end
  end
  return r
end

local function is_host()
  if not DCT.world() or not DCT.has_authority() then return false end
  local gs = DCT.game_state()
  if not gs then return false end
  local ok, a = pcall(function() return gs:HasAuthority() end)
  return not (ok and a == false)
end

local function open_offer(r)
  return r ~= nil and r.id >= 0 and r.exp ~= nil and r.exp > r.clock
end

local function key_of(r) return string.format("%d|%.2f", r.id, r.exp) end

local answered = nil     -- key of the offer that was answered last (plain text)
local retried = nil      -- key of the offer that was answered a second time
local busy = false
local world = 0          -- counts worlds: a result check of the world before does nothing

local function answer(offer)
  local pc = DCT.player()
  if not valid(pc) then return false, "no player controller" end
  local ok, e = pcall(function() pc:ServerAnswerPoach(true) end)
  return ok, e
end

local function check_result(offer, salary_before, w)
  if w ~= world then return end
  local r = read()
  local still = r and open_offer(r) and key_of(r) == key_of(offer)
  local t = T()
  local name = offer.who and offer.who.name or ("#" .. tostring(offer.id))
  if still then
    if retried ~= key_of(offer) then
      retried = key_of(offer)
      DCT.log("AutoCounter: offer for %s still open after the answer, asking once more", name)
      local ok, e = answer(offer)
      if not ok then DCT.warn("second answer failed: %s", tostring(e)) end
      DCT.after(1000, function() check_result(offer, salary_before, w) end)
      return
    end
    DCT.warn("the counteroffer for %s (employee %d) did not go through; the offer is left to the player", name, offer.id)
    toast(string.format(t.failed, name), "warning")
    busy = false
    return
  end
  -- gone: read the employee's salary now
  local after = nil
  local c = staff()
  if c then
    local n = 0
    pcall(function() n = c.Employees:GetArrayNum() end)
    for i = 1, n do
      local okm, s = pcall(function()
        local e = c.Employees[i]
        if num(e.ID) == offer.id then return num(e.Salary) end
      end)
      if okm and s then after = s break end
    end
  end
  if after and salary_before and after <= salary_before then
    -- in co-op every player can answer the banner in the same second
    DCT.log("AutoCounter: the offer for %s is closed, salary still %.2f (answered by another player, or refused?)", name, after)
    toast(string.format(t.closed, name), "info")
  elseif after and salary_before then
    DCT.log("AutoCounter: %s stays; salary %.2f -> %.2f (rival %s, offer %.2f)", name, salary_before, after, offer.rival, offer.cs or 0)
    toast(string.format(t.kept, name, tostring(offer.rival), salary_before, after), "success")
  else
    DCT.log("AutoCounter: counteroffer sent for %s (rival %s); the employee is not in the list any more", name, offer.rival)
    toast(string.format(t.kept_plain, name, offer.rival), "info")
  end
  busy = false
end

local function poll()
  if busy or cfg.enabled == false then return end
  if not is_host() then return end
  local r = read()
  if not open_offer(r) then return end
  local k = key_of(r)
  if k == answered then return end
  answered = k
  busy = true
  local salary_before = r.who and r.who.salary or nil
  DCT.log("AutoCounter: offer for %s from '%s': counter salary %s, %.0f s left; answering with the counteroffer",
    r.who and r.who.name or ("#" .. r.id), tostring(r.rival), tostring(r.cs), r.exp - r.clock)
  local ok, e = answer(r)
  if not ok then
    DCT.warn("ServerAnswerPoach failed: %s", tostring(e))
    busy = false
    return
  end
  local w = world
  DCT.after(1000, function()
    local okc, ec = pcall(check_result, r, salary_before, w)
    if not okc and w == world then DCT.warn("result check failed: %s", tostring(ec)); busy = false end
  end)
end

DCT.log("Auto Counteroffer %s loaded: %s", VERSION, cfg.enabled == false and "off" or "on")

-- A new world: forget what was answered (plain text only, nothing else is kept).
pcall(DCT.on_spawn, "DCTGameState", function() answered, retried, busy, world = nil, nil, false, world + 1 end)

DCT.on("game_ready", function()
  if not is_host() then
    DCT.log("AutoCounter: not active as co-op guest (the host answers the offers)")
    return
  end
  answered, retried, busy = nil, nil, false
end)

DCT.on("data_reloaded", function()
  local fresh = DCT.config(DEFAULTS)
  for k, v in pairs(fresh) do cfg[k] = v end
end)

-- Switch on and off while playing (not saved: after a restart the setting of the launcher applies).
local function toggle()
  if DCT.game_state() and not is_host() then toast(T().guest, "warning") return end
  cfg.enabled = not (cfg.enabled ~= false)
  DCT.log("AutoCounter: %s by key", cfg.enabled and "on" or "off")
  toast(cfg.enabled and T().on or T().off, cfg.enabled and "success" or "info")
end
local okk, errk = pcall(DCT.key, tostring(cfg.toggle_key or "F9"), nil, toggle)
if not okk then DCT.warn("key %s not bound: %s", tostring(cfg.toggle_key), tostring(errk)) end

DCT.every(1000, function()
  local ok, e = pcall(poll)
  if not ok then DCT.warn("poll: %s", tostring(e)) busy = false end
end)
