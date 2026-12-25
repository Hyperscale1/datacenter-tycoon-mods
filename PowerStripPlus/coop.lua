-- Co-op helper: which side this PC is on, and the host's settings for the guests' copies of the mod.
-- The same file is in every mod folder that uses it (each mod is installed on its own): keep the copies identical.
--
-- Mods share nothing between PCs by themselves (docs/coop.md of the DCT ModKit). What the game itself sends to every
-- player is the list of XP marks (DCTProgressionComponent.XPMarks), and names it does not know stay in it. So the host
-- keeps ONE entry per mod there, with the settings a guest needs: "Mod_<mod id>_Coop1_<values>_End". A guest only reads.
--   * The entry is first written when another player is in the game; a save that never sees co-op stays without it.
--   * When a setting changes, the same entry is overwritten. The list never grows by more than one entry per mod.
--   * No entry (host without the mod, or with an older version): the guest's mod changes nothing.
--   * The number after "Coop" is the format. Another number means another version of the mod: treated as no entry.
-- Only plain values are kept here, never engine objects.

local M = { FORMAT = 1 }
local ID = DCT.mod.id
local PREFIX = ("Mod_" .. ID .. "_Coop"):lower()

-- "host" (also single player), "guest", or nil while no game is loaded. The game state comes from the host, so it
-- knows better than DCT.has_authority(), which can still say yes while a guest joins (ModKit before 0.8.6).
function M.role()
  local gs = DCT.game_state()
  if not gs then return nil end
  local ok, own = pcall(function() return gs:HasAuthority() end)
  if ok and own == false then return "guest" end
  return DCT.has_authority() and "host" or "guest"
end

-- Host only: is another player in this game? The host has a DCTPlayerController for every player.
function M.others_present()
  for _, pc in ipairs(DCT.find_all("DCTPlayerController") or {}) do
    local ok, is_local = pcall(function() return pc:IsLocalPlayerController() end)
    if ok and is_local == false then return true end
  end
  return false
end

-- FNames: letters, digits and _ only. 0.4 -> "0p4". "_End" keeps the last number from becoming the name's own number.
local function encode(values)
  local out = {}
  for i, v in ipairs(values) do
    if type(v) == "boolean" then v = v and 1 or 0 end
    out[i] = (string.format("%.6g", v):gsub("%.", "p"))
  end
  return table.concat(out, "_")
end

local function decode(text, count)
  local out = {}
  for part in text:gmatch("[^_]+") do
    local v = part:match("^%d+p?%d*$") and tonumber((part:gsub("p", ".")))
    if not v then return nil end
    out[#out + 1] = v
  end
  return #out == count and out or nil
end

local function marks()
  local ok, list = pcall(function() return DCT.game_state():GetProgression().XPMarks end)
  return ok and list or nil
end

-- This mod's entry: its place in the list (1-based), format and values as text; nil without one.
local function find_entry(list)
  local n, at, format, text = 0, nil, nil, nil
  pcall(function()
    list:ForEach(function(_, e)
      n = n + 1
      if at then return end
      local name = e:get():ToString():lower()   -- FNames ignore upper and lower case
      if name:sub(1, #PREFIX) ~= PREFIX then return end
      local f, t = name:sub(#PREFIX + 1):match("^(%d+)_(.*)_end$")
      if f then at, format, text = n, tonumber(f), t end
    end)
  end)
  return at, format, text
end

local said = nil
local function say(key, fmt, ...)
  if said == key then return end
  said = key
  DCT.log("co-op: " .. fmt, ...)
end

-- Host: puts the settings (a list of numbers >= 0 and booleans) where guests can read them. Cheap when nothing changed.
-- only_update: never make a new entry, only bring an existing one up to date. Returns true when the entry is there and
-- up to date.
function M.share(values, only_update)
  if M.role() ~= "host" then return false end
  local list = marks()
  if not list then return false end
  local want = encode(values)
  local at, format, text = find_entry(list)
  if at and format == M.FORMAT and text == want then return true end
  if not at and (only_update or not M.others_present()) then return false end
  local ok, err = pcall(function()
    list[at or (list:GetArrayNum() + 1)] = FName(string.format("Mod_%s_Coop%d_%s_End", ID, M.FORMAT, want))
  end)
  local _, now_format, now = find_entry(list)
  if ok and now_format == M.FORMAT and now == want then
    say("shared" .. want, "settings for guests with this mod: %s", want)
    return true
  end
  say("failed", "the settings could not be shared (%s), guests keep the game's values", tostring(err))
  return false
end

-- Guest: the host's settings (a list of `count` numbers, booleans as 1 / 0), or nil when there are none.
-- The caller checks the numbers against its own limits.
function M.host_values(count)
  if M.role() ~= "guest" then return nil end
  local list = marks()
  local at, format, text = nil, nil, nil
  if list then at, format, text = find_entry(list) end
  local values = at and format == M.FORMAT and decode(text, count) or nil
  if values then
    say("got" .. text, "using the host's settings: %s", text)
  elseif at then
    say("version", "the host has another version of this mod: nothing is changed here. Use the same version.")
  else
    say("none", "no settings from the host (yet): nothing is changed here. The host needs the same version of this mod.")
  end
  return values
end

-- A new world begins.
function M.reset() said = nil end

return M
