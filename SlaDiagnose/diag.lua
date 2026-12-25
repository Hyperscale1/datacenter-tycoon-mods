-- SLA Diagnose: logic module. Loaded by main.lua (reloadable through the
-- developer channel, so changes need no game restart).
--
-- How the game measures an SLA (read from the game, 12.12.2026):
--   GameState.Cloud.Contracts[]: Offer.Sla (0.95/0.98/0.995), MeasuredSeconds,
--   UpSeconds, LiveAvailability, Racks[] slots with bUp and DownSeconds.
--   The SLA is an availability quota: it breaks when contract racks are down.
-- What this module adds: every tick it checks which contract racks are down,
-- asks the rack *why* (Runtime.Status, GetThrottleInfo, the devices feeding it,
-- the game's own device alerts) and books the lost contract seconds per cause.
--
-- Read-only: nothing here writes a game value. Output: toasts (the game's own
-- local notification system), the UE4SS console and files in this mod folder.
local M = { VERSION = "1.0.4" }
local json = DCT.json

-- Config (re-read on every reload, so config.json changes apply with "reload").
local C = DCT.config({
  lang = "auto",           -- "auto" = game language, or "en" / "de"
  toasts = true,
  toast_rack_down = true,  -- toast when a contract rack goes down
  toast_rack_up = true,    -- toast when it is back up
  toast_gap_s = 20,        -- at most one toast per rack and cause in this time
  report_toasts = 4,       -- contracts shown as toasts on the report key
  report_file = true,      -- write reports/*.txt on the report key
  toast_spacing_ms = 700,  -- gap between toasts (the game merges toasts sent at once)
})

-- The DCT Launcher only offers the ranges in mod.json "settings", but config.json can
-- be edited by hand: numbers outside the range are clamped, anything else falls back
-- to the default (logged once per load).
local function number_setting(key, lo, hi, default, whole)
  local raw = C[key]
  local v = tonumber(raw)
  if v == nil or v ~= v then
    if raw ~= nil then DCT.warn("config %s = %s is not a number, using %s", key, tostring(raw), tostring(default)) end
    v = default
  end
  local c = math.min(hi, math.max(lo, v))
  if whole then c = math.floor(c + 0.5) end
  if c ~= v then
    DCT.warn("config %s = %s is not allowed (%s..%s%s), using %s", key, tostring(v), tostring(lo), tostring(hi),
      whole and ", whole numbers" or "", tostring(c))
  end
  C[key] = c
end
number_setting("toast_gap_s", 5, 300, 20)
number_setting("report_toasts", 0, 10, 4, true)
number_setting("toast_spacing_ms", 200, 5000, 700)

-- Engine value helpers ------------------------------------------------------

local function utype(v)
  if type(v) ~= "userdata" then return type(v) end
  local ok, t = pcall(function() return v:type() end)
  return ok and t or "userdata"
end

local function unwrap(v)
  local t = utype(v)
  if t == "RemoteUnrealParam" or t == "LocalUnrealParam" then
    local ok, inner = pcall(function() return v:get() end)
    if ok then return inner end
  end
  return v
end

local function valid(o)
  if type(o) ~= "userdata" then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end

local function get(o, k)
  if o == nil then return nil end
  local ok, v = pcall(function() return o[k] end)
  if ok then return unwrap(v) end
  return nil
end

local function text(v)
  v = unwrap(v)
  if type(v) == "string" then return v end
  if type(v) ~= "userdata" then return v ~= nil and tostring(v) or nil end
  local ok, s = pcall(function() return v:ToString() end)
  if ok and type(s) == "string" then return s end
  return nil
end

local function obj_name(o)
  if not valid(o) then return nil end
  local ok, n = pcall(function() return o:GetFName():ToString() end)
  return ok and n or nil
end

local function plain(v)
  v = unwrap(v)
  if type(v) ~= "userdata" then return v end
  local t = utype(v)
  if t == "FString" or t == "FName" or t == "FText" then return text(v) end
  if t == "UScriptStruct" or t == "TArray" or t == "TMap" or t == "TSet" then return "<" .. t .. ">" end
  if valid(v) then return obj_name(v) end
  if t == "UObject" or t:match("^[UA]") then return nil end
  return "<" .. t .. ">"
end

local function num(v) v = plain(v); return type(v) == "number" and v or nil end

local function pick(v, fields)
  v = unwrap(v)
  if v == nil then return nil end
  local out = {}
  for _, f in ipairs(fields) do
    local ok, x = pcall(function() return v[f] end)
    out[f] = ok and plain(x) or "<err>"
  end
  return out
end

local function each(arr, fn)
  arr = unwrap(arr)
  if arr == nil then return 0, "nil array" end
  local n = 0
  local ok, e = pcall(function()
    arr:ForEach(function(i, elem)
      n = n + 1
      fn(i, unwrap(elem))
    end)
  end)
  return n, (not ok) and tostring(e) or nil
end

local function call_method(o, name, ...)
  if o == nil then return false, "nil object" end
  local args = table.pack(...)
  local ok, r = pcall(function() return o[name](o, table.unpack(args, 1, args.n)) end)
  if ok then return true, unwrap(r) end
  return false, tostring(r)
end

local function write(path, content)
  local f, e = io.open(path, "wb")
  if not f then return false, e end
  f:write(content)
  f:close()
  return true
end

-- Game enums (UE4SS header dump) ----------------------------------------------

local ST = { OFF = 0, MISSING = 1, PSU = 2, NOPOWER = 3, RUNNING = 4, THROTTLED = 5, NONET = 6, NETOUT = 7 }
local EV = { FULFILLED = 3, BREACHED = 4, TERMINATED = 5, CANCELLED = 6, RISK = 7, SPARE = 8, CHECKPOINT = 9 }
local MODE_CLOUD = 2
local DEMAND_TPS = 1
local TOAST = { INFO = 0, SUCCESS = 1, WARNING = 2, ERROR = 3 }
local COND_BROKEN = 2
local FULL = 0.999 -- slot.Delivered at or above this counts as full output
-- EDCTSupplyIssue -> group (what the player has to fix)
local SUPPLY_GROUP = { [1] = "power", [2] = "cooling", [3] = "cooling", [4] = "failure", [5] = "failure",
  [6] = "setup", [7] = "failure", [8] = "failure", [9] = "power", [10] = "failure", [11] = "failure" }
-- EDCTUtilityKind -> group for overloaded splitters
local KIND_GROUP = { [0] = "power", [1] = "cooling", [2] = "network", [5] = "power", [6] = "power" }

-- Language ------------------------------------------------------------------

local LANGS = {}
do
  local chunk = loadfile(MOD_DIR .. "/lang.lua", "t", {})
  local ok, t = pcall(chunk or function() return {} end)
  if ok and type(t) == "table" then LANGS = t end
end

local L_cache = nil
local function L()
  if L_cache then return L_cache end
  local want = tostring(C.lang or "auto"):lower()
  local code = LANGS[want] and want or nil
  if not code then
    local lib = StaticFindObject("/Script/Engine.Default__KismetInternationalizationLibrary")
    if valid(lib) then
      local ok, s = pcall(function() return lib:GetCurrentLanguage() end)
      local c = ok and text(s) or nil
      c = c and c:lower():match("^(%a%a)") or nil
      if c and LANGS[c] then code = c end
    end
  end
  L_cache = LANGS[code or "en"] or LANGS.en or {}
  M.lang = code or "en"
  return L_cache
end

local function tr(key, ...)
  local s = L()[key] or key
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end

-- Number and time formatting in the chosen language.
local function fmt_num(x, dec)
  if type(x) ~= "number" then return "?" end
  local s = string.format("%." .. (dec or 0) .. "f", x)
  local int, frac = s:match("^(-?%d+)%.?(%d*)$")
  if not int then return s end
  local sign = ""
  if int:sub(1, 1) == "-" then sign, int = "-", int:sub(2) end
  int = int:reverse():gsub("(%d%d%d)", "%1" .. (L().thousands or ",")):reverse()
  if int:sub(1, 1) == (L().thousands or ",") then int = int:sub(2) end
  return sign .. int .. ((frac ~= "" and (L().decimal or ".") .. frac) or "")
end

local function fmt_pct(x)
  if type(x) ~= "number" then return "?" end
  return fmt_num(x * 100, 2) .. " %"
end

local function fmt_dur(s)
  if type(s) ~= "number" then return "?" end
  if s < 0 then s = 0 end
  if s < 60 then return fmt_num(s, s < 10 and 1 or 0) .. " s" end
  local m = math.floor(s / 60)
  return string.format("%d:%02d min", m, math.floor(s - m * 60))
end

-- Toasts --------------------------------------------------------------------

local toast_sub = nil
local function toast_now(msg, kind)
  if not valid(toast_sub) then toast_sub = FindFirstOf("BaquSteamMPSubsystem") end
  if not valid(toast_sub) then return "BaquSteamMPSubsystem not found" end
  local okt, ft = pcall(FText, msg)
  if not okt then return "FText failed: " .. tostring(ft) end
  local ok, e = pcall(function() toast_sub:PushNotification(ft, kind or TOAST.INFO) end)
  return ok and "pushed" or ("push failed: " .. tostring(e))
end

-- Measured 12.12.2026: toasts pushed in the same moment are merged by the game
-- (of 4 only the last 2 showed). So toasts go through a queue with a gap.
local function pump()
  local q = STATE.toast_q
  if not q or #q == 0 then STATE.toast_pumping = false; return end
  STATE.toast_pump_at = os.time()
  local item = table.remove(q, 1)
  local ok, e = pcall(toast_now, item[1], item[2])
  if not ok then DCT.warn("toast: %s", tostring(e)) end
  DCT.after(C.toast_spacing_ms or 700, pump)
end

function M.toast(msg, kind)
  if not C.toasts then return "toasts off" end
  if msg == nil or msg == "" then msg = "SLA Diagnose: test toast" end
  STATE.toast_q = STATE.toast_q or {}
  if #STATE.toast_q >= 12 then table.remove(STATE.toast_q, 1) end
  STATE.toast_q[#STATE.toast_q + 1] = { msg, kind }
  -- Restart the pump if it is idle or got lost (e.g. after a reload).
  if not STATE.toast_pumping or os.time() - (STATE.toast_pump_at or 0) > 5 then
    STATE.toast_pumping = true
    pump()
  end
  return "queued"
end

local function toast_limited(key, msg, kind)
  STATE.toast_at = STATE.toast_at or {}
  local now = os.time()
  local last = STATE.toast_at[key]
  if last and now - last < (C.toast_gap_s or 20) then return end
  STATE.toast_at[key] = now
  M.toast(msg, kind)
end

-- Names ---------------------------------------------------------------------

local customers = nil
local function customer_name(idx)
  if not customers then
    customers = {}
    local s = DCT.settings("DCTCloudSettings")
    if s then each(get(s, "Customers"), function(i, c) customers[i] = text(get(c, "Name")) end) end
  end
  return (type(idx) == "number" and customers[idx + 1]) or ("#" .. tostring(idx))
end

local function rack_label(r)
  if not valid(r) then return "?" end
  local ok, n = call_method(r, "GetRackName")
  local s = ok and text(n) or nil
  if s and s ~= "" then return s end
  return obj_name(r) or "?"
end

local function device_label(d)
  if not valid(d) then return nil end
  local ok, n = call_method(d, "GetDeviceName")
  local s = ok and text(n) or nil
  if not s or s == "" then s = text(get(d, "DeviceName")) end
  if s and s ~= "" then return s end
  return obj_name(d)
end

-- The game's own device alerts (localized texts), keyed by object name.
local function device_alerts(gs)
  local list, by = {}, {}
  local infra = get(gs, "Infrastructure")
  if not valid(infra) then return list, by end
  local t = {}
  if not pcall(function() infra:GetDeviceAlerts(t) end) then return list, by end
  local function add(e)
    if e == nil then return end
    local a = { device = get(e, "Device"), actor = get(e, "Actor"), message = text(get(e, "Message")),
      hint = text(get(e, "Hint")), cause = num(get(e, "Cause")), racks = num(get(e, "Racks")) }
    a.device_name = obj_name(a.device)
    a.actor_name = obj_name(a.actor)
    list[#list + 1] = a
    if a.device_name then by[a.device_name] = a end
    if a.actor_name then by[a.actor_name] = by[a.actor_name] or a end
  end
  for _, v in pairs(t) do
    v = unwrap(v)
    if utype(v) == "TArray" then each(v, function(i, e) add(e) end)
    elseif type(v) == "table" then for _, e in ipairs(v) do add(unwrap(e)) end
    else add(v) end
  end
  return list, by
end

-- Diagnosis -----------------------------------------------------------------
-- A cause: { key (stable id for statistics), group, text, device (object) }

local function mk(group, key, txt, device) return { group = group, key = key, text = txt, device = device } end

local function first_valid(...)
  for i = 1, select("#", ...) do
    local o = select(i, ...)
    if valid(o) then return o end
  end
  return nil
end

local function device_cause(group, key, txt, dev)
  if valid(dev) and num(get(dev, "Condition")) == COND_BROKEN then
    return mk("failure", key .. "_broken", txt, dev)
  end
  return mk(group, key, txt, dev)
end

local function diagnose_rack(r, offer)
  local T = L()
  -- Co-op guest: a rack the host has not sent (yet) is empty here, that does not mean it is gone.
  if not valid(r) and not DCT.has_authority() then return mk("unknown", "rack_unknown", tr("rack_unknown")) end
  if not valid(r) then return mk("setup", "rack_missing", tr("rack_missing")) end
  if num(get(r, "RackMode")) ~= MODE_CLOUD then return mk("setup", "not_cloud", tr("not_cloud")) end
  local rt = get(r, "Runtime")
  local st = num(get(rt, "Status"))
  local net = num(get(r, "NetworkState")) or 0
  if st == ST.OFF then return mk("setup", "off", T.status[0]) end
  if st == ST.MISSING then return mk("failure", "missing_parts", T.status[1]) end
  if st == ST.PSU then return mk("power", "psu", T.status[2]) end
  if st == ST.NOPOWER then
    local dev = first_valid(get(rt, "PowerLimiter"), get(rt, "PowerRoot"), get(r, "PowerSource"))
    if not dev then return mk("power", "no_power_cable", tr("no_power_cable")) end
    return device_cause("power", "no_power", T.status[3], dev)
  end
  if st == ST.NONET then return mk("network", "no_network", T.status[6], get(r, "DataSource")) end
  if st == ST.NETOUT or net ~= 0 then
    local dev = first_valid(get(rt, "DataLink"), get(r, "DataSource"))
    return device_cause("network", "net_" .. tostring(net), T.net[net] or T.status[7], dev)
  end
  local okw, warming = call_method(r, "IsModeWarmingUp")
  if okw and warming == true then return mk("setup", "warming_up", tr("warming_up")) end
  local okt, ti = call_method(r, "GetThrottleInfo")
  local cause = okt and num(get(ti, "Cause")) or 0
  if cause and cause ~= 0 then
    local dev = get(ti, "Device")
    local group = SUPPLY_GROUP[cause] or "unknown"
    if cause == 9 and valid(dev) then group = KIND_GROUP[num(get(dev, "Kind")) or -1] or group end
    return device_cause(group, "supply_" .. cause, T.supply[cause] or ("supply " .. cause), dev)
  end
  if st == ST.THROTTLED then return mk("compute", "throttled", T.status[5]) end
  local min = num(get(offer, "MinTokensPerSecond")) or 0
  local okp, tps = call_method(r, "GetTokensPerSecond")
  tps = okp and num(tps) or nil
  if min > 0 and tps and tps < min then
    return mk("compute", "too_slow", tr("too_slow", fmt_num(tps), fmt_num(min)))
  end
  return mk("unknown", "unknown", tr("unknown_cause"))
end

-- "Rack 11: rack has no power (Power distributor 8: broken - game alert text)"
local function describe(cause, rack_name, alerts_by)
  local s = cause.text or "?"
  local dev = cause.device
  if valid(dev) then
    local a = alerts_by and alerts_by[obj_name(dev)]
    local detail
    if a and a.message and a.message ~= "" then
      detail = a.message
    else
      local cond = num(get(dev, "Condition"))
      detail = device_label(dev)
      if cond and cond ~= 0 and L().condition[cond] then detail = tr("device_is", detail or "?", L().condition[cond]) end
    end
    if detail then s = s .. " (" .. detail .. ")" end
  end
  if rack_name then s = rack_name .. ": " .. s end
  return s
end

-- Tick: book downtime per contract and cause ----------------------------------

local function contract_title(off)
  local id = num(get(off, "ID"))
  local kind = num(get(off, "Kind"))
  return string.format("%s #%s (%s)", customer_name(num(get(off, "Customer"))), tostring(id), L().kind[kind] or "?")
end

local function book(rec, cause, rack_name, seconds, alerts_by)
  local key = cause.key .. "|" .. (rack_name or "-") .. "|" .. (obj_name(cause.device) or "-")
  local b = rec.down[key]
  if not b then
    b = { seconds = 0, group = cause.group }
    rec.down[key] = b
  end
  b.seconds = b.seconds + seconds
  b.text = describe(cause, rack_name, alerts_by) -- latest wording
end

local function reset_state(why)
  STATE.contracts = {}
  STATE.ended = {}
  STATE.last_event_id = nil
  STATE.toast_at = {}
  STATE.world = nil
  STATE.events_wait = nil
  DCT.log("state reset (%s)", tostring(why))
end

local function top_causes(rec, n)
  local arr = {}
  for _, b in pairs(rec.down or {}) do arr[#arr + 1] = b end
  table.sort(arr, function(a, b) return a.seconds > b.seconds end)
  local out = {}
  for i = 1, math.min(n or #arr, #arr) do out[i] = arr[i] end
  return out
end

local function update_contract(c, now_clock, alerts_ctx)
  local off = get(c, "Offer")
  local id = num(get(off, "ID"))
  if not id then return nil end
  local rec = STATE.contracts[id]
  if not rec then
    rec = { id = id, down = {}, slots = {}, first_seen = now_clock }
    STATE.contracts[id] = rec
  end
  rec.seen = true
  rec.title = contract_title(off)
  rec.sla = num(get(off, "Sla"))
  rec.duration = num(get(off, "DurationSeconds"))
  rec.demand = num(get(off, "Demand"))
  rec.need_tps = num(get(off, "TokensPerSecond"))
  rec.min_tps = num(get(off, "MinTokensPerSecond"))
  rec.progress = num(get(c, "Progress"))
  rec.live = num(get(c, "LiveAvailability"))
  rec.checkpoint_losses = num(get(c, "CheckpointLosses"))
  local measured = num(get(c, "MeasuredSeconds")) or 0
  local up = num(get(c, "UpSeconds")) or 0
  rec.measured, rec.up = measured, up

  -- Slots. Measured 12.12.2026: slot.Delivered is the rack's delivered share
  -- (1 = full, 0 = down, 0.32 = throttled) and LiveAvailability is the mean of
  -- it. A throttled rack keeps bUp = true but still costs availability, so a
  -- rack counts as impaired whenever it delivers less than full output.
  local down_now, total, tps_up = {}, 0, 0
  local slot_info = {}
  each(get(c, "Racks"), function(i, s)
    total = total + 1
    local r = get(s, "Rack")
    local known = valid(r) or DCT.has_authority()   -- guest: racks arrive one after the other, all "?" until then
    local name = rack_label(r)
    local is_up = plain(get(s, "bUp")) == true
    local delivered = num(get(s, "Delivered"))
    if delivered == nil then delivered = is_up and 1 or 0 end
    if not is_up then delivered = 0 end
    local ok_full = delivered >= FULL
    local okp, tps = call_method(r, "GetTokensPerSecond")
    tps = okp and num(tps) or 0
    local info = { name = name, up = is_up, ok = ok_full, delivered = delivered, tps = tps,
      down_seconds = num(get(s, "DownSeconds")) }
    if is_up then tps_up = tps_up + tps end
    if not ok_full then
      if not alerts_ctx.by then
        local gs = DCT.game_state()
        alerts_ctx.list, alerts_ctx.by = device_alerts(gs)
      end
      info.cause = diagnose_rack(r, off)
      info.text = describe(info.cause, name, alerts_ctx.by)
      info.weight = 1 - delivered
      down_now[#down_now + 1] = info
    end
    slot_info[#slot_info + 1] = info
    -- Transitions -> toasts (state: full output or not)
    local prev = rec.slots[name]
    if not known then -- no rack to compare with: no toast
    elseif prev == nil or prev.ok == nil then -- first sight (or state from an older version): no toast
      rec.slots[name] = { ok = ok_full, since = now_clock }
    elseif prev.ok ~= ok_full then
      local was_for = now_clock - (prev.since or now_clock)
      rec.slots[name] = { ok = ok_full, since = now_clock }
      if ok_full then
        DCT.log("%s: %s", tr("t_up"), tr("back_up_after", name, fmt_dur(was_for)))
        if C.toast_rack_up then
          toast_limited("up|" .. name, tr("t_up") .. " – " .. tr("back_up_after", name, fmt_dur(was_for)), TOAST.SUCCESS)
        end
      else
        local head = is_up and tr("t_throttled") or tr("t_down")
        local msg = head .. " – " .. rec.title .. ": " .. info.text ..
          (is_up and (" – " .. tr("delivers", fmt_pct(delivered))) or "")
        DCT.log("%s", msg)
        if C.toast_rack_down then
          toast_limited("down|" .. name .. "|" .. info.cause.key, msg, TOAST.WARNING)
        end
      end
    end
  end)
  rec.total, rec.slot_info, rec.down_now = total, slot_info, down_now
  rec.tps_up = tps_up

  -- Lost contract seconds since the last tick, booked to the causes seen now,
  -- weighted by how much output each impaired rack is missing.
  if rec.last_measured then
    local dm = measured - rec.last_measured
    local du = up - rec.last_up
    local lost = dm - du
    if dm >= 0 and lost > 0.001 then
      -- The game books in 0.5 s steps, so a rest of the loss can show up in the
      -- tick after a rack recovered: then the causes of the previous tick apply.
      local src = down_now
      if #src == 0 and rec.prev_down and #rec.prev_down > 0 then src = rec.prev_down end
      local wsum = 0
      for _, d in ipairs(src) do wsum = wsum + d.weight end
      if wsum > 0 then
        for _, d in ipairs(src) do book(rec, d.cause, d.name, lost * d.weight / wsum, alerts_ctx.by) end
      elseif rec.demand == DEMAND_TPS and rec.need_tps and tps_up < rec.need_tps then
        book(rec, mk("compute", "low_tps", tr("low_tps", fmt_num(tps_up), fmt_num(rec.need_tps))), nil, lost)
      else
        book(rec, mk("unknown", "unknown", tr("unknown_cause")), nil, lost)
      end
    end
  end
  rec.last_measured, rec.last_up = measured, up
  rec.prev_down = down_now
  return rec
end

local function short_reason(rec)
  if rec.down_now and #rec.down_now > 0 then
    local worst = rec.down_now[1]
    for _, d in ipairs(rec.down_now) do if (d.weight or 0) > (worst.weight or 0) then worst = d end end
    return worst.text .. (worst.up and (" – " .. tr("delivers", fmt_pct(worst.delivered))) or "")
  end
  local t = top_causes(rec, 1)[1]
  if t then return t.text .. " – " .. fmt_dur(t.seconds) end
  return tr("no_downtime")
end

local function handle_event(e)
  local kind = num(get(e, "Kind"))
  local offer_id = num(get(e, "OfferId"))
  local rec = STATE.contracts[offer_id] or STATE.ended[offer_id]
  local title = rec and rec.title or ("#" .. tostring(offer_id))
  if kind == EV.RISK or kind == EV.BREACHED or kind == EV.TERMINATED then
    local head = kind == EV.RISK and tr("t_risk") or kind == EV.BREACHED and tr("t_breach") or tr("t_terminated")
    local avail = ""
    if rec and rec.measured and rec.measured > 0 then
      avail = " " .. fmt_pct(rec.up / rec.measured) .. " / " .. fmt_pct(rec.sla)
    end
    local reason = rec and short_reason(rec) or tr("unknown_cause")
    M.toast(head .. " – " .. title .. avail .. " – " .. reason, kind == EV.RISK and TOAST.WARNING or TOAST.ERROR)
    DCT.log("%s: %s%s - %s", head, title, avail, reason)
  elseif kind == EV.CHECKPOINT then
    -- Value = seconds of training progress that must be redone (measured 12.12.2026).
    local lost = num(get(e, "Value")) or 0
    local rack = get(e, "Rack")
    local rack_name = valid(rack) and rack_label(rack) or "?"
    local msg = tr("checkpoint_msg", fmt_dur(lost), rack_name)
    toast_limited("checkpoint|" .. tostring(offer_id) .. "|" .. tostring(num(get(e, "ID"))),
      tr("t_checkpoint") .. " – " .. title .. ": " .. msg, TOAST.WARNING)
    DCT.log("%s: %s: %s", tr("t_checkpoint"), title, msg)
  end
  if rec and (kind == EV.FULFILLED or kind == EV.BREACHED or kind == EV.TERMINATED or kind == EV.CANCELLED) then
    rec.result = kind
  end
end

function M.tick()
  if (STATE.sample_left or 0) > 0 and M.record_sample then
    STATE.sample_left = STATE.sample_left - 1
    pcall(M.record_sample)
  end
  local gs = DCT.game_state()
  if not gs then return end
  local world = obj_name(gs)
  if STATE.world ~= world then reset_state("new game state " .. tostring(world)); STATE.world = world end
  local cloud = get(gs, "Cloud")
  if not valid(cloud) then return end
  local now_clock = num(get(cloud, "Clock")) or 0
  local alerts_ctx = {}

  for _, rec in pairs(STATE.contracts) do rec.seen = false end
  each(get(cloud, "Contracts"), function(i, c) update_contract(c, now_clock, alerts_ctx) end)

  -- Events: only new ones (higher ID). The first tick only remembers the newest.
  local max_id = STATE.last_event_id or -1
  local fresh = {}
  local cp = {}
  each(get(cloud, "Events"), function(i, e)
    local eid = num(get(e, "ID")) or -1
    if num(get(e, "Kind")) == EV.CHECKPOINT then
      local oid = num(get(e, "OfferId"))
      if oid then cp[oid] = (cp[oid] or 0) + (num(get(e, "Value")) or 0) end
    end
    if eid > max_id then max_id = eid end
    if STATE.last_event_id ~= nil and eid > STATE.last_event_id then fresh[#fresh + 1] = e end
  end)
  -- Co-op guest: the cloud data can arrive after the game state. An empty list right after joining is no start value yet,
  -- or all old events of the save would come as new toasts. After 15 s without events it counts as empty.
  if STATE.last_event_id == nil and max_id < 0 and not DCT.has_authority() then
    STATE.events_wait = STATE.events_wait or os.time()
    if os.time() - STATE.events_wait < 15 then max_id = nil end
  end
  STATE.last_event_id = max_id
  -- The game's event list is capped, so keep the largest sum seen per contract.
  STATE.checkpoint_s = STATE.checkpoint_s or {}
  for oid, v in pairs(cp) do
    if v > (STATE.checkpoint_s[oid] or 0) then STATE.checkpoint_s[oid] = v end
  end
  for _, e in ipairs(fresh) do handle_event(e) end

  -- Contracts that are gone: keep a summary for the report.
  for id, rec in pairs(STATE.contracts) do
    if not rec.seen then
      STATE.contracts[id] = nil
      rec.ended_at = now_clock
      STATE.ended[id] = rec
    end
  end
end

-- Report --------------------------------------------------------------------

local function contract_lines(rec, ended)
  local lines = {}
  local avail = (rec.measured and rec.measured > 0) and (rec.up / rec.measured) or nil
  local demand = rec.demand == DEMAND_TPS and tr("demand_tps", fmt_num(rec.need_tps)) or tr("demand_racks", tostring(rec.total or "?"))
  local head = string.format("%s %s – %s", tr("contract"), rec.title, demand)
  if ended then head = head .. " – " .. (L().result[rec.result] or "?") end
  lines[#lines + 1] = head
  local allowed = rec.sla and rec.duration and (1 - rec.sla) * rec.duration or nil
  lines[#lines + 1] = "  " .. tr("avail", fmt_pct(avail), fmt_pct(rec.sla)) .. "; " ..
    tr("budget", fmt_dur((rec.measured or 0) - (rec.up or 0)), fmt_dur(allowed), fmt_dur(rec.duration)) ..
    (not ended and rec.duration and rec.progress and ("; " .. tr("time_left", fmt_dur(rec.duration - rec.progress))) or "")
  if (rec.checkpoint_losses or 0) > 0 then
    local secs = STATE.checkpoint_s and STATE.checkpoint_s[rec.id]
    lines[#lines + 1] = "  " .. tr("checkpoints_line", tostring(rec.checkpoint_losses), secs and fmt_dur(secs) or "?")
  end
  if not ended then
    local full = 0
    for _, s in ipairs(rec.slot_info or {}) do if s.ok then full = full + 1 end end
    lines[#lines + 1] = "  " .. tr("racks_up", tostring(full), tostring(rec.total or 0))
    for _, s in ipairs(rec.slot_info or {}) do
      if s.ok then
        lines[#lines + 1] = string.format("   - %s: %s, %s", s.name, tr("up"), tr("demand_tps", fmt_num(s.tps)))
      elseif s.up then
        lines[#lines + 1] = string.format("   - %s %s: %s, %s", tr("throttled_lbl"), fmt_pct(s.delivered),
          s.text or s.name, tr("demand_tps", fmt_num(s.tps)))
      else
        lines[#lines + 1] = string.format("   - %s: %s", tr("down"), s.text or s.name)
      end
    end
  end
  local tops = top_causes(rec)
  lines[#lines + 1] = "  " .. tr("causes_title") .. (#tops == 0 and (" " .. tr("no_downtime")) or "")
  for _, b in ipairs(tops) do
    lines[#lines + 1] = string.format("   - %s  [%s] %s", fmt_dur(b.seconds), L().group[b.group] or b.group, b.text)
  end
  return lines
end

function M.report(src)
  local gs = DCT.game_state()
  local cloud = gs and get(gs, "Cloud")
  local lines = {}
  local clock = valid(cloud) and num(get(cloud, "Clock")) or nil
  lines[#lines + 1] = string.format("%s %s – %s (%s %s)", tr("report_title"), M.VERSION, os.date("%Y-%m-%d %H:%M:%S"),
    tr("game_clock"), fmt_num(clock or 0))
  if not DCT.has_authority() then lines[#lines + 1] = tr("guest_note") end
  if not valid(cloud) then
    M.toast(tr("t_none"), TOAST.INFO)
    return "no game loaded"
  end
  local st = get(cloud, "Stats")
  lines[#lines + 1] = tr("stats_line", fmt_num(num(get(st, "Fulfilled"))), fmt_num(num(get(st, "Breached"))),
    fmt_num(num(get(st, "Reputation")), 2))
  lines[#lines + 1] = ""

  -- Fresh state for every running contract.
  M.tick()
  local ids = {}
  for id in pairs(STATE.contracts) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    for _, l in ipairs(contract_lines(STATE.contracts[id], false)) do lines[#lines + 1] = l end
    lines[#lines + 1] = ""
  end
  if #ids == 0 then lines[#lines + 1] = tr("t_none"); lines[#lines + 1] = "" end

  local ended = {}
  for id in pairs(STATE.ended) do ended[#ended + 1] = id end
  table.sort(ended)
  if #ended > 0 then
    lines[#lines + 1] = tr("ended_title")
    for _, id in ipairs(ended) do
      for _, l in ipairs(contract_lines(STATE.ended[id], true)) do lines[#lines + 1] = l end
    end
    lines[#lines + 1] = ""
  end

  -- The game's own infrastructure warnings; mark those feeding cloud racks.
  local alerts = device_alerts(gs)
  local cloud_devices = {}
  for _, r in ipairs(DCT.find_all("DCTServerRack")) do
    if num(get(r, "RackMode")) == MODE_CLOUD then
      cloud_devices[obj_name(r) or "?"] = true
      local rt = get(r, "Runtime")
      for _, k in ipairs({ "PowerRoot", "CoolingRoot", "PowerLimiter", "CoolingLimiter", "PowerLink", "CoolingLink", "DataLink" }) do
        local d = obj_name(get(rt, k))
        if d then cloud_devices[d] = true end
      end
      local okt, ti = call_method(r, "GetThrottleInfo")
      local td = okt and obj_name(get(ti, "Device")) or nil
      if td then cloud_devices[td] = true end
    end
  end
  lines[#lines + 1] = tr("alerts_title") .. (#alerts == 0 and (" " .. tr("alerts_none")) or "")
  for _, a in ipairs(alerts) do
    local mark = (cloud_devices[a.device_name or ""] or cloud_devices[a.actor_name or ""]) and (" [" .. tr("cloud_mark") .. "]") or ""
    lines[#lines + 1] = string.format(" - %s%s%s", a.message or "?", mark, (a.hint and a.hint ~= "") and (" → " .. a.hint) or "")
  end

  local report = table.concat(lines, "\n")
  DCT.log("\n%s", report)
  local saved = nil
  if C.report_file then
    local name = "sla_report_" .. os.date("%Y-%m-%d_%H-%M-%S") .. ".txt"
    local path = MOD_DIR .. "/reports/" .. name
    local ok = write(path, report .. "\n")
    if not ok then
      -- reports/ can be missing (a ZIP packed without empty folders): create it once, try again.
      pcall(function() require("dctmk.util").mkdir(MOD_DIR .. "/reports") end)
      ok = write(path, report .. "\n")
    end
    if ok then saved = name end
  end

  -- Toasts: one per running contract (worst first), then a pointer to the report.
  table.sort(ids, function(a, b)
    local ra, rb = STATE.contracts[a], STATE.contracts[b]
    local va = (ra.measured or 0) > 0 and ra.up / ra.measured or 1
    local vb = (rb.measured or 0) > 0 and rb.up / rb.measured or 1
    return va < vb
  end)
  if #ids == 0 then
    M.toast(tr("t_none"), TOAST.INFO)
  else
    for i = 1, math.min(#ids, C.report_toasts or 4) do
      local rec = STATE.contracts[ids[i]]
      local avail = (rec.measured or 0) > 0 and rec.up / rec.measured or 1
      local ok_now = #(rec.down_now or {}) == 0
      local kind = (rec.sla and avail < rec.sla) and TOAST.ERROR or (ok_now and TOAST.SUCCESS or TOAST.WARNING)
      local up_count = 0
      for _, s in ipairs(rec.slot_info or {}) do if s.ok then up_count = up_count + 1 end end
      M.toast(string.format("%s – %s %s / %s – %s – %s", tr("t_report"), rec.title, fmt_pct(avail), fmt_pct(rec.sla),
        tr("racks_up", tostring(up_count), tostring(rec.total or 0)), short_reason(rec)), kind)
    end
  end
  M.toast(tr("toast_more"), TOAST.INFO)
  return string.format("report: %d running, %d ended, %d alerts%s", #ids, #ended, #alerts,
    saved and (", " .. tr("report_saved", saved)) or "")
end

function M.on_game_ready(gs)
  reset_state("game ready")
  -- Remember this game state, or the next tick takes it for a new one and resets a second time
  -- (seen in UE4SS.log on 16 Dec 2026: "state reset (game ready)", one second later "new game state").
  STATE.world = obj_name(gs or DCT.game_state())
  DCT.log("game ready, authority=%s, lang=%s", tostring(DCT.has_authority()), tostring((L() and M.lang) or "?"))
end

-- Developer tools (reachable only through the dev channel) --------------------

function M.sample(arg)
  local n = tonumber(arg) or 60
  STATE.sample_left = n
  return "sampling " .. n .. " s"
end

function M.record_sample()
  local gs = DCT.game_state()
  local cloud = gs and get(gs, "Cloud")
  if not valid(cloud) then return end
  local line = { t = os.time(), clock = num(get(cloud, "Clock")), contracts = {} }
  each(get(cloud, "Contracts"), function(i, c)
    local off = get(c, "Offer")
    local e = { id = num(get(off, "ID")), sla = num(get(off, "Sla")), demand = num(get(off, "Demand")),
      measured = num(get(c, "MeasuredSeconds")), up = num(get(c, "UpSeconds")), live = num(get(c, "LiveAvailability")),
      slots = {} }
    each(get(c, "Racks"), function(j, s)
      local r = get(s, "Rack")
      local rt = get(r, "Runtime")
      local okt, ti = call_method(r, "GetThrottleInfo")
      local okp, tps = call_method(r, "GetTokensPerSecond")
      e.slots[#e.slots + 1] = { rack = obj_name(r), up = plain(get(s, "bUp")), down = num(get(s, "DownSeconds")),
        delivered = num(get(s, "Delivered")), status = num(get(rt, "Status")), net = num(get(r, "NetworkState")),
        mode = num(get(r, "RackMode")), tps = okp and num(tps) or nil, cause = okt and num(get(ti, "Cause")) or nil }
    end)
    line.contracts[#line.contracts + 1] = e
  end)
  local f = io.open(MOD_DIR .. "/_dev/samples.jsonl", "ab")
  if f then f:write(json.encode(line), "\n"); f:close() end
end

-- Snapshot of the module's own view (what the report is built from).
function M.probe()
  M.tick()
  local out = { time = os.date("%Y-%m-%d %H:%M:%S"), version = M.VERSION, lang = M.lang, authority = DCT.has_authority(),
    contracts = {}, ended = {} }
  local function strip(rec)
    local r = {}
    for k, v in pairs(rec) do if k ~= "slots" then r[k] = v end end
    if r.down_now then
      local d = {}
      for _, x in ipairs(r.down_now) do d[#d + 1] = { name = x.name, text = x.text, key = x.cause and x.cause.key } end
      r.down_now = d
    end
    if r.slot_info then
      local d = {}
      for _, x in ipairs(r.slot_info) do d[#d + 1] = { name = x.name, up = x.up, ok = x.ok, delivered = x.delivered, tps = x.tps, text = x.text } end
      r.slot_info = d
    end
    return r
  end
  for id, rec in pairs(STATE.contracts) do out.contracts[tostring(id)] = strip(rec) end
  for id, rec in pairs(STATE.ended) do out.ended[tostring(id)] = strip(rec) end
  local gs = DCT.game_state()
  local cloud = gs and get(gs, "Cloud")
  if valid(cloud) then
    out.events = {}
    each(get(cloud, "Events"), function(i, e)
      out.events[#out.events + 1] = pick(e, { "ID", "Kind", "OfferId", "Customer", "OfferKind", "Value", "Value2", "Money", "Money2", "Rack", "OtherRack" })
    end)
    out.contract_raw = {}
    each(get(cloud, "Contracts"), function(i, c)
      out.contract_raw[#out.contract_raw + 1] = pick(c, { "StartedAt", "Progress", "PaidProgress", "MeasuredSeconds", "UpSeconds",
        "LiveAvailability", "Earned", "CheckpointLosses", "SpareSwaps" })
    end)
  end
  if gs then
    local list = device_alerts(gs)
    out.alerts = {}
    for _, a in ipairs(list) do out.alerts[#out.alerts + 1] = { message = a.message, hint = a.hint, device = a.device_name, actor = a.actor_name, cause = a.cause } end
  end
  local cs = DCT.settings("DCTCableSettings")
  if cs then
    out.cable_settings = pick(cs, { "TrayCapacity", "HoseUnits", "ShelfLaneWidth", "ShelfMaxRows", "ShelfLevelClearance",
      "ShelfFaceGap", "MaxPoints", "PointReach", "ShelfTakeUpCells", "ShelfTakeUpMinCells", "bCableMessRules" })
    local lv = {}
    each(get(cs, "ShelfLevelHeights"), function(i, v) lv[#lv + 1] = plain(v) end)
    out.cable_settings.ShelfLevelHeights = lv
    local tl = {}
    each(get(cs, "TrayLevelHeights"), function(i, v) tl[#tl + 1] = plain(v) end)
    out.cable_settings.TrayLevelHeights = tl
  end
  local hud = FindFirstOf("DCTHUD")
  local nw = hud and get(hud, "NotificationWidget")
  out.toast_widget = { name = obj_name(nw), max_visible = num(get(nw, "MaxVisibleToasts")), lifetime = num(get(nw, "ToastLifetime")) }
  local ok, e = write(MOD_DIR .. "/_dev/probe.json", json.encode(out, true))
  local n = 0
  for _ in pairs(STATE.contracts) do n = n + 1 end
  return string.format("contracts=%d alerts=%d lang=%s written=%s %s", n, out.alerts and #out.alerts or -1,
    tostring(M.lang), tostring(ok), tostring(e or ""))
end

return M
