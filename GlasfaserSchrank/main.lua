-- Fiber Cabinet (GlasfaserSchrank) 2.1.0: a network cabinet that is a real game rack. Single player and co-op host;
-- co-op guests need the mod too.
--
-- How it works:
-- 1. The cabinet is a copy of the storage array (buildables/fiber_cabinet.json). So it is a real rack of the game:
--    the game's rack menu (E), power supply, power cable, status, rename and power button. It is built empty.
-- 2. Its modules are real hardware parts (parts/fiber_modules.json): the uplink module sits in the controller place,
--    port modules in the drive bays. They are bought and installed in the game's rack menu like drives.
-- 3. Network: a rack has no outputs, so every cabinet holds an invisible Network Switch 12, the "core". It is
--    spawned at the cabinet's place, hidden before its first frame and registered with the build manager
--    (RegisterExistingActor, paid 0) with its own definition: a copy of the Switch 12's that is never in the build
--    catalog (no build card), can be neither removed nor moved nor placed (the game's G, X and copy on the hidden core
--    do nothing) and is not upgradable with U (hook). Without the mod the core is gone with the cabinet. No collision,
--    except that its shown sockets catch the game's interaction trace, so E on a socket reaches the core, not the
--    cabinet in front of which they sit (measured 16.12.2026: E there opened the rack menu).
--    97 outputs: 16 reserved per bay (bay k = outputs (k-1)*16+1 ...), output 97 feeds the cabinet itself (hidden).
--    The uplink socket is the cabinet's own network socket at the back (the rack's, so it behaves 1:1 like at any rack):
--    the player plugs the uplink into the cabinet, and while the cabinet runs the mod moves it into the core (same
--    outlet, same cable path; the core's input sits hidden in that socket, the cabinet then gets its own network from
--    the core's hidden output 97). When the player takes the cable at that socket, the game hands over the internal
--    cable; the mod swaps it at once for the real uplink, so the player holds the uplink as at any rack. A port module shows its outputs as the game's own socket model, 4 per
--    row, 9 cm in front of the cabinet; a bay without a port module has none.
-- 4. Power rule: while the cabinet does not run (switched off, no power, power supply overloaded, a part missing,
--    no uplink module) the uplink stays in (or goes back to) the cabinet's own socket. Everything behind the core then
--    shows "No Network", and the cabinet's menu shows the game's own reason. When the cabinet runs, the uplink goes
--    into the core. The cable stays where it is and a save keeps it in either state.
-- 5. Loading: outputs above the Switch 12's own 13 must exist right after the core's BeginPlay, or the game moves
--    their cables down. The core is recognised at its BeginPlay by the cabinet at the same place (the cabinet is
--    built before its core, so it loads first) and gets its outputs, places and hiding there.
-- 6. Modules (phase 2): port modules with 8, 12 or 16 sockets (2 rows; 12 and 16 at a smaller size so they fit the
--    sled), uplink modules 1G and 10G that set the core's capacity class (2 and 3 of the game's table). Unlock levels of
--    the modules are rows of the game's progression. Swapping in the rack menu is the game's own (money back, price
--    difference); a cable stays on a socket as long as that socket exists, cables on sockets that are gone are unplugged.
-- 7. Moving (G) and selling (X, "sell rack with contents") are the game's own; the core follows a move and is removed at
--    once after a sale (cables there unplugged). Faults: storage arrays get none in the game; should a network failure be
--    reported anyway, everything behind the cabinet is offline until it is over.
-- 8. Removal switch (remove_all in config.json / the launcher's settings): sells every cabinet with its contents for the
--    full price, so a save can be kept after removing the mod (without the mod cabinets vanish without money back).
--    A self-check writes the state of definitions, parts and every cabinet to the log once per loaded world.
-- 9. Co-op: only the host makes, links, moves and removes cores and changes cables, names and capacity classes. The game
--    sends the cabinet, the core and their cables to guests, but not what the mod does to the core's components (97
--    outputs, their places, the hidden body, the boxes). So a guest's mod does that again on its own PC (guest_tick):
--    looks and aim only, never a value of the game. Every player needs the same version of the mod, because the
--    cabinet and its modules exist only where the mod is loaded.
--
-- Rules learned the hard way (12.-16.12.2026): never keep UObjects across a wait or a world change (only plain
-- values; objects are looked up again in every call); never read a game array past its end; never call GetFName()
-- on an empty object reference (check valid() first: pcall does not catch that native crash).

local VERSION = "2.1.0"
local CAB_ID = "FiberCabinet"

local PATH = {
  sw12_def = "/Game/DCT/Data/DA_Build_NetworkSwitch12.DA_Build_NetworkSwitch12",
  rack_def = "/Game/DCT/Data/DA_Build_StorageRackS1.DA_Build_StorageRackS1",
  sw12_class = "/Script/AITycoon.DCTNetworkSwitch12",
  hw = "/Game/DCT/Data/DA_DCT_HardwareCatalog.DA_DCT_HardwareCatalog",
  ksl = "/Script/Engine.Default__KismetSystemLibrary",
  gs = "/Script/Engine.Default__GameplayStatics",
  kil = "/Script/Engine.Default__KismetInternationalizationLibrary",
  niagara = "/Script/Niagara.NiagaraComponent",
}

local BAYS = 6
local BAY_STRIDE = 16                    -- outputs reserved per bay (the 16-port module fills them)
local INTERNAL = BAYS * BAY_STRIDE + 1   -- 97: hidden output that gives the cabinet itself its network
local OUTPUTS = INTERNAL
local PORT_MODULES = { drive_netport8 = 8, drive_netport12 = 12, drive_netport16 = 16 }   -- part id -> sockets
local UPLINK_PREFIX = "ctrl_net"              -- uplink modules (controller place)
-- Capacity class of the core per uplink module: the index into the game's table DCTCableSettings.SplitterSizes (the
-- same classes a switch reaches with U: 20 / 50 / 200 / 400 racks in the game; PowerStripPlus changes that table for every
-- distributor, this mod only chooses the class).
local UPLINK_CLASS = { ctrl_netuplink1 = 2, ctrl_netuplink10 = 3 }
-- Sockets per port module: the sled front is 48 x 20 cm, so only 2 rows of 4 game sockets at full size (10 x 8 cm) fit.
-- 12 and 16 sockets stand in 2 rows of 6 / 8 at 2/3 and 1/2 size (same model, scaled), so they stay on the sled.
local LAYOUT = {
  [8] = { cols = 4, scale = 1, gap = 1 },
  [12] = { cols = 6, scale = 0.66, gap = 1 },
  [16] = { cols = 8, scale = 0.5, gap = 0.75 },
}
-- Slots of the storage array (measured 16.12.2026): [1] controller, [2] power supply, [3..8] bays 1-6.
local SLOT_CTRL, SLOT_BAY1, SLOT_COUNT = 1, 3, 8
-- Sockets in front of a port module: the game's own socket model at full size, GRID_COLS per row, side by side without
-- overlapping (at 5 cm apart they merged into one plate with a hole only at each end: Marvin's test 16.12.2026), two
-- rows of 4 over the sled's middle (10 cm up; the sled is 20 cm high, bays are 22 cm apart). The game gives a socket of
-- the hidden core the interaction focus (E takes a cable) only when it sits about 7 cm outside the cabinet's body: the
-- front is 51 cm in front of the bay's snap point, a socket at 55 cm got no focus, at 58 cm it did (measured with the
-- real E key, 16.12.2026). So the grid sat 60 cm in front at first (see below for 50 cm). 12 and 16 sockets: LAYOUT.
-- Socket distance (Marvin 16.12.2026: "too far out of the cabinet"). Measured 16.12.2026 evening: in front of a bay
-- with a sled, the game's service aim (the bay's DrvBay service part) claims the player's view up to ~55 cm, and the
-- focus stays empty; with that service part switched off for port module bays (they never fail), the upper socket row
-- got the focus from 48 cm. 47 cm (just in front of the sled, 44.6 cm) never worked. So the sockets sit at 50 cm,
-- flush with the cabinet's front (51 cm). Near a bay's bottom edge another aim zone of the game kept the lowest row of
-- bay 1 from the focus up to 56 cm (measured 16.12.2026 19:50); with the grid 2 cm higher (centre 12 cm above the
-- bay's snap point instead of 10) every row got it at 50 cm (sockets 5-8, 21, 24: 2 of 2 tries each).
local GRID_FWD, GRID_Z, GRID_COLS, GRID_GAP = 50, 12, 4, 1
local SOCKET_W, SOCKET_H, SOCKET_D = 10, 9, 3   -- socket size (cm) if the mesh bounds can't be read
local INTERNAL_IN = 8                    -- cm from the network socket into the cabinet (output 97)
local AIM_NEAR = 10                      -- cm: the view passes this close to the network socket = the player aims at it
-- Rack status (EDCTRackStatus)
local ST = { [0] = "Off", "MissingParts", "PsuOverloaded", "NoPower", "Running", "Throttled", "NoNetwork", "NetworkOutage" }
local TICK_MS = 500

local DEFAULTS = { lang = "auto", remove_all = false }
local CFG = DCT.config(DEFAULTS)

local TEXT = {
  de = {
    cab_name = "Glasfaser-Schrank",
    cab_desc = "Netzwerkschrank als echtes Rack: Netzteil, Uplink-Modul und Port-Module im Rack-Menü (E) einsetzen, je Port-Modul 8, 12 oder 16 Buchsen. Ohne Strom sind die Racks dahinter offline. (Mod)",
    orphan = "Glasfaser-Schrank: Buchsen ohne Schrank entfernt (abgebauter Schrank), Kabel dort bitte neu stecken",
    core_name = "Glasfaser-Schrank",
    rack_prefix = "Glasfaser-Schrank",
    eject_cab = "%s: %s passt nicht in den Glasfaser-Schrank, wieder ausgebaut (Geld zurück)",
    eject_rack = "%s: %s gehört in einen Glasfaser-Schrank, wieder ausgebaut (Geld zurück)",
    unplugged = "%s: %d Kabel abgezogen (Port-Modul aus Schacht %s ausgebaut oder kleiner getauscht)",
    outage = "%s: Netzwerkstörung, die Racks dahinter sind offline, bis sie vorbei ist.",
    removed_all = "Glasfaser-Schrank: Abbau-Schalter an, %d Schrank/Schränke mit Inhalt verkauft (%s $ zurück). Jetzt speichern, dann die Mod entfernen.",
    remove_failed = "Glasfaser-Schrank: %s konnte nicht verkauft werden, bitte mit X verkaufen",
    ctrl_netuplink1 = { "Uplink-Modul 1G", "Uplink 1G",
      "Pflicht im Glasfaser-Schrank: verbindet ihn mit dem Netzwerk (Uplink-Kabel hinten), Kapazitätsklasse 2. In anderen Speicher-Arrays ohne Wirkung." },
    ctrl_netuplink10 = { "Uplink-Modul 10G", "Uplink 10G",
      "Uplink des Glasfaser-Schranks mit Kapazitätsklasse 3: versorgt mehr Racks als das 1G-Modul. In anderen Speicher-Arrays ohne Wirkung." },
    drive_netport8 = { "Port-Modul 8", "Port-Modul 8",
      "8 Netzwerk-Buchsen vorn am Modul, für Racks oder Switches. Nur im Glasfaser-Schrank; kein Speicher, fällt nicht aus." },
    drive_netport12 = { "Port-Modul 12", "Port-Modul 12",
      "12 Netzwerk-Buchsen vorn am Modul, für Racks oder Switches. Nur im Glasfaser-Schrank; kein Speicher, fällt nicht aus." },
    drive_netport16 = { "Port-Modul 16", "Port-Modul 16",
      "16 Netzwerk-Buchsen vorn am Modul, für Racks oder Switches. Nur im Glasfaser-Schrank; kein Speicher, fällt nicht aus." },
  },
  en = {
    cab_name = "Fiber Cabinet",
    cab_desc = "Network cabinet as a real rack: install a power supply, an uplink module and port modules in the rack menu (E), 8, 12 or 16 sockets per port module. Without power the racks behind it go offline. (Mod)",
    orphan = "Fiber Cabinet: sockets without a cabinet removed (removed cabinet), please plug those cables in again",
    core_name = "Fiber Cabinet",
    rack_prefix = "Fiber Cabinet",
    eject_cab = "%s: %s does not fit the Fiber Cabinet, taken out again (money back)",
    eject_rack = "%s: %s belongs in a Fiber Cabinet, taken out again (money back)",
    unplugged = "%s: %d cables unplugged (port module taken out of bay %s or swapped for a smaller one)",
    outage = "%s: network failure, the racks behind it are offline until it is over.",
    removed_all = "Fiber Cabinet: removal switch on, %d cabinet(s) sold with their contents (%s $ back). Save now, then remove the mod.",
    remove_failed = "Fiber Cabinet: %s could not be sold, please sell it with X",
    ctrl_netuplink1 = { "Uplink Module 1G", "Uplink 1G",
      "Needed in the Fiber Cabinet: connects it to the network (uplink cable at the back), capacity class 2. No effect in other storage arrays." },
    ctrl_netuplink10 = { "Uplink Module 10G", "Uplink 10G",
      "Uplink of the Fiber Cabinet with capacity class 3: serves more racks than the 1G module. No effect in other storage arrays." },
    drive_netport8 = { "Port Module 8", "Port Module 8",
      "8 network sockets on the front of the module, for racks or switches. Only in the Fiber Cabinet; no storage, never fails." },
    drive_netport12 = { "Port Module 12", "Port Module 12",
      "12 network sockets on the front of the module, for racks or switches. Only in the Fiber Cabinet; no storage, never fails." },
    drive_netport16 = { "Port Module 16", "Port Module 16",
      "16 network sockets on the front of the module, for racks or switches. Only in the Fiber Cabinet; no storage, never fails." },
  },
}
local PART_BASE = { ctrl_netuplink1 = "ctrl_hba", ctrl_netuplink10 = "ctrl_raid",
  drive_netport8 = "drive_hdd", drive_netport12 = "drive_hdd", drive_netport16 = "drive_hdd" }
-- Company level from which each module can be bought in the rack menu (plan, section 4). The ModKit's parts have no
-- unlock level; without a row in DA_DCT_Progression.BuildableUnlocks a part is free from level 1 (measured 13.12.2026).
local PART_UNLOCK = { ctrl_netuplink1 = 5, ctrl_netuplink10 = 7, drive_netport8 = 5, drive_netport12 = 7, drive_netport16 = 8 }
local PART_ORDER = { "ctrl_netuplink1", "ctrl_netuplink10", "drive_netport8", "drive_netport12", "drive_netport16" }

-- Helpers ---------------------------------------------------------------------------------------------------------

local function valid(o)
  if o == nil then return false end
  local ok, v = pcall(function() return o:IsValid() end)
  return ok and v == true
end

local function find(path)
  local ok, o = pcall(StaticFindObject, path)
  if ok and valid(o) then return o end
  return nil
end

local function addr(o)
  if not valid(o) then return nil end
  local ok, a = pcall(function() return o:GetAddress() end)
  return ok and a or nil
end

local function same(a, b)
  local x = addr(a)
  return x ~= nil and x == addr(b)
end

local function nm(o)
  if not valid(o) then return "-" end
  local ok, n = pcall(function() return o:GetFName():ToString() end)
  return ok and n or "?"
end

local function str(v)
  local ok, s = pcall(DCT.value, v)
  return ok and s or nil
end

local function len(arr)
  local ok, n = pcall(function() return #arr end)
  return ok and n or 0
end

-- Element i of a game array, or nil outside 1..#arr (reading past the end appends null entries: crash later).
local function at(arr, i)
  if type(i) ~= "number" or i < 1 or i ~= math.floor(i) or i > len(arr) then return nil end
  local ok, v = pcall(function() return arr[i] end)
  return ok and v or nil
end

local function loc(a)
  local ok, l = pcall(function() return a:K2_GetActorLocation() end)
  if ok and l then return { X = l.X, Y = l.Y, Z = l.Z } end
  return nil
end

local function yaw_of(a)
  local ok, r = pcall(function() return a:K2_GetActorRotation() end)
  return ok and r and r.Yaw or 0
end

local function wloc(c)
  local ok, l = pcall(function() return c:K2_GetComponentLocation() end)
  if ok and l then return { X = l.X, Y = l.Y, Z = l.Z } end
  return nil
end

local function key_of(l) return string.format("%.0f,%.0f,%.0f", l.X, l.Y, l.Z) end

local function close(a, b, tol)
  return a and b and math.abs(a.X - b.X) <= tol and math.abs(a.Y - b.Y) <= tol and math.abs(a.Z - b.Z) <= tol
end

local function transform(l, yaw)
  local h = math.rad(yaw) / 2
  return { Rotation = { X = 0, Y = 0, Z = math.sin(h), W = math.cos(h) },
    Translation = { X = l.X, Y = l.Y, Z = l.Z }, Scale3D = { X = 1, Y = 1, Z = 1 } }
end

local log_once = {}
local function once(key, fmt, ...)
  if log_once[key] then return end
  log_once[key] = true
  DCT.log(fmt, ...)
end

-- Name of a rack as the player sees it (own name, else the game's).
local function shown_name(cab)
  local cn, rn = nil, nil
  pcall(function() cn = str(cab.CustomRackName); rn = str(cab.RackName) end)
  if type(cn) == "string" and cn ~= "" then return cn end
  return rn
end

local function toast(msg)
  local sub = FindFirstOf("BaquSteamMPSubsystem")
  if valid(sub) then pcall(function() sub:PushNotification(FText(msg), 2) end) end
  DCT.log("toast: %s", msg)
end

-- Texts -----------------------------------------------------------------------------------------------------------

local lang_code = nil
local function T()
  if not lang_code then
    local want = tostring(CFG.lang or "auto"):lower()
    if TEXT[want] then
      lang_code = want
    else
      lang_code = "en"
      local lib = find(PATH.kil)
      if lib then
        local ok, s = pcall(function() return lib:GetCurrentLanguage() end)
        local c = ok and str(s) or nil
        c = type(c) == "string" and c:lower():match("^(%a%a)") or nil
        if c and TEXT[c] then lang_code = c end
      end
    end
  end
  return TEXT[lang_code]
end

-- Writes a text of a copy; the original (definition or catalog row it was copied from) must keep its own.
local function set_text(copy, original, field, value)
  local before = original and str(original[field]) or nil
  local ok, err = pcall(DCT.set, copy, field, value)
  if original and str(original[field]) ~= before then
    pcall(DCT.set, original, field, before)
    DCT.warn("%s could not be set without changing the original (left as it was)", field)
    return false
  end
  if not ok then DCT.warn("%s not set: %s", field, tostring(err)) end
  return ok
end

local function catalog_row(rows, id)
  for i = 1, len(rows) do
    local r = at(rows, i)
    if r and str(r.ID) == id then return r end
  end
  return nil
end

-- Unlock level of a part: a row in DA_DCT_Progression.BuildableUnlocks with a soft reference to the part's build
-- definition (the game has such rows for 23 of its 29 parts). Same way and same checks as the ModKit's buildables.lua
-- (set_unlock): a wrong value in a soft reference would crash the game, so it is checked before and after writing.
-- The ModKit keeps the progression asset loaded (it adds the cabinet's row the same way), so the rows stay.
local PROGRESSION = "/Game/DCT/Data/DA_DCT_Progression.DA_DCT_Progression"
local function soft_target(ksl, soft)
  local ok, o = pcall(function() return ksl:Conv_SoftObjectReferenceToObject(soft) end)
  if ok and valid(o) then return o end
  return nil
end
local function unlock_index(ksl, rows, def)
  for i = 1, len(rows) do
    local r = at(rows, i)
    local t = nil
    pcall(function() t = soft_target(ksl, r.Definition) end)
    if t and same(t, def) then return i end
  end
  return nil
end
local function set_part_unlock(def, level)
  local prog, ksl = find(PROGRESSION), find(PATH.ksl)
  if not (prog and ksl) then return false, "progression or KismetSystemLibrary not loaded" end
  local rows = prog.BuildableUnlocks
  local i = unlock_index(ksl, rows, def)
  if not i then
    local ok, soft = pcall(function() return ksl:Conv_ObjectToSoftObjectReference(def) end)
    if not ok or not same(soft_target(ksl, soft), def) then return false, "no soft reference to the part" end
    local n = len(rows)
    if n == 0 then return false, "the unlock list is empty" end
    local okT = pcall(function() local _ = rows[1].Definition end)
    if not okT then return false, "the unlock list looks different than expected" end
    pcall(function() local _ = rows[n + 1] end)            -- grows the list by one (the ModKit's way)
    if len(rows) ~= n + 1 then return false, "the unlock list did not grow" end
    pcall(function() rows[n + 1] = rows[1] end)
    pcall(function() rows[n + 1].Definition = soft end)
    i = n + 1
    local t = nil
    pcall(function() t = soft_target(ksl, rows[i].Definition) end)
    if not (t and same(t, def)) then
      pcall(function() rows[i].Level = rows[1].Level end)
      return false, "the new row does not point to the part"
    end
  end
  pcall(function() rows[i].Level = level end)
  local now = nil
  pcall(function() now = rows[i].Level end)
  return now == level, now == level and ("row " .. i) or ("level reads " .. tostring(now))
end

-- Texts in the player's language, and the build menu tab of the Network Switch 12 (cable management). Done once
-- the ModKit has made the cabinet and the parts (in the main menu, before any build menu exists).
local texts_done = false
local function apply_texts()
  local def = DCT.buildable(CAB_ID)
  local cat = find(PATH.hw)
  if not (valid(def) and cat) then return false end
  local t = T()
  local base = find(PATH.rack_def)
  set_text(def, base, "DisplayName", t.cab_name)
  set_text(def, base, "Description", t.cab_desc)
  -- Moving (G) like any rack: the game moves the cabinet, the mod moves its core after it the game's way (follow_cabinet).
  local base_mov = nil
  pcall(function() base_mov = base.bMovable end)
  if base_mov ~= nil then pcall(function() def.bMovable = base_mov end) end
  local movable = nil
  pcall(function() movable = def.bMovable end)
  DCT.log("cabinet definition: movable %s (the core follows a move)", tostring(movable))
  -- The tab: copy the Switch 12's category text (keeps the game's translation). A plain text would make a tab of
  -- its own (measured 16.12.2026: "Kabelmanagement" in an English game).
  local sw = find(PATH.sw12_def)
  if sw then
    local want = str(sw.MenuCategory)
    local before = base and str(base.MenuCategory) or nil
    pcall(function() def.MenuCategory = sw.MenuCategory end)
    if str(def.MenuCategory) ~= want then pcall(DCT.set, def, "MenuCategory", want) end
    if base and str(base.MenuCategory) ~= before then pcall(DCT.set, base, "MenuCategory", before) end
    DCT.log("build menu tab: '%s' (like the Network Switch 12)", tostring(str(def.MenuCategory)))
  else
    DCT.warn("Network Switch 12 definition not found: the cabinet stays in the storage tab")
  end
  -- The ModKit finds the build card by the name in fiber_cabinet.json to give it the storage array's picture:
  -- keep that name in step with the text shown (ModKit 0.6.0 internals, checked; without them only the picture
  -- is missing).
  local okB, bl = pcall(require, "dctmk.buildables")
  local e = okB and type(bl) == "table" and type(bl.by_id) == "table" and bl.by_id[CAB_ID:lower()] or nil
  if type(e) == "table" and type(e.name) == "string" then e.name = t.cab_name
  else DCT.warn("ModKit entry of the cabinet not found: the build card may show no picture") end
  -- Parts: catalog row (name in lists, short name in the rack menu) and their definitions.
  local rows = cat.Parts
  for _, id in ipairs(PART_ORDER) do
    local base_id = PART_BASE[id]
    local row, orow = catalog_row(rows, id), catalog_row(rows, base_id)
    local tx = t[id]
    if row and orow then
      set_text(row, orow, "DisplayName", tx[1])
      set_text(row, orow, "ShortName", tx[2])
      local pdef, odef = row.BuildDefinition, orow.BuildDefinition
      if valid(pdef) and valid(odef) and not same(pdef, odef) then
        set_text(pdef, odef, "DisplayName", tx[1])
        set_text(pdef, odef, "Description", tx[3])
        local okU, why = set_part_unlock(pdef, PART_UNLOCK[id])
        if okU then DCT.log("part %s: unlocked at level %d (%s)", id, PART_UNLOCK[id], tostring(why))
        else DCT.warn("part %s: unlock level not set (%s), it can be bought from level 1", id, tostring(why)) end
      else
        DCT.warn("part %s has no build definition of its own: no text, no unlock level", id)
      end
    else
      DCT.warn("part %s not in the hardware catalog (ModKit error above?)", id)
    end
  end
  DCT.log("texts set (%s): %s and %d modules", lang_code, t.cab_name, #PART_ORDER)
  return true
end

-- The cabinet and its core --------------------------------------------------------------------------------------

local SW12 = nil      -- native class object (never unloaded)
local function sw12_class()
  if not valid(SW12) then SW12 = find(PATH.sw12_class) end
  return SW12
end

-- The core's own build definition (see the top): a copy of DA_Build_NetworkSwitch12 in its package, root set, never
-- added to the build catalog. Saves point to it; it must exist before a save loads, so it is made in the main menu.
local CORE_DEF_NAME = "DA_Build_FiberCabinetCore"
local core_def_path = nil
local function core_def()
  if core_def_path then
    local d = find(core_def_path)
    if d then return d end
  end
  local sw = find(PATH.sw12_def)
  if not sw then return nil end
  local pkg = nil
  pcall(function() pkg = sw:GetOuter() end)
  if not valid(pkg) then return nil end
  local path = nm(pkg) .. "." .. CORE_DEF_NAME
  local d = find(path)
  if not d then
    local cls = nil
    pcall(function() cls = sw:GetClass() end)
    local ok, o = pcall(StaticConstructObject, cls, pkg, FName(CORE_DEF_NAME), 0x1 | 0x2 | 0x80, 0, false, false, sw)
    if not ok or not valid(o) then
      once("coredef", "WARN: core definition not made (%s), cores keep the Switch 12 definition", tostring(o))
      return nil
    end
    d = o
    pcall(function() d.bRemovable = false end)
    -- movable for the game, so G on a socket starts a move instead of "Cannot be moved"; the mod hands that move to the
    -- cabinet at once (core_pickup_to_cabinet). Not removable: X on a socket is turned to the cabinet (x_at_socket).
    pcall(function() d.bMovable = true end)
    -- not placeable (the copy key on a socket would start placing it): no free or grid placement, only on a snap
    -- point, and none accepts it
    pcall(function() d.Placement.bAllowFree = false end)
    pcall(function() d.Placement.bAllowGrid = false end)
    pcall(function() d.Placement.bRequireSnapPoint = true end)
    set_text(d, sw, "DisplayName", T().core_name)
    local rem, mov, free = "?", "?", "?"
    pcall(function() rem, mov, free = tostring(d.bRemovable), tostring(d.bMovable), tostring(d.Placement.bAllowFree) end)
    local still = find(path) ~= nil
    DCT.log("core definition %s made: removable %s, movable %s, free placement %s, findable %s", path, rem, mov, free, tostring(still))
    if not still then return nil end
  end
  core_def_path = path
  return d
end

-- Collision channel of the game's interaction trace (InteractionComponent.TraceChannel, 16 in build 27393617).
local ICH = nil
local function interaction_channel()
  if ICH then return ICH end
  local pc = DCT.player()
  local pawn = nil
  pcall(function() pawn = pc.Pawn end)
  for _, c in ipairs(FindAllOf("InteractionComponent") or {}) do
    local o = nil
    pcall(function() o = c:GetOwner() end)
    if valid(pawn) and same(o, pawn) then
      local ch = nil
      pcall(function() ch = c.TraceChannel end)
      if type(ch) == "number" and ch > 0 then ICH = ch end
    end
  end
  return ICH or 16
end

local is_host, name_number                -- further down
local function cabinets()
  local ok, list = pcall(DCT.placed, CAB_ID)
  list = ok and type(list) == "table" and list or {}
  if is_host() then return list end
  -- Co-op guest: DCT.placed reads the build manager's list, and it is not known whether guests get it with this mod's
  -- definition. The rack name is sent to every player, and the host gives every cabinet its own ("Fiber Cabinet 01").
  local seen = {}
  for _, c in ipairs(list) do seen[addr(c) or 0] = true end
  for _, r in ipairs(DCT.find_all("DCTStorageRackS1") or {}) do
    local a, n = addr(r), nil
    pcall(function() n = str(r.RackName) end)
    if a and not seen[a] and name_number(n) then list[#list + 1] = r end
  end
  return list
end

local function cabinet_at(l, list)
  for _, c in ipairs(list or cabinets()) do
    if close(loc(c), l, 2) then return c end
  end
  return nil
end

local function core_at(l, switches)
  for _, s in ipairs(switches) do
    if close(loc(s), l, 2) then return s end
  end
  return nil
end

local function slot_point(cab, name)
  local pts = nil
  pcall(function() pts = cab.SlotPoints end)
  for i = 1, len(pts) do
    local sp = at(pts, i)
    if valid(sp) and nm(sp) == name then return sp end
  end
  return nil
end

local function slot_id(cab, i)
  local s = nil
  pcall(function() s = at(cab.Slots, i) end)
  local v = s and str(s) or nil
  if v == "None" or v == "" then return nil end
  return v
end

-- Sockets of the port module in a bay (0 = empty or something else), and the socket layout used for that bay.
local function bay_ports(cab, bay)
  return PORT_MODULES[slot_id(cab, SLOT_BAY1 + bay - 1) or ""] or 0
end
local function bay_layout(cab, bay)
  return LAYOUT[bay_ports(cab, bay)] or LAYOUT[8]
end

-- World place of output n of the core of this cabinet (and the socket scale of its bay).
local function outlet_place(cab, n, fr)
  if n == INTERNAL then
    local d = nil
    pcall(function() d = cab.DataPort end)
    local P = wloc(d)
    if not P then return nil end
    local dx, dy = fr.o.X - P.X, fr.o.Y - P.Y
    local l = math.sqrt(dx * dx + dy * dy)
    if l < 1 then return P end
    return { X = P.X + dx / l * INTERNAL_IN, Y = P.Y + dy / l * INTERNAL_IN, Z = P.Z }
  end
  local bay = (n - 1) // BAY_STRIDE + 1
  local j = (n - 1) % BAY_STRIDE
  local S = wloc(slot_point(cab, string.format("Bay_%02d", bay)))
  if not S then return nil end
  local L = bay_layout(cab, bay)
  local row, col = j // L.cols, j % L.cols
  local step, pitch = SOCKET_W * L.scale + L.gap, SOCKET_H * L.scale + L.gap
  -- socket 1 top left as the player sees it (facing the front, the cabinet's right is the player's left); 2 rows
  local off = ((L.cols - 1) / 2 - col) * step
  local z = S.Z + GRID_Z + pitch / 2 - row * pitch
  return { X = S.X + fr.f[1] * GRID_FWD + fr.r[1] * off, Y = S.Y + fr.f[2] * GRID_FWD + fr.r[2] * off, Z = z }, L.scale
end

-- World place of the core's input: in the cabinet's network socket (hidden there; its cable ends in that socket).
local function input_place(cab)
  local d = nil
  pcall(function() d = cab.DataPort end)
  return wloc(d)
end

-- Size of the game's socket model (from the mesh bounds of output 1, once per game start).
local size_read = false
local function read_socket_size(core)
  if size_read then return end
  local p = nil
  pcall(function() p = at(core.OutletPorts, 1) end)
  local mesh = nil
  pcall(function() mesh = p.StaticMesh end)
  if not valid(mesh) then return end
  size_read = true
  local ok, b = pcall(function() return mesh:GetBounds() end)
  local ex, ey, ez = nil, nil, nil
  if ok and b then pcall(function() ex, ey, ez = b.BoxExtent.X, b.BoxExtent.Y, b.BoxExtent.Z end) end
  if type(ex) == "number" and type(ey) == "number" and type(ez) == "number" then
    local w, h, d = 2 * math.max(ex, ey), 2 * ez, 2 * math.min(ex, ey)
    if w >= 3 and w <= 20 and h >= 3 and h <= 20 then SOCKET_W, SOCKET_H = w, h end
    if d >= 1 and d <= 8 then SOCKET_D = d end
    DCT.log("socket model %s: %.1f x %.1f x %.1f cm, grid uses %.1f x %.1f cm", nm(mesh), 2 * ex, 2 * ey, 2 * ez, SOCKET_W, SOCKET_H)
  else
    DCT.warn("socket model size not read (%s), grid uses %.1f x %.1f cm", tostring(b), SOCKET_W, SOCKET_H)
  end
end

local function frame(cab)
  local o = loc(cab)
  if not o then return nil end
  local y = yaw_of(cab)
  local r = math.rad(y)
  return { o = o, yaw = y, f = { math.cos(r), math.sin(r) }, r = { -math.sin(r), math.cos(r) } }
end

-- Collision of a shown catch sphere (read from the cabinet's own network socket before it is first changed).
local SPHERE_ON = nil
local function sphere_on(cab)
  if SPHERE_ON then return SPHERE_ON end
  local v = nil
  pcall(function() v = cab.DataPort.CatchSphere:GetCollisionEnabled() end)
  if type(v) == "number" and v > 0 then SPHERE_ON = v end
  return SPHERE_ON or 1
end

local function show_port(p, on, sphere)
  if not valid(p) then return end
  pcall(function() p:SetVisibility(on, true) end)
  pcall(function() p.CatchSphere:SetCollisionEnabled(on and sphere or 0) end)
  -- a shown socket also stops the interaction trace (ECR_Block), so E there reaches the core (the hidden core has no
  -- body that would do it, like a normal switch's)
  if on then pcall(function() p.CatchSphere:SetCollisionResponseToChannel(interaction_channel(), 2) end) end
end

-- Gives the core its outputs and puts all of them, and its input, on their places (all outputs hidden).
-- Carrier: a plain box behind the sockets of each port module, from the cabinet's front frame to just behind the
-- sockets, so the sockets sit on a module that sticks out of the cabinet instead of floating 9 cm in front of it
-- (Marvin's picture 7.webp, 16.12.2026). The sockets must stay 9 cm out (focus rule above). The box is a component of
-- the core (the engine cube, as DCT_SecondFloor builds its floors), in the material of the switch's housing, without
-- collision, so it never catches the player's aim or blocks walking. Made again after every load (not saved). Each box
-- carries the tag GlasfaserCarrier<bay> and is found again by it on the core (a list in the mod made them twice after a
-- load: the core's BeginPlay comes before the world change event that emptied the list, measured 16.12.2026).
-- The box starts 3 cm inside the port module's sled and has the sled's width and height, so it reads as the sled itself
-- coming out of its bay, without an edge at the cabinet's front (Marvin's picture 8.png: boxes starting at the front
-- looked glued on). The sled's size comes from its part object's bounds; fallback: measured values (front 44.6 cm in
-- front of the snap point, 20 cm high).
-- The box must not share a plane with the sled or the sockets, or the two models fight over the same pixels (Marvin's
-- picture 12.png, "flickers"): it is 6 mm wider and higher than the sled on every side, reaches only 4 mm into the
-- sled, and ends 3 mm behind the sockets' back faces.
local SLED_FRONT, SLED_H, SLED_INSET, BOX_MARGIN, BOX_GAP = 44.6, 20, 0.4, 0.6, 0.3
local CARRIER_TAG = "GlasfaserCarrier"
local carrier_parts = nil
local function carrier_assets(core)
  if carrier_parts and valid(carrier_parts.cube) and valid(carrier_parts.cls) then return carrier_parts end
  local cube, cls = find("/Engine/BasicShapes/Cube.Cube"), find("/Script/Engine.StaticMeshComponent")
  if not (cube and cls) then
    once("carrier", "WARN: no carrier boxes: cube mesh %s, mesh component class %s", tostring(cube ~= nil), tostring(cls ~= nil))
    return nil
  end
  local mat = nil
  pcall(function() mat = core.Body:GetMaterial(0) end)
  -- after a load the housing has a dynamic copy of its material (lighter look, 16.12.2026): use the material it copies
  local mid = find("/Script/Engine.MaterialInstanceDynamic")
  local is_mid = false
  pcall(function() is_mid = mid ~= nil and mat:IsA(mid) end)
  if is_mid then
    local parent = nil
    pcall(function() parent = mat.Parent end)
    if valid(parent) then mat = parent end
  end
  if not valid(mat) then mat = find("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial") end
  carrier_parts = { cube = cube, cls = cls, mat = mat }
  DCT.log("carrier boxes: cube mesh, material %s", nm(mat))
  return carrier_parts
end

local function find_carriers(core, cls)
  local set, list = {}, nil
  pcall(function() list = core:K2_GetComponentsByClass(cls) end)
  for i = 1, len(list) do
    local c = at(list, i)
    pcall(function() if type(c) == "userdata" and c.get then c = c:get() end end)
    if valid(c) then
      for bay = 1, BAYS do
        local ok, has = pcall(function() return c:ComponentHasTag(FName(CARRIER_TAG .. bay)) end)
        if ok and has == true then
          if set[bay] then pcall(function() c:K2_DestroyComponent(c) end) else set[bay] = c end
        end
      end
    end
  end
  return set
end

-- Size of the part in a bay: its part object (the build manager records it with the bay as snap point) and its bounds
-- (world, axis aligned: cabinets stand at multiples of 90 degrees). Values in cm relative to the bay's snap point S.
local sled_logged = false
local function sled_box(cab, bay, fr, S)
  local sp = slot_point(cab, string.format("Bay_%02d", bay))
  local bm = DCT.find("BaquBuildManager")
  local grid_w = GRID_COLS * (SOCKET_W + GRID_GAP) + GRID_GAP
  local box = { front = SLED_FRONT, w = grid_w, h = SLED_H, zc = S.Z + GRID_Z, lat = 0, measured = false }
  if not (valid(sp) and valid(bm)) then return box end
  local spa, actor, list = addr(sp), nil, nil
  pcall(function() list = bm.Placed end)
  for k = 1, len(list) do
    local a = nil
    pcall(function() if addr(list[k].SnapPoint) == spa then a = list[k].Actor end end)
    if valid(a) then actor = a end
  end
  if not actor then return box end
  local O, E = {}, {}
  local ok = pcall(function() actor:GetActorBounds(false, O, E, false) end)
  if not (ok and type(E.X) == "number" and type(O.X) == "number") then return box end
  local half_f = math.abs(fr.f[1]) * E.X + math.abs(fr.f[2]) * E.Y
  local half_w = math.abs(fr.r[1]) * E.X + math.abs(fr.r[2]) * E.Y
  local front = (O.X - S.X) * fr.f[1] + (O.Y - S.Y) * fr.f[2] + half_f
  local lat = (O.X - S.X) * fr.r[1] + (O.Y - S.Y) * fr.r[2]
  if not sled_logged then
    sled_logged = true
    DCT.log("port module sled: front %.1f cm in front of the bay, %.1f wide, %.1f high, centre %.1f up, %.1f aside",
      front, 2 * half_w, 2 * E.Z, O.Z - S.Z, lat)
  end
  -- only plausible sizes (a wrong object would make a huge box)
  if front > 30 and front < GRID_FWD - SOCKET_D / 2 - BOX_GAP - 0.5 and half_w > 10 and half_w < 30 and E.Z > 5 and E.Z < 13 and math.abs(lat) < 10 then
    box.front, box.w, box.h, box.zc, box.lat, box.measured = front, math.max(2 * half_w, grid_w), 2 * E.Z, O.Z, lat, true
  else
    once("sled_size", "WARN: port module sled size not plausible, carrier boxes use the measured fallback")
  end
  return box
end

local function update_carriers(cab, core)
  local A = carrier_assets(core)
  if not A then return end
  local fr = frame(cab)
  if not fr then return end
  local set = find_carriers(core, A.cls)
  local rot = { Pitch = 0, Yaw = fr.yaw, Roll = 0 }
  for bay = 1, BAYS do
    local want = PORT_MODULES[slot_id(cab, SLOT_BAY1 + bay - 1) or ""] ~= nil
    local c = set[bay]
    if not valid(c) then c = nil end
    if want and not c then
      local ok, e = pcall(function()
        c = core:AddComponentByClass(A.cls, false, { Rotation = { X = 0, Y = 0, Z = 0, W = 1 },
          Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 0.01, Y = 0.01, Z = 0.01 } }, false)
      end)
      if valid(c) then
        pcall(function() c:SetMobility(2) end)
        pcall(function() c:SetStaticMesh(A.cube) end)
        if A.mat then pcall(function() c:SetMaterial(0, A.mat) end) end
        pcall(function() c:SetCollisionEnabled(0) end)
        pcall(function() c.ComponentTags[1] = FName(CARRIER_TAG .. bay) end)
        local tagged = false
        pcall(function() tagged = c:ComponentHasTag(FName(CARRIER_TAG .. bay)) end)
        if not tagged then once("carrier_tag", "WARN: carrier box not tagged (it may be made twice after a load)") end
        set[bay] = c
      else
        c = nil
        once("carrier_make", "WARN: carrier box not made: %s", tostring(e))
      end
    end
    if c then
      local S = wloc(slot_point(cab, string.format("Bay_%02d", bay)))
      if want and S then
        local b = sled_box(cab, bay, fr, S)
        local back = b.front - SLED_INSET
        local depth = GRID_FWD - SOCKET_D * bay_layout(cab, bay).scale / 2 - BOX_GAP - back
        local mid = back + depth / 2
        local P = { X = S.X + fr.f[1] * mid + fr.r[1] * b.lat, Y = S.Y + fr.f[2] * mid + fr.r[2] * b.lat, Z = b.zc }
        pcall(function() c:K2_SetWorldLocationAndRotation(P, rot, false, {}, true) end)
        pcall(function() c:SetWorldScale3D({ X = depth / 100, Y = (b.w + 2 * BOX_MARGIN) / 100, Z = (b.h + 2 * BOX_MARGIN) / 100 }) end)
        pcall(function() c:SetVisibility(true, false) end)
      else
        pcall(function() c:SetVisibility(false, false) end)
      end
    end
  end
end

-- Where the player's aim (interaction channel) is caught at the cabinet: its own parts stop catching it, except its
-- sockets (power, data, cooling: port and catch sphere) and sphere markers that are not in front of a bay holding a port
-- module; instead a box of the mod (tag GlasfaserFocusBox) catches it, from the back to 1 cm behind the sleds' front.
-- So E on the cabinet still reaches the cabinet (rack menu), and in front of the sleds only the core's sockets catch E.
-- Collision answers are not saved: done again after every load and when the modules change.
local moving_core = false                -- true while the mod itself moves a core after its cabinet
local x_open = nil                       -- address of a core whose sockets let the aim through (X at a socket, 3 s)
local FOCUS_TAG = "GlasfaserFocusBox"
local focus_logged = {}
local function cabinet_focus(cab)
  local fr = frame(cab)
  if not fr then return end
  local ch = interaction_channel()
  local keep = {}
  for _, f in ipairs({ "DataPort", "PowerPort", "CoolingPort" }) do
    local port = nil
    pcall(function() port = cab[f] end)
    if valid(port) then
      keep[addr(port) or 0] = true
      pcall(function() local sp = port.CatchSphere; if valid(sp) then keep[addr(sp) or 0] = true end end)
    end
  end
  -- bays holding a port module (their fronts belong to the sockets)
  local bays = {}
  for bay = 1, BAYS do
    if PORT_MODULES[slot_id(cab, SLOT_BAY1 + bay - 1) or ""] then
      local S = wloc(slot_point(cab, string.format("Bay_%02d", bay)))
      if S then bays[#bays + 1] = S end
    end
  end
  -- the game's service aim of the bays holding a port module (DrvBayNN, DrvLedNN): off, so it does not claim the view
  -- in front of the sockets (port modules never fail); back on when the bay holds something else again
  local svc_cls = find("/Script/AITycoon.DCTServicePartComponent")
  local svc = nil
  if svc_cls then pcall(function() svc = cab:K2_GetComponentsByClass(svc_cls) end) end
  local svc_off = 0
  for i = 1, len(svc) do
    local c = at(svc, i)
    pcall(function() if type(c) == "userdata" and c.get then c = c:get() end end)
    local kind, num = nil, nil
    pcall(function() kind, num = nm(c):match("^Drv(%a+)(%d%d)$") end)
    num = tonumber(num)
    if kind and num and num >= 1 and num <= BAYS then
      local port_bay = PORT_MODULES[slot_id(cab, SLOT_BAY1 + num - 1) or ""] ~= nil
      if port_bay then
        pcall(function() c.bInteractive = false end)
        pcall(function() c:SetCollisionEnabled(0) end)
        svc_off = svc_off + 1
      else
        if kind == "Bay" then pcall(function() c.bInteractive = true end) end
        pcall(function() c:SetCollisionEnabled(1) end)
      end
    elseif valid(c) then
      -- every other service part keeps its aim (storage arrays have only the bays' ones in build 27393617)
      keep[addr(c) or 0] = true
    end
  end
  local function before_module_bay(c)
    local P = nil
    pcall(function() P = c:K2_GetComponentLocation() end)
    if not P then return false end
    for _, S in ipairs(bays) do
      local fwd = (P.X - S.X) * fr.f[1] + (P.Y - S.Y) * fr.f[2]
      local lat = (P.X - S.X) * fr.r[1] + (P.Y - S.Y) * fr.r[2]
      if fwd > SLED_FRONT - 15 and math.abs(lat) < 26 and P.Z >= S.Z - 2 and P.Z <= S.Z + 22 then return true end
    end
    return false
  end
  local pcls, scls, bcls = find("/Script/Engine.PrimitiveComponent"), find("/Script/Engine.SphereComponent"), find("/Script/Engine.BoxComponent")
  if not (pcls and bcls) then once("focus_cls", "WARN: engine classes for the focus box not found"); return end
  local list, box, ignored, kept = nil, nil, 0, 0
  pcall(function() list = cab:K2_GetComponentsByClass(pcls) end)
  for i = 1, len(list) do
    local c = at(list, i)
    pcall(function() if type(c) == "userdata" and c.get then c = c:get() end end)
    if valid(c) then
      local tagged = false
      pcall(function() tagged = c:ComponentHasTag(FName(FOCUS_TAG)) end)
      if tagged then
        if box then pcall(function() c:K2_DestroyComponent(c) end) else box = c end
      elseif not keep[addr(c) or 0] then
        local r = nil
        pcall(function() r = c:GetCollisionResponseToChannel(ch) end)
        if r == 2 then
          local sphere = false
          pcall(function() sphere = scls ~= nil and c:IsA(scls) end)
          if sphere and not before_module_bay(c) then
            kept = kept + 1
          else
            pcall(function() c:SetCollisionResponseToChannel(ch, 0) end)
            ignored = ignored + 1
          end
        end
      end
    end
  end
  if not box then
    pcall(function()
      box = cab:AddComponentByClass(bcls, false, { Rotation = { X = 0, Y = 0, Z = 0, W = 1 },
        Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }, false)
    end)
    if not valid(box) then once("focus_box", "WARN: focus box not made: the cabinet's front keeps catching E"); return end
    pcall(function() box.ComponentTags[1] = FName(FOCUS_TAG) end)
    pcall(function() box:SetCollisionEnabled(1) end)                 -- query only
    pcall(function() box:SetCollisionResponseToAllChannels(0) end)
    pcall(function() box:SetCollisionResponseToChannel(ch, 2) end)
    pcall(function() box:SetHiddenInGame(true, false) end)
  end
  -- size: the cabinet's bounds sideways and in height, from its back to 1 cm behind the sleds' front
  local O, E = {}, {}
  local okB = pcall(function() cab:GetActorBounds(true, O, E, false) end)
  if not (okB and type(E.X) == "number") then return end
  local half_w = math.abs(fr.r[1]) * E.X + math.abs(fr.r[2]) * E.Y
  local half_f = math.abs(fr.f[1]) * E.X + math.abs(fr.f[2]) * E.Y
  local c0 = (O.X - fr.o.X) * fr.f[1] + (O.Y - fr.o.Y) * fr.f[2]
  local back = c0 - half_f
  -- keep the sockets at the back (network, power) free: the box ends 6 cm in front of the network socket
  local D = nil
  pcall(function() D = wloc(cab.DataPort) end)
  if D then back = math.max(back, (D.X - fr.o.X) * fr.f[1] + (D.Y - fr.o.Y) * fr.f[2] + 6) end
  local S1 = wloc(slot_point(cab, "Bay_01"))
  local s_fwd = S1 and ((S1.X - fr.o.X) * fr.f[1] + (S1.Y - fr.o.Y) * fr.f[2]) or 0
  local front = s_fwd + SLED_FRONT - 1
  if front <= back + 10 then return end
  local mid = (back + front) / 2
  pcall(function() box:SetBoxExtent({ X = (front - back) / 2, Y = half_w, Z = E.Z }, true) end)
  pcall(function() box:K2_SetWorldLocationAndRotation({ X = fr.o.X + fr.f[1] * mid, Y = fr.o.Y + fr.f[2] * mid, Z = O.Z },
    { Pitch = 0, Yaw = fr.yaw, Roll = 0 }, false, {}, true) end)
  local key = string.format("%s|%d|%d|%d|%d", tostring(addr(cab)), ignored, kept, #bays, svc_off)
  if not focus_logged[key] then
    focus_logged[key] = true
    DCT.log("%s: aim catching: %d own parts ignore channel %d, %d markers kept, focus box %.0f..%.0f cm (bounds %.0f), %d module bays, %d service parts off",
      tostring(str(cab.RackName)), ignored, ch, kept, back, front, c0 + half_f, #bays, svc_off)
  end
end

local function place_core_ports(cab, core)
  local n = DCT.ports.count(core)
  if not n then return false, "core has no outputs" end
  if n < OUTPUTS then
    local ok, err = pcall(DCT.ports.add, core, OUTPUTS)
    if not ok then return false, "outputs not added: " .. tostring(err) end
  end
  read_socket_size(core)
  local fr = frame(cab)
  if not fr then return false, "cabinet has no place" end
  local rot = { Pitch = 0, Yaw = fr.yaw, Roll = 0 }
  local outs = core.OutletPorts
  for i = 1, OUTPUTS do
    local p = at(outs, i)
    local P, sc = outlet_place(cab, i, fr)
    if valid(p) and P then
      pcall(function() p:K2_SetWorldLocation(P, false, {}, true) end)
      pcall(function() p:K2_SetWorldRotation(rot, false, {}, true) end)
      sc = sc or 1
      pcall(function() p:SetWorldScale3D({ X = sc, Y = sc, Z = sc }) end)
      show_port(p, false, 0)
    end
  end
  local D = nil
  pcall(function() D = cab.DataPort end)
  local P = input_place(cab)
  if P then
    local r = nil
    pcall(function() r = D:K2_GetComponentRotation() end)
    pcall(function() core.InputPort:K2_SetWorldLocation(P, false, {}, true) end)
    if r then pcall(function() core.InputPort:K2_SetWorldRotation({ Pitch = r.Pitch, Yaw = r.Yaw, Roll = r.Roll }, false, {}, true) end) end
  end
  update_carriers(cab, core)
  return true
end

-- True when the core's sockets are not where they belong (the game may set them again after the BeginPlay hook).
local function ports_misplaced(cab, core)
  local fr = frame(cab)
  if not fr then return false end
  local outs = nil
  pcall(function() outs = core.OutletPorts end)
  for _, i in ipairs({ 1, 8, 13, 24, INTERNAL }) do
    local p = at(outs, i)
    local P, sc = outlet_place(cab, i, fr)
    if valid(p) and P and not close(wloc(p), P, 1) then return true end
    if valid(p) and sc then
      local s = nil
      pcall(function() s = p:K2_GetComponentScale() end)
      if s and type(s.X) == "number" and math.abs(s.X - sc) > 0.01 then return true end
    end
  end
  local ip = nil
  pcall(function() ip = core.InputPort end)
  local a, b = wloc(ip), input_place(cab)
  return a ~= nil and b ~= nil and not close(a, b, 1)
end

-- Lays every cable at the core again (its uplink, and racks and devices on its outputs), after sockets moved.
local RACK_CLASSES = { "DCTServerRack", "DCTStorageRack", "DCTStorageRackS1", "DCTStorageRackS2", "DCTMainframe" }
local NET_CLASSES = { "DCTNetworkHub", "DCTNetworkSwitch", "DCTNetworkSwitch3", "DCTNetworkSwitch8", "DCTNetworkSwitch12" }
local function relay_cables(core)
  pcall(function() core:OnRep_Input() end)
  local seen, n = {}, 0
  for _, list in ipairs({ RACK_CLASSES, NET_CLASSES }) do
    for _, c in ipairs(list) do
      for _, o in ipairs(DCT.find_all(c) or {}) do
        local a = addr(o)
        if a and not seen[a] and a ~= addr(core) then
          seen[a] = true
          local rack_hit, dev_hit = false, false
          pcall(function() rack_hit = same(o.DataSource, core) end)
          if rack_hit then pcall(function() o:OnRep_Sources() end); n = n + 1 end
          pcall(function() dev_hit = same(o.InputSource, core) end)
          if dev_hit then pcall(function() o:OnRep_Input() end); n = n + 1 end
        end
      end
    end
  end
  return n
end

-- Hides everything of the core except its cable (input route) and the ports (shown by the port logic).
local CORE_PARTS = { "Body", "ArtMesh", "StatusLed", "StatusText", "Screen", "ScreenBezel", "StackCollar", "CablePort" }
local CORE_LISTS = { "BlockoutParts", "StandInParts" }
local function hide_core_parts(core)
  local changed = 0
  local input = nil
  pcall(function() input = core.InputPort end)
  local function off(c)
    if not valid(c) or same(c, input) then return end
    local vis = true
    pcall(function() vis = c:IsVisible() end)
    if vis then
      pcall(function() c:SetVisibility(false, false) end)
      changed = changed + 1
    end
    pcall(function() c:SetCollisionEnabled(0) end)
  end
  for _, f in ipairs(CORE_PARTS) do
    local c = nil
    pcall(function() c = core[f] end)
    off(c)
  end
  for _, f in ipairs(CORE_LISTS) do
    local list = nil
    pcall(function() list = core[f] end)
    for i = 1, len(list) do off(at(list, i)) end
  end
  pcall(function() core.AlarmLight:SetVisibility(false, false) end)
  -- shapes (catch spheres) always hidden in game, or they are drawn as red wire spheres (a fix for worlds where
  -- version cd9db46 had shown them while a rack menu was open)
  local shape = find("/Script/Engine.ShapeComponent")
  if shape then
    local list = nil
    pcall(function() list = core:K2_GetComponentsByClass(shape) end)
    for i = 1, len(list) do
      local c = at(list, i)
      pcall(function() if type(c) == "userdata" and c.get then c = c:get() end end)
      local hig = true
      pcall(function() hig = c.bHiddenInGame end)
      if hig == false then pcall(function() c:SetHiddenInGame(true, false) end); changed = changed + 1 end
    end
  end
  -- particle effects of the switch (work, heat, failure: measured 16.12.2026, visible components)
  local ncls = find(PATH.niagara)
  if ncls then
    local list = nil
    pcall(function() list = core:K2_GetComponentsByClass(ncls) end)
    for i = 1, len(list) do
      local c = at(list, i)
      pcall(function() if type(c) == "userdata" and c.get then c = c:get() end end)
      off(c)
    end
  end
  return changed
end

-- Per-cabinet values of this world (plain Lua only), by cabinet actor address.
local S = {}
local ready = false        -- true from shortly after "game ready" until the next world change
local gen = 0              -- counts world changes (a delayed "ready" of an older world is ignored)
local ticks = 0
local function cab_state(cab)
  local a = addr(cab) or 0
  local s = S[a]
  if not s then s = { bad = 0, good = 0, hold = 0 }; S[a] = s end
  return s
end

-- Spawns the core of a cabinet: hidden before its first frame, then registered with the build manager.
local function spawn_core(cab)
  local def = find(PATH.sw12_def)
  if not def then return nil, "no Switch 12 definition" end
  local reg_def = core_def() or def
  local cls = nil
  pcall(function() local c = def.ActorClass; if valid(c) then cls = c end end)
  if not cls then
    local ksl = find(PATH.ksl)
    pcall(function() local c = ksl:LoadClassAsset_Blocking(def.ActorClass); if valid(c) then cls = c end end)
  end
  if not cls then
    for _, s in ipairs(DCT.find_all("DCTNetworkSwitch12") or {}) do
      if not cls then pcall(function() local c = s:GetClass(); if valid(c) then cls = c end end) end
    end
  end
  if not cls then return nil, "no Switch 12 class" end
  local gs, pc, bm = find(PATH.gs), DCT.player(), DCT.find("BaquBuildManager")
  if not (gs and valid(pc) and valid(bm)) then return nil, "no game statics, player or build manager" end
  local l = loc(cab)
  if not l then return nil, "cabinet has no place" end
  local xf = transform(l, yaw_of(cab))
  local a = nil
  local okS, eS = pcall(function() a = gs:BeginDeferredActorSpawnFromClass(pc, cls, xf, 1, nil, 1) end)
  if not valid(a) then return nil, "spawn failed: " .. tostring(eS) end
  pcall(function() a:SetActorHiddenInGame(true) end)
  local okF, eF = pcall(function() gs:FinishSpawningActor(a, xf, 1) end)
  if not okF then DCT.warn("FinishSpawningActor: %s", tostring(eF)) end
  local n0 = len(bm.Placed)
  local okR, eR = pcall(function() bm:RegisterExistingActor(a, reg_def, nil, 0) end)
  local n1 = len(bm.Placed)
  if not okR or n1 ~= n0 + 1 then
    DCT.warn("core not registered (%s, placed %d -> %d): removed again", tostring(eR), n0, n1)
    pcall(function() a:K2_DestroyActor() end)
    return nil, "not registered"
  end
  return a
end

-- The cabinet's own network: hidden output 97 of its core, without cable points.
local function clear_points(arr)
  pcall(function() arr:Empty() end)
  return len(arr) == 0
end

local function read_points(arr)
  local pts = {}
  for i = 1, len(arr) do
    local p = at(arr, i)
    if p then pts[#pts + 1] = { X = p.X, Y = p.Y, Z = p.Z } end
  end
  return pts
end

local function write_points(arr, pts)
  clear_points(arr)
  for i, p in ipairs(pts) do
    pcall(function() arr[i] = { X = p.X, Y = p.Y, Z = p.Z } end)
  end
  return len(arr) == #pts
end

local function link_internal(cab, core, why)
  local ok = pcall(function() cab.DataSource = core; cab.DataOutlet = INTERNAL - 1 end)
  pcall(function() clear_points(cab.DataCablePoints) end)
  pcall(function() cab:OnRep_Sources() end)
  pcall(function() cab.DataRoute:SetVisibility(false, true) end)
  DCT.log("%s: linked to its core (output %d) [%s]%s", tostring(str(cab.RackName)), INTERNAL, why, ok and "" or " FAILED")
end

-- The cabinet's own network socket is the uplink socket, always shown and aimable like at any rack. The core's input
-- sits hidden in it and is never aimed at (the player always reaches the cabinet's socket; see the interaction hooks).
local function set_sockets(cab, core)
  local s = cab_state(cab)
  local want = tostring(addr(core))
  if s.sockets == want and ticks % 20 ~= 0 then return end
  s.sockets = want
  local on = sphere_on(cab)
  pcall(function() cab.DataPort:SetVisibility(true, false) end)
  pcall(function() cab.DataPort.CatchSphere:SetCollisionEnabled(on) end)
  pcall(function() core.InputPort:SetVisibility(false, false) end)
  pcall(function() core.InputPort.CatchSphere:SetCollisionEnabled(0) end)
end

-- The cabinet's own data cable: while it comes from the core's hidden output 97 the game still draws it, from the
-- network socket down to the floor (measured 16.12.2026). It is hidden then; shown while the uplink is on the cabinet.
local function set_route(cab, visible)
  pcall(function() cab.DataRoute:SetVisibility(visible, true) end)
end

-- Power rule: uplink from the core to the cabinet (cut) and back (restore).
local function cut(cab, core, why)
  local src, outlet, pts = nil, nil, {}
  pcall(function() src = core.InputSource; outlet = core.InputOutlet; pts = read_points(core.InputCablePoints) end)
  if not valid(src) then return end
  pcall(function() core.InputSource = nil end)
  pcall(function() clear_points(core.InputCablePoints) end)
  pcall(function() core:OnRep_Input() end)
  local ok = pcall(function() cab.DataSource = src; cab.DataOutlet = outlet end)
  local okP = false
  pcall(function() okP = write_points(cab.DataCablePoints, pts) end)
  pcall(function() cab:OnRep_Sources() end)
  pcall(function() cab:OnRep_CablePoints() end)
  set_route(cab, true)
  DCT.log("%s: %s -> uplink (%s output %s, %d points%s) moved from the core to the cabinet, everything behind it has no network",
    tostring(str(cab.RackName)), why, nm(src), tostring(outlet), #pts, okP and "" or ", points NOT copied")
  if not ok then DCT.warn("cut: cabinet source not written") end
end

local function restore(cab, core)
  local src, outlet, pts = nil, nil, {}
  pcall(function() src = cab.DataSource; outlet = cab.DataOutlet; pts = read_points(cab.DataCablePoints) end)
  if not valid(src) or same(src, core) then return end
  pcall(function() cab.DataSource = core; cab.DataOutlet = INTERNAL - 1 end)
  pcall(function() clear_points(cab.DataCablePoints) end)
  pcall(function() cab:OnRep_Sources() end)
  pcall(function() cab:OnRep_CablePoints() end)
  set_route(cab, false)
  local ok = pcall(function() core.InputSource = src; core.InputOutlet = outlet end)
  local okP = false
  pcall(function() okP = write_points(core.InputCablePoints, pts) end)
  pcall(function() core:OnRep_Input() end)
  DCT.log("%s: runs -> uplink (%s output %s, %d points%s) back into the core", tostring(str(cab.RackName)), nm(src),
    tostring(outlet), #pts, okP and "" or ", points NOT copied")
  if not ok then DCT.warn("restore: core input not written") end
end

-- The uplink was taken off the core at its other end (e.g. at the hub): the cabinet's socket is free again.
local function unlink(cab, why)
  pcall(function() cab.DataSource = nil end)
  pcall(function() clear_points(cab.DataCablePoints) end)
  pcall(function() cab:OnRep_Sources() end)
  set_route(cab, true)
  DCT.log("%s: network socket free again (%s)", tostring(str(cab.RackName)), why)
end

-- Two uplinks (a new one in the cabinet's socket while the core still has the old one): the newer one wins.
local function drop_core_input(cab, core)
  local src = nil
  pcall(function() src = core.InputSource end)
  pcall(function() core.InputSource = nil end)
  pcall(function() clear_points(core.InputCablePoints) end)
  pcall(function() core:OnRep_Input() end)
  DCT.log("%s: a new uplink is in the cabinet's socket, the core's old one (%s) is unplugged", tostring(str(cab.RackName)), nm(src))
end

-- Cables on outputs of the core that have no socket any more (a port module was taken out, or swapped for one with
-- fewer sockets): unplugged, like the cables of a removed switch (racks there show "No Network"; plan F7, measured in
-- phase 0: DataSource empty + OnRep_Sources frees the rack, the same for a device's input). Returns the number and the
-- bays they were in. Output 97 (the cabinet's own network) is never touched.
local function unplug_hidden(cab, core, sockets)
  local n, bays, seen = 0, {}, {}
  for _, list in ipairs({ RACK_CLASSES, NET_CLASSES }) do
    for _, c in ipairs(list) do
      for _, o in ipairs(DCT.find_all(c) or {}) do
        local a = addr(o)
        if a and not seen[a] and a ~= addr(core) and a ~= addr(cab) then
          seen[a] = true
          for _, f in ipairs({ { "DataSource", "DataOutlet", "DataCablePoints", "OnRep_Sources" },
                               { "InputSource", "InputOutlet", "InputCablePoints", "OnRep_Input" } }) do
            local hit, outlet = false, nil
            pcall(function() hit = same(o[f[1]], core); outlet = o[f[2]] end)
            if hit and type(outlet) == "number" then
              local i = outlet + 1                                   -- outlet numbers count from 0
              local bay, j = (i - 1) // BAY_STRIDE + 1, (i - 1) % BAY_STRIDE + 1
              if i >= 1 and i < INTERNAL and j > (sockets[bay] or 0) then
                pcall(function() o[f[1]] = nil end)
                pcall(function() clear_points(o[f[3]]) end)
                pcall(function() o[f[4]](o) end)
                n = n + 1
                bays[bay] = true
                DCT.log("%s: cable of %s on output %d (bay %d socket %d) unplugged: the socket is gone",
                  tostring(str(cab.RackName)), nm(o), i, bay, j)
              end
            end
          end
        end
      end
    end
  end
  local list = {}
  for b in pairs(bays) do list[#list + 1] = b end
  table.sort(list)
  return n, table.concat(list, ", ")
end

-- Shows the outputs of the bays that hold a port module, hides all others; places them in the layout of their module.
-- When the modules change while the world runs, cables on outputs that have no socket any more are unplugged. A new
-- reading counts only when it is the same in two ticks in a row (the game's swap in the rack menu may pass through an
-- empty bay for a moment), and only after "ready" (while a save loads the bays are not filled yet).
local function apply_ports(cab, core, sig, force)
  if x_open ~= nil and x_open == addr(core) then return end       -- X at a socket: the sockets' aim stays open for 3 s
  local s = cab_state(cab)
  local core_changed = s.core ~= addr(core)
  local changed = s.sig ~= sig or core_changed
  if changed and not core_changed and s.sig ~= nil then
    if s.pending ~= sig then s.pending = sig; return end           -- wait for the same reading in the next tick
  end
  s.pending = nil
  if not force and not changed then return end
  local sockets = {}
  for bay = 1, BAYS do sockets[bay] = bay_ports(cab, bay) end
  if changed then place_core_ports(cab, core) end                  -- layout per module (place and size)
  local on = sphere_on(cab)
  local outs = core.OutletPorts
  local shown = 0
  for bay = 1, BAYS do
    local n = sockets[bay]
    for j = 1, BAY_STRIDE do
      local p = at(outs, (bay - 1) * BAY_STRIDE + j)
      show_port(p, j <= n, on)
      if j <= n then shown = shown + 1 end
    end
  end
  show_port(at(outs, INTERNAL), false, 0)
  update_carriers(cab, core)
  cabinet_focus(cab)
  local had = s.sig
  s.sig, s.core = sig, addr(core)
  if changed then DCT.log("%s: %d sockets shown (bays: %s)", tostring(str(cab.RackName)), shown, sig) end
  -- also every 10 s (force): a cable on a hidden output (e.g. from a save of an older test version) is unplugged too
  local nslots = 0
  pcall(function() nslots = len(cab.Slots) end)
  if ready and nslots == SLOT_COUNT and is_host() then
    local n, bays = unplug_hidden(cab, core, sockets)
    if n > 0 then
      -- the toast only when the cabinet is still there 1.5 s later: selling it with X empties it first (measured
      -- 16.12.2026: "1 cable unplugged" came right before "Sold ... with everything in it")
      local ca, msg = addr(cab), string.format(T().unplugged, tostring(shown_name(cab)), n, bays)
      DCT.after(1500, function()
        for _, c in ipairs(cabinets()) do if addr(c) == ca then toast(msg); return end end
        DCT.log("cabinet gone (sold), no unplug toast")
      end)
    end
  end
  if ready and nslots == SLOT_COUNT then
    if changed and had ~= nil then
      DCT.log("%s: modules changed, %d cables laid to the sockets' new places", tostring(str(cab.RackName)), relay_cables(core))
    end
  end
end

-- Rack name "Glasfaser-Schrank NN" / "Fiber Cabinet NN" (the game's own name otherwise says "Storage NN").
local function escape(s) return (s:gsub("%p", "%%%0")) end
name_number = function(name)
  if type(name) ~= "string" then return nil, nil end
  for code, t in pairs(TEXT) do
    local n = name:match("^" .. escape(t.rack_prefix) .. " (%d+)$")
    if n then return tonumber(n), code end
  end
  return nil, nil
end

local renamed = 0
local function name_cabinets(list)
  T()
  local used, todo = {}, {}
  for _, cab in ipairs(list) do
    local n, code = name_number(str(cab.RackName))
    if n and not used[n] then
      used[n] = true
      if code ~= lang_code then todo[#todo + 1] = { cab, n } end
    else
      todo[#todo + 1] = { cab, nil }
    end
  end
  for _, x in ipairs(todo) do
    local n = x[2]
    if not n then
      n = 1
      while used[n] do n = n + 1 end
      used[n] = true
    end
    local name = string.format("%s %02d", T().rack_prefix, n)
    local before = str(x[1].RackName)
    pcall(function() x[1].RackName = FText(name) end)
    renamed = renamed + 1
    if renamed <= 20 then DCT.log("rack name '%s' -> '%s'", tostring(before), tostring(str(x[1].RackName))) end
  end
end

-- Called right after the BeginPlay of a Switch 12 that stands exactly in a cabinet: while a save loads, or when the
-- mod spawns a core. Gives the outputs back before the game plugs the saved cables in, and hides it.
local function core_begin_play(cab, core)
  pcall(function() core:SetActorHiddenInGame(true) end)
  local ok, err = place_core_ports(cab, core)
  DCT.log("core of %s at %s: %s outputs at BeginPlay%s", tostring(str(cab.RackName)), key_of(loc(core) or { X = 0, Y = 0, Z = 0 }),
    tostring(DCT.ports.count(core)), ok and "" or (" - " .. tostring(err)))
end

-- The core's record in the build manager gets the core definition (a core from a save of an earlier 2.0.0 test still
-- has the Switch 12's; the next save then stores the core definition).
local function use_core_def(core)
  local d = core_def()
  local bm = DCT.find("BaquBuildManager")
  if not (d and valid(bm)) then return false end
  local ca = addr(core)
  local list = nil
  pcall(function() list = bm.Placed end)
  for i = 1, len(list) do
    local ra = nil
    pcall(function() ra = addr(list[i].Actor) end)
    if ra and ra == ca then
      local def_now = nil
      pcall(function() def_now = list[i].Definition end)
      if same(def_now, d) then return true end
      local before = nm(def_now)
      pcall(function() list[i].Definition = d end)
      pcall(function() def_now = list[i].Definition end)
      DCT.log("core record #%d: definition %s -> %s", i, before, nm(def_now))
      return same(def_now, d)
    end
  end
  return false
end

-- The cabinet a core belongs to, or nil when the actor is no core.
local function cabinet_of_core(a)
  local cls = sw12_class()
  if not (cls and valid(a)) then return nil end
  local isa = false
  pcall(function() isa = a:IsA(cls) end)
  if not isa then return nil end
  local l = loc(a)
  return l and cabinet_at(l) or nil
end

-- G on a socket would pick the hidden core up to move it: end that build session at once (the core definition is not
-- movable, this is the second guard).
-- Part objects in a rack's places (the build manager records each part with its place as snap point).
local function part_actors(rack)
  local res, pts = {}, {}
  local sps = nil
  pcall(function() sps = rack.SlotPoints end)
  for i = 1, len(sps) do
    local a = addr(at(sps, i))
    if a then pts[a] = true end
  end
  local bm = DCT.find("BaquBuildManager")
  local list = nil
  pcall(function() list = bm.Placed end)
  for k = 1, len(list) do
    local a, sp = nil, nil
    pcall(function() sp = addr(list[k].SnapPoint); a = list[k].Actor end)
    if sp and pts[sp] and valid(a) then res[#res + 1] = a end
  end
  return res
end

-- G on a socket (Marvin's wish 16.12.2026: "G at a socket moves the cabinet"): the game picks up the socket's owner,
-- the hidden core. Within 50 ms the mod ends that session and starts the game's own move session for the cabinet
-- (BaquBuilderComponent:BeginMove + PickUp), so the player holds the cabinet exactly as after G on the cabinet itself.
local function stop_core_pickup()
  local pc = DCT.player()
  local b = nil
  pcall(function() b = pc.Builder end)
  if not valid(b) then return end
  local held = nil
  pcall(function() held = b:GetHeldActor() end)
  if valid(held) then
    local cab = cabinet_of_core(held)
    if cab then
      pcall(function() b:EndSession() end)
      -- PickUp alone starts nothing; BeginMove first (measured 16.12.2026: session true, holding the cabinet)
      pcall(function() b:BeginMove() end)
      local ok, e = pcall(function() b:PickUp(cab) end)
      local now = nil
      pcall(function() now = b:GetHeldActor() end)
      DCT.log("%s: G at a socket picked up the hidden core: session handed to the cabinet (PickUp %s %s, holding the cabinet %s)",
        tostring(str(cab.RackName)), tostring(ok), ok and "" or tostring(e), tostring(same(now, cab)))
    end
  end
end

-- X on a socket (Marvin's wish 16.12.2026): the game would refuse it ("Cannot be removed", the socket belongs to the
-- hidden core). Real keys do not pass the server hooks first, so the mod turns the player's aim instead: when X goes
-- down while the aim is on a socket, the core's sockets let the interaction trace through for 3 s; the trace then ends
-- on the cabinet (its focus box lies right behind the sockets) and the game runs its own X for the cabinet: the dialog
-- "Sell rack with its contents" (or "empty the rack first" without contents, as at any rack).
-- Only switching the catch spheres' collision off moves the focus (measured 16.12.2026: answer "ignore" on channel 16
-- kept the focus on the socket, collision off gave the cabinet). Back on: the next tick shows the sockets again.
local function set_socket_aim(core)
  local outs = nil
  pcall(function() outs = core.OutletPorts end)
  for i = 1, len(outs) do
    local p = at(outs, i)
    if valid(p) then pcall(function() p.CatchSphere:SetCollisionEnabled(0) end) end
  end
end
local function x_at_socket()
  local fa = nil
  pcall(function() fa = DCT.player().Pawn.Interaction:GetFocusedActor() end)
  if not valid(fa) then return end
  local cab = cabinet_of_core(fa)
  if not cab then return end
  -- a co-op guest whose build manager does not list the parts: the aim would land on a sled and X would sell that one
  -- module, so X stays refused at a socket (aim at the cabinet itself)
  if not is_host() and #part_actors(cab) == 0 then return end
  local ca = addr(fa)
  set_socket_aim(fa)
  -- the port modules' sleds too: otherwise the aim lands on the sled and X sells that one module (measured 16.12.2026
  -- with the real key: "Sold Port Module 12"); with sleds and sockets off the aim card shows the cabinet
  -- every part (also the uplink module right below bay 1: aiming at the lowest row gave "Uplink Module 10G", measured)
  local sleds, ba = 0, addr(cab)
  for _, a in ipairs(part_actors(cab)) do
    pcall(function() a:SetActorEnableCollision(false) end)
    sleds = sleds + 1
  end
  x_open = ca
  DCT.log("%s: X at a socket: sockets and %d parts let the aim through to the cabinet for 3 s", tostring(str(cab.RackName)), sleds)
  DCT.after(3000, function()
    if x_open ~= ca then return end
    x_open = nil
    for _, c in ipairs(cabinets()) do
      if addr(c) == ba then for _, a in ipairs(part_actors(c)) do pcall(function() a:SetActorEnableCollision(true) end) end end
    end
    for _, sw in ipairs(DCT.find_all("DCTNetworkSwitch12") or {}) do
      if addr(sw) == ca then
        local c = cabinet_of_core(sw)
        if c then cab_state(c).sig = nil end      -- the next tick sets every socket's aim answer again
      end
    end
  end)
end

-- Full set-up after a spawn, and after a load once all parts exist: hide, name, sockets; then show the actor (only
-- its cable and the shown sockets remain visible).
local function setup_core(cab, core)
  local s = cab_state(cab)
  local n = DCT.ports.count(core)
  if n ~= OUTPUTS then
    -- Should not happen: the core gets its outputs at its BeginPlay. Late outputs mean the game may already have moved
    -- cables of outputs above 13 down to output 13.
    DCT.warn("%s: core had %s outputs (not given at its BeginPlay), given now", tostring(str(cab.RackName)), tostring(n))
    place_core_ports(cab, core)
  end
  hide_core_parts(core)
  if ports_misplaced(cab, core) then
    place_core_ports(cab, core)
    DCT.log("%s: sockets were moved after BeginPlay, set again, %d cables laid again", tostring(str(cab.RackName)), relay_cables(core))
  end
  pcall(function() core.DeviceName = FText(T().core_name) end)
  use_core_def(core)
  s.sig = nil
  pcall(function() core:SetActorHiddenInGame(false) end)
  s.setup = addr(core)
end

-- Parts filter -----------------------------------------------------------------------------------------------------
-- The cabinet's rack menu offers only its own modules and the game's power supplies; normal storage arrays do not
-- offer the cabinet's modules (Marvin's decision 16.12.2026). Stopgap: neither the game (one part list for every
-- storage array) nor the ModKit 0.6.0 has a part rule per rack (wish to MajinBarx: only_in / not_in in parts/*.json).
-- So the mod collapses the part rows that do not belong in the open rack menu (and shows them again for the next
-- rack), and a part that still gets into the wrong rack is taken out again (second guard, measured in the retest).
local CAT_DRIVE, CAT_CTRL = 4, 5          -- EDCTPartCategory Drive, Controller (header dump)
local function is_our_part(id)
  return type(id) == "string" and (PORT_MODULES[id] ~= nil or id:sub(1, #UPLINK_PREFIX) == UPLINK_PREFIX)
end
local function is_drive_or_ctrl(id)
  return type(id) == "string" and (id:sub(1, 6) == "drive_" or id:sub(1, 5) == "ctrl_")
end

-- Row titles (display and short names, after our texts are set): ours / the game's drives and controllers.
local filter_titles = nil
local function build_filter_titles()
  local cat = find(PATH.hw)
  if not cat then return nil end
  local rows = nil
  pcall(function() rows = cat.Parts end)
  local ours, foreign, n = {}, {}, 0
  for i = 1, len(rows) do
    local r = at(rows, i)
    local id, c, dn, sn = nil, nil, nil, nil
    pcall(function() id = str(r.ID); c = r.Category; dn = str(r.DisplayName); sn = str(r.ShortName) end)
    if id and (c == CAT_DRIVE or c == CAT_CTRL) then
      local set = is_our_part(id) and ours or foreign
      for _, t in ipairs({ dn, sn }) do
        if type(t) == "string" and t ~= "" then set[t] = true; n = n + 1 end
      end
    end
  end
  DCT.log("parts filter: %d names of drives and controllers read", n)
  return { ours = ours, foreign = foreign }
end

-- The rack whose menu is open (address only, never the object: no references across world changes).
local open_rack, open_title = nil, nil
local CAB_NAMES = {}                      -- names of this world's cabinets (fallback: the menu's title)
local CAB_ADDRS = {}

local hidden_rows = {}                    -- row address -> its visibility before the filter collapsed it
local function service_widget()
  local w = nil
  pcall(function() w = DCT.player():GetHUD().RackServiceWidget end)
  if valid(w) then return w end
  w = FindFirstOf("DCTRackServiceWidget")
  return valid(w) and w or nil
end

local last_menu = nil
local function filter_menu()
  local w = service_widget()
  if not w then return end
  local vis = false
  pcall(function() vis = w:IsVisible() end)
  if not vis then return end
  if not filter_titles and texts_done then filter_titles = build_filter_titles() end
  if not filter_titles then return end
  local title = nil
  pcall(function() title = str(w.HeaderTitle:GetText()) end)
  local is_cab
  if open_rack then is_cab = CAB_ADDRS[open_rack] == true else is_cab = title ~= nil and CAB_NAMES[title] == true end
  local hide = is_cab and filter_titles.foreign or filter_titles.ours
  local list, n = nil, 0
  pcall(function() list = w.PartList; n = list:GetChildrenCount() end)
  local shown, collapsed, unread = 0, 0, 0
  for i = 0, n - 1 do
    local row = nil
    pcall(function() row = list:GetChildAt(i) end)
    if valid(row) then
      local t = nil
      pcall(function() t = str(row.TitleText:GetText()) end)
      local ra = addr(row)
      if not t then
        unread = unread + 1
      elseif hide[t] then
        local v = nil
        pcall(function() v = row:GetVisibility() end)
        if v ~= 1 then
          if ra and hidden_rows[ra] == nil then hidden_rows[ra] = v or 0 end
          pcall(function() row:SetVisibility(1) end)   -- ESlateVisibility.Collapsed
        end
        collapsed = collapsed + 1
      else
        if ra and hidden_rows[ra] ~= nil then
          local before = hidden_rows[ra]
          hidden_rows[ra] = nil
          pcall(function() row:SetVisibility(before) end)
        end
        shown = shown + 1
      end
    end
  end
  local key = string.format("%s|%s|%d|%d|%d", tostring(title), tostring(is_cab), shown, collapsed, unread)
  if key ~= last_menu then
    last_menu = key
    DCT.log("parts filter: menu '%s' (%s, %s): %d rows shown, %d hidden, %d without title", tostring(title),
      is_cab and "cabinet" or "other rack", open_rack and "rack from the menu call" or "rack from the title", shown, collapsed, unread)
  end
end

-- The aim card (crosshair card) offers "U ↑ $2,500" at the cabinet's sockets: they belong to the core, a network switch
-- of size 1, and U would raise its size (DCTCableSettings.SplitterUpgradeCosts; Marvin's picture 7.webp). Nothing in a
-- definition switches that off, and size 4 (no further upgrade) would change the cabinet's rack capacity. So the U hint
-- is collapsed while the card shows the cabinet, and shown again for anything else; the U hook refuses the upgrade.
local UPGRADE_ACTION = 19                -- EDCTInputAction.Upgrade (header dump)
-- Whether the card shows the cabinet: the player's focused actor (the cabinet or its core), not the card's text (an old
-- storage array in a save was named "Fiber Cabinet (power)").
local hidden_places = {}                 -- place address -> its visibility before
local function aims_at_cabinet()
  local fa = nil
  pcall(function() fa = DCT.player().Pawn.Interaction:GetFocusedActor() end)
  if not valid(fa) then return false end
  if CAB_ADDRS[addr(fa) or 0] then return true end
  return cabinet_of_core(fa) ~= nil
end
-- The place of a hint in the card's action row: the hint's ancestor that is a direct child of ActionBox. It holds the
-- hint and its price ("U ↑ $2,500": collapsing only the hint left "$2,500", measured 16.12.2026).
local function hint_place(card, h)
  local p = h
  for _ = 1, 6 do
    local par = nil
    pcall(function() par = p:GetParent() end)
    if not valid(par) then return h end
    if same(par, card.ActionBox) then return p end
    p = par
  end
  return h
end
local last_card = nil
local function filter_aim_card()
  local card = nil
  pcall(function() card = DCT.player():GetHUD().HUDWidget.AimCard end)
  if not valid(card) then return end
  local ours = aims_at_cabinet()
  local hints, n = nil, 0
  pcall(function() hints = card.ActionHints; n = len(hints) end)
  local hid = 0
  for i = 1, n do
    local h = at(hints, i)
    local act = nil
    pcall(function() act = h.Action end)
    if act == UPGRADE_ACTION and valid(h) then
      local place = hint_place(card, h)
      local pa = addr(place)
      if ours and pa then
        local v = nil
        pcall(function() v = place:GetVisibility() end)
        if v ~= 1 then
          if hidden_places[pa] == nil then hidden_places[pa] = v or 0 end
          pcall(function() place:SetVisibility(1) end)   -- ESlateVisibility.Collapsed
        end
        hid = hid + 1
      end
    end
  end
  if not ours then
    for pa, before in pairs(hidden_places) do
      for i = 1, n do
        local h = at(hints, i)
        local place = valid(h) and hint_place(card, h) or nil
        if place and addr(place) == pa then pcall(function() place:SetVisibility(before) end) end
      end
    end
    hidden_places = {}
  end
  local key = tostring(ours) .. "|" .. hid
  if ours and key ~= last_card then DCT.log("aim card shows the cabinet: upgrade place hidden (%d)", hid) end
  last_card = key
end


-- Slots of a storage array: [1] controller, [2] power supply, [3..8] bays 1-6.
local function slot_name(i)
  if i == 1 then return "Slot_Controller" elseif i == 2 then return "Slot_PSU" end
  return string.format("Bay_%02d", i - 2)
end

-- Second guard: the wrong part's actor (the build manager records each part with its slot as snap point, measured
-- 15.12.2026) is removed through the builder like a player's removal. At most every 30 s per slot.
local eject_tries = {}
local function eject(rack, i, id, text_key)
  local key = string.format("%s|%d|%s", tostring(addr(rack)), i, id)
  local now = os.time()
  if eject_tries[key] and now - eject_tries[key] < 30 then return end
  eject_tries[key] = now
  local sp = slot_point(rack, slot_name(i))
  local bm = DCT.find("BaquBuildManager")
  if not (valid(sp) and valid(bm)) then return end
  local spa = addr(sp)
  local actor, list = nil, nil
  pcall(function() list = bm.Placed end)
  for k = 1, len(list) do
    local a = nil
    pcall(function() if addr(list[k].SnapPoint) == spa then a = list[k].Actor end end)
    if valid(a) then actor = a end
  end
  local rname = shown_name(rack) or "?"
  if not actor then
    DCT.warn("parts filter: %s in %s of %s: no part object found, stays", id, slot_name(i), tostring(rname))
    return
  end
  local gs = DCT.game_state()
  local m0 = nil
  pcall(function() m0 = gs.CompanyMoney end)
  local b = nil
  pcall(function() b = DCT.player().Builder end)
  local ok, e = false, "no builder"
  if valid(b) then ok, e = pcall(function() b:ServerRequestRemove(actor) end) end
  local m1 = nil
  pcall(function() m1 = gs.CompanyMoney end)
  local cat = find(PATH.hw)
  local row = cat and catalog_row(cat.Parts, id) or nil
  local pname = (row and str(row.ShortName)) or id
  local left = slot_id(rack, i)
  DCT.log("parts filter: %s in %s of %s: removal %s %s, slot now %s, money %s -> %s", id, slot_name(i), tostring(rname),
    tostring(ok), ok and "" or tostring(e), tostring(left), tostring(m0), tostring(m1))
  if ok and left ~= id then toast(string.format(T()[text_key], tostring(rname), tostring(pname))) end
end

-- A wrong part in a cabinet (any drive but a port module, any controller but an uplink module, an uplink module in a
-- bay) or one of our modules in a normal storage array: taken out again.
local ARRAY_CLASSES = { "DCTStorageRackS1", "DCTStorageRackS2" }
local function check_parts(cab_list)
  local mine = {}
  for _, cab in ipairs(cab_list) do
    mine[addr(cab) or 0] = true
    for i = 1, SLOT_COUNT do
      local id = slot_id(cab, i)
      if id and i ~= 2 and is_drive_or_ctrl(id) and not is_our_part(id) then eject(cab, i, id, "eject_cab")
      elseif id and i >= SLOT_BAY1 and id:sub(1, #UPLINK_PREFIX) == UPLINK_PREFIX then eject(cab, i, id, "eject_cab") end
    end
  end
  local seen = {}
  for _, c in ipairs(ARRAY_CLASSES) do
    for _, r in ipairs(DCT.find_all(c) or {}) do
      local a = addr(r)
      if a and not seen[a] and not mine[a] then
        seen[a] = true
        local n = 0
        pcall(function() n = len(r.Slots) end)
        for i = 1, n do
          local id = slot_id(r, i)
          if is_our_part(id) then eject(r, i, id, "eject_rack") end
        end
      end
    end
  end
end

-- Moving the cabinet (G): the game moves the cabinet with its parts and cables, but the core is an object of its own.
-- The game moves a distributor through BaquBuilderComponent:ServerRequestMove; after moving it, the build system calls
-- the moved object's IBaquBuildable:OnBuildMoved, where a distributor lays its cables again (with the game's length
-- check: glasfaser-1.0 measured with a Switch 12 copy, the rack cables followed, the uplink stayed at 50 cm and was
-- dropped at 1.4 m to a place without a cable path, as at a normal Switch 12). So the mod gives the core the same move:
-- the same server call for the core to the cabinet's new place. Only for that call the core's own definition (a copy
-- that only cores use) is relaxed: movable, free placement, no snap point, no overlap, ground, zone or distance check, no
-- validators (the cabinet stands right there, and the player may be far away). If the game refuses anyway, the mod
-- moves the core itself and calls OnBuildMoved on it, so the core still lays its cables the game's way.
local PLACE_RELAX = { { "bAllowFree", true }, { "bRequireSnapPoint", false }, { "bCheckOverlap", false },
  { "bRequireGround", false }, { "bIgnoreZones", true }, { "MaxBuildDistanceOverride", 10000000 } }
local function relax_core_def(d)
  local saved = { place = {}, validators = {} }
  pcall(function() saved.movable = d.bMovable; d.bMovable = true end)
  for _, f in ipairs(PLACE_RELAX) do
    pcall(function() saved.place[f[1]] = d.Placement[f[1]]; d.Placement[f[1]] = f[2] end)
  end
  local vl = nil
  pcall(function() vl = d.Validators end)
  for i = 1, len(vl) do
    local v = at(vl, i)
    if v ~= nil then saved.validators[#saved.validators + 1] = v end
  end
  pcall(function() vl:Empty() end)
  return saved
end
local function restore_core_def(d, saved)
  pcall(function() d.bMovable = saved.movable end)
  for k, v in pairs(saved.place) do pcall(function() d.Placement[k] = v end) end
  local vl = nil
  pcall(function() vl = d.Validators end)
  for i, v in ipairs(saved.validators) do pcall(function() vl[i] = v end) end
end

local follow_tries = {}
local function follow_cabinet(cab, core)
  local l = loc(cab)
  if not l then return false end
  local yaw = yaw_of(cab)
  local key = tostring(addr(cab))
  local now = os.clock()
  if follow_tries[key] and now - follow_tries[key] < 5 then return false end
  follow_tries[key] = now
  local from = loc(core)
  local d = core_def()
  local pc = DCT.player()
  local b = nil
  pcall(function() b = pc.Builder end)
  local gs = DCT.game_state()
  local m0, m1 = nil, nil
  pcall(function() m0 = gs.CompanyMoney end)
  local ok, e, way = false, "no builder or core definition", "game"
  if valid(b) and d then
    local saved = relax_core_def(d)
    moving_core = true
    ok, e = pcall(function() b:ServerRequestMove(core, transform(l, yaw), 0, nil) end)
    moving_core = false
    restore_core_def(d, saved)
  end
  local there = close(loc(core), l, 2)
  local okM, eM = nil, nil
  if not there then
    way = "mod"
    pcall(function() core:K2_SetActorLocationAndRotation(l, { Pitch = 0, Yaw = yaw, Roll = 0 }, false, {}, true) end)
    local bm = DCT.find("BaquBuildManager")
    local list = nil
    pcall(function() list = bm.Placed end)
    for i = 1, len(list) do
      pcall(function() if same(list[i].Actor, core) then list[i].Transform = transform(l, yaw) end end)
    end
    local req = { Definition = d, Transform = transform(l, yaw), Mode = 0, SnapPoint = nil, Builder = pc, Source = nil,
      SourceData = 0, MoveTarget = core }
    okM, eM = pcall(function() core:OnBuildMoved(req) end)
    there = close(loc(core), l, 2)
  end
  pcall(function() m1 = gs.CompanyMoney end)
  DCT.log("%s moved %s -> %s: core moved after it (%s way; game move %s %s%s), at the cabinet %s, money %s -> %s",
    tostring(str(cab.RackName)), from and key_of(from) or "?", key_of(l), way, tostring(ok), ok and "" or tostring(e),
    way == "mod" and string.format("; OnBuildMoved %s %s", tostring(okM), okM and "" or tostring(eM)) or "",
    tostring(there), tostring(m0), tostring(m1))
  if there then
    hide_core_parts(core)
    place_core_ports(cab, core)
    cab_state(cab).sig = nil
    pcall(function() core:SetActorHiddenInGame(false) end)
  end
  return there
end

-- A core without a cabinet at its place and without a cabinet it belongs to (an empty cabinet was sold, or a cabinet
-- was moved with an older version):
-- its cables are released (whatever hung on it has no network, like after removing a switch), it is taken off the
-- build manager's list and removed. Cores are recognised by their definition or their 97 outputs (a Switch 12 has 13).
local function clean_orphans(list, quiet)
  local bm = DCT.find("BaquBuildManager")
  if not valid(bm) then return end
  local d = core_def()
  local paired = {}
  for _, c in ipairs(list) do
    local st = cab_state(c)
    if st.setup then paired[st.setup] = true end
  end
  local placed, orphans = nil, {}
  pcall(function() placed = bm.Placed end)
  for i = 1, len(placed) do
    local a, def = nil, nil
    pcall(function() a = placed[i].Actor; def = placed[i].Definition end)
    if valid(a) then
      local ours = d ~= nil and same(def, d)
      if not ours then
        local isa = false
        local cls = sw12_class()
        pcall(function() isa = cls ~= nil and a:IsA(cls) end)
        ours = isa and DCT.ports.count(a) == OUTPUTS
      end
      local l = ours and loc(a) or nil
      if l and not cabinet_at(l, list) and not paired[addr(a) or 0] then orphans[#orphans + 1] = a end
    end
  end
  for _, core in ipairs(orphans) do
    local l = loc(core)
    local freed = 0
    for _, group in ipairs({ RACK_CLASSES, NET_CLASSES }) do
      for _, c in ipairs(group) do
        for _, o in ipairs(DCT.find_all(c) or {}) do
          if not same(o, core) then
            local hit = false
            pcall(function() hit = same(o.DataSource, core) end)
            if hit then
              pcall(function() o.DataSource = nil end)
              pcall(function() clear_points(o.DataCablePoints) end)
              pcall(function() o:OnRep_Sources() end)
              freed = freed + 1
            end
            hit = false
            pcall(function() hit = same(o.InputSource, core) end)
            if hit then
              pcall(function() o.InputSource = nil end)
              pcall(function() clear_points(o.InputCablePoints) end)
              pcall(function() o:OnRep_Input() end)
              freed = freed + 1
            end
          end
        end
      end
    end
    pcall(function() core.InputSource = nil end)
    pcall(function() clear_points(core.InputCablePoints) end)
    pcall(function() core:OnRep_Input() end)
    local n0 = len(bm.Placed)
    pcall(function() bm:HandlePlacedActorDestroyed(core) end)
    pcall(function() core:K2_DestroyActor() end)
    local n1 = len(bm.Placed)
    local known = quiet and quiet[addr(core) or 0]
    DCT.log("core without a cabinet at %s removed%s: %d cables released, placed %d -> %d", key_of(l),
      known and " (its cabinet was sold or removed just now)" or "", freed, n0, n1)
    if not known then toast(T().orphan) end
  end
end

-- Unplugging at the cabinet's network socket with the real keys: in single player the game does not route the player's
-- E through Server_Interact / Server_BeginHold (no call seen with real keys, 16.12.2026), so the hooks above cannot move
-- the uplink first, and the game hands the player the cabinet's internal cable (hidden output 97). Then the mod swaps it
-- for the real uplink: the core lets go of its input, and the player holds the uplink from its source (same outlet, same
-- cable path), exactly what the game gives when a cable is taken at a rack's socket (measured at a storage array: hand =
-- source outlet + its cable points, the rack's socket free). The cabinet and everything behind it then have no network.
-- The host does this for every player (it has a controller and a pawn for each): what a guest carries is decided there too.
local take_uplink_in_hand
do   -- a block of its own: Lua allows 200 local names per file, and this one is close to it
local function take_uplink_from_hand(pawn)
  local src, outlet = nil, nil
  pcall(function() src = pawn.CarriedCableSource; outlet = pawn.CarriedOutlet end)
  if not valid(src) or outlet ~= INTERNAL - 1 then return end
  local cab = cabinet_of_core(src)
  if not cab then return end
  local core = src
  local up, upout, pts = nil, nil, {}
  pcall(function() up = core.InputSource; upout = core.InputOutlet; pts = read_points(core.InputCablePoints) end)
  if not valid(up) then
    pcall(function() pawn:ServerDropCarriedCable() end)
    DCT.warn("the player held the cabinet's internal cable (output %d) without an uplink in the core: dropped", INTERNAL)
    return
  end
  pcall(function() core.InputSource = nil end)
  pcall(function() clear_points(core.InputCablePoints) end)
  pcall(function() core:OnRep_Input() end)
  local okS = pcall(function() pawn.CarriedCableSource = up; pawn.CarriedOutlet = upout end)
  local okP = false
  pcall(function() okP = write_points(pawn.CarriedCablePoints, pts) end)
  pcall(function() pawn:OnRep_CarriedCableSource(core) end)
  local s = cab_state(cab)
  s.hold, s.good, s.bad = 6, 0, 0
  set_route(cab, true)
  local now = nil
  pcall(function() now = pawn.CarriedCableSource end)
  DCT.log("%s: the player took the cable at the network socket -> holds the uplink (%s output %s, %d points%s)%s",
    tostring(str(cab.RackName)), nm(up), tostring(upout), #pts, okP and "" or ", points NOT copied",
    (okS and same(now, up)) and "" or " FAILED")
end

take_uplink_in_hand = function()
  for _, pc in ipairs(DCT.find_all("DCTPlayerController") or {}) do
    local pawn = nil
    pcall(function() pawn = pc.Pawn end)
    if valid(pawn) then take_uplink_from_hand(pawn) end
  end
end
end

local function registered(a)
  local bm = DCT.find("BaquBuildManager")
  local ok, r = pcall(function() return bm:IsRegistered(a) end)
  return not ok or r ~= false
end

-- Capacity class of the core from the uplink module (UPLINK_CLASS). The class is the core's own SplitterClass, saved
-- with it; the number of racks per class comes from the game's table (PowerStripPlus may change it, see the README).
local function set_capacity(cab, core, ctrl)
  local want = UPLINK_CLASS[ctrl or ""]
  if not want then return end
  local cur = nil
  pcall(function() cur = core.SplitterClass end)
  if cur == want then return end
  pcall(function() core.SplitterClass = want end)
  pcall(function() core:OnRep_SplitterClass() end)
  local now = nil
  pcall(function() now = core.SplitterClass end)
  DCT.log("%s: %s -> capacity class %s -> %s%s", tostring(str(cab.RackName)), tostring(ctrl), tostring(cur), tostring(now),
    now == want and "" or " FAILED")
end

-- Removal switch ("remove_all" in config.json, the launcher's settings window): while it is on, every cabinet of every
-- save that loads, and every cabinet built, is sold with its contents the way the game sells a full rack
-- (ServerSellRackWithContents with the number of part objects: 100 % back, measured 15.12.2026), and its core is removed
-- with it (its cables unplugged, paid 0). Each cabinet is sold once (after the sale it shrinks for a while and is still
-- found, measured 15.12.2026).
local sold = {}                           -- cabinet address -> true (this world)
local removed_n, removed_money = 0, 0
local function remove_cabinets(list)
  local pc = DCT.player()
  local gs = DCT.game_state()
  local done = 0
  for _, cab in ipairs(list) do
    local a = addr(cab)
    if a and not sold[a] and registered(cab) then
      sold[a] = true
      local n = #part_actors(cab)
      local name = shown_name(cab) or "?"
      local m0, m1 = nil, nil
      pcall(function() m0 = gs.CompanyMoney end)
      local ok, e = false, "no player"
      if valid(pc) then ok, e = pcall(function() pc:ServerSellRackWithContents(cab, n) end) end
      pcall(function() m1 = gs.CompanyMoney end)
      local gone = not registered(cab)
      DCT.log("removal switch: %s with %d parts sold: call %s %s, gone %s, money %s -> %s", tostring(name), n, tostring(ok),
        ok and "" or tostring(e), tostring(gone), tostring(m0), tostring(m1))
      if gone then
        done = done + 1
        removed_n = removed_n + 1
        if type(m0) == "number" and type(m1) == "number" then removed_money = removed_money + (m1 - m0) end
      else
        toast(string.format(T().remove_failed, tostring(name)))
      end
    end
  end
  return done
end

local function money_text(v)
  local s = string.format("%.0f", v or 0)
  local sep = lang_code == "de" and "." or ","
  local out = s:reverse():gsub("(%d%d%d)", "%1" .. sep):reverse()
  return (out:gsub("^%" .. sep, ""))
end

-- Self-check in the log, once per world (a few seconds after "ready"): definitions, parts, unlock rows, settings, the
-- capacity table, every cabinet with its core, sockets, uplink and capacity class. "self-check: OK" or the problems.
local hook_errors = {}
local function self_check()
  local probs, lines = {}, {}
  local function note(fmt, ...) lines[#lines + 1] = string.format(fmt, ...) end
  local function bad(fmt, ...) probs[#probs + 1] = string.format(fmt, ...) end
  note("version %s, lang %s, remove_all %s", VERSION, tostring(lang_code), tostring(CFG.remove_all))
  if not valid(DCT.buildable(CAB_ID)) then bad("cabinet build definition missing") end
  if not core_def_path then bad("core definition not made (cores use the Switch 12's)") end
  for k, v in pairs(hook_errors) do bad("hook %s not set (%s)", k, v) end
  local cat, prog, ksl = find(PATH.hw), find(PROGRESSION), find(PATH.ksl)
  for _, id in ipairs(PART_ORDER) do
    local row = cat and catalog_row(cat.Parts, id) or nil
    if not row then
      bad("part %s missing in the hardware catalog", id)
    else
      local price, w, tier, lvl = nil, nil, nil, nil
      pcall(function() price = row.Price; w = row.PowerWatts; tier = row.Tier end)
      local pdef = nil
      pcall(function() pdef = row.BuildDefinition end)
      if prog and ksl and valid(pdef) then
        local i = unlock_index(ksl, prog.BuildableUnlocks, pdef)
        if i then pcall(function() lvl = prog.BuildableUnlocks[i].Level end) end
      end
      note("part %s: price %s, %s W, tier %s, level %s", id, tostring(price), tostring(w), tostring(tier), tostring(lvl))
      if lvl ~= PART_UNLOCK[id] then bad("part %s unlock level %s, expected %d", id, tostring(lvl), PART_UNLOCK[id]) end
    end
  end
  local cs = DCT.settings and DCT.settings("DCTCableSettings") or nil
  local sizes = {}
  pcall(function() for i = 1, math.min(len(cs.SplitterSizes), 4) do sizes[#sizes + 1] = string.format("%g", cs.SplitterSizes[i]) end end)
  note("capacity table (racks per class 1-4): %s%s", table.concat(sizes, " / "),
    DCT.is_loaded and DCT.is_loaded("PowerStripPlus") and " (set by PowerStripPlus)" or "")
  local switches = DCT.find_all("DCTNetworkSwitch12") or {}
  local list = cabinets()
  note("%d cabinets", #list)
  for _, cab in ipairs(list) do
    local name = tostring(shown_name(cab))
    local l = loc(cab)
    local core = l and core_at(l, switches) or nil
    if not core then
      bad("%s: no core", name)
    else
      local outs = DCT.ports.count(core)
      if outs ~= OUTPUTS then bad("%s: core has %s outputs, expected %d", name, tostring(outs), OUTPUTS) end
      local want, shown = 0, 0
      for bay = 1, BAYS do want = want + bay_ports(cab, bay) end
      local op = nil
      pcall(function() op = core.OutletPorts end)
      for i = 1, INTERNAL - 1 do
        local v = false
        pcall(function() v = at(op, i):IsVisible() end)
        if v then shown = shown + 1 end
      end
      if shown ~= want then bad("%s: %d sockets shown, modules have %d", name, shown, want) end
      local ctrl = slot_id(cab, SLOT_CTRL) or "-"
      local cls = nil
      pcall(function() cls = core.SplitterClass end)
      if UPLINK_CLASS[ctrl] and cls ~= UPLINK_CLASS[ctrl] then bad("%s: capacity class %s, %s wants %d", name, tostring(cls), ctrl, UPLINK_CLASS[ctrl]) end
      local ds, cin, st = nil, nil, nil
      pcall(function() ds = cab.DataSource; cin = core.InputSource; st = cab.Runtime.Status end)
      local up = (valid(cin) and "uplink in the core") or ((valid(ds) and not same(ds, core)) and "uplink in the cabinet's socket") or "no uplink"
      local rt = nil
      pcall(function() rt = string.format("racks behind %d, held back %d", core.Runtime.RacksBehind, core.Runtime.HeldBackRacks) end)
      note("%s: status %s, %s, modules %s / %s, %d sockets, class %s, %s", name, ST[st] or tostring(st), up, ctrl,
        table.concat((function() local t = {} for b = 1, BAYS do t[b] = slot_id(cab, SLOT_BAY1 + b - 1) or "-" end return t end)(), ","),
        shown, tostring(cls), tostring(rt))
    end
  end
  for _, s in ipairs(lines) do DCT.log("self-check: %s", s) end
  if #probs == 0 then DCT.log("self-check: OK") else
    for _, p in ipairs(probs) do DCT.warn("self-check: %s", p) end
    DCT.warn("self-check: %d problem(s), see above", #probs)
  end
  return #probs
end

local prev_cabs = {}                      -- cabinet addresses of the last tick (a sold cabinet: core removed at once)
local checked_gen = nil
-- Co-op: DCT.has_authority() answers "yes" when the world is not known yet (e.g. while a guest joins), so the game
-- state is asked as well. Only a clear "no" stops the mod; an error counts as the host, as before.
is_host = function()
  if not DCT.has_authority() then return false end
  local gs = DCT.game_state()
  if not gs then return true end
  local ok, a = pcall(function() return gs:HasAuthority() end)
  return not (ok and a == false)
end

-- Once per world, when another player is in the game: the host is told what was not measured with guests.
local coop_told = false
local function coop_notice()
  if coop_told then return end
  local ok, n = pcall(function() return DCT.game_state().PlayerArray:GetArrayNum() end)
  if not (ok and type(n) == "number" and n > 1) then return end
  coop_told = true
  DCT.log("co-op: other players are in this game. They need this mod too (same version). Not measured with guests: how the cabinet looks to them and whether they can use its sockets. Parts that do not belong are taken out again by the host.")
  local de = CFG.lang == "de" or (CFG.lang ~= "en" and DCT.language() == "de")
  toast(de and "Glasfaser-Schrank: Mitspieler im Spiel. Sie brauchen die Mod auch (gleiche Version). Mit Mitspielern nicht getestet; falsche Teile wirft der Host wieder aus."
    or "Fiber Cabinet: other players in the game. They need the mod too (same version). Not tested with guests; parts that do not belong are taken out again by the host.")
end

local tick
do
local function remember_cabinets(list)
  local names, addrs = {}, {}
  for _, cab in ipairs(list) do
    local n = shown_name(cab)
    if type(n) == "string" and n ~= "" then names[n] = true end
    local a = addr(cab)
    if a then addrs[a] = true end
  end
  CAB_NAMES, CAB_ADDRS = names, addrs
end

local function bays_text(cab)
  local parts = {}
  for bay = 1, BAYS do parts[bay] = slot_id(cab, SLOT_BAY1 + bay - 1) or "-" end
  return table.concat(parts, ",")
end

-- Co-op guest: gives this PC's copy of every core the look the host's has (see 9. at the top). Reads the game's state,
-- never writes it: no spawning, linking, moving, unplugging, naming, no capacity class.
local function guest_tick()
  ticks = ticks + 1
  local list = cabinets()
  remember_cabinets(list)
  if #list == 0 then return end
  local switches = DCT.find_all("DCTNetworkSwitch12") or {}
  for _, cab in ipairs(list) do
    local s = cab_state(cab)
    local l = loc(cab)
    local core = l and core_at(l, switches) or nil
    if core then
      local new = s.setup ~= addr(core)
      if new or ticks % 10 == 0 then hide_core_parts(core) end
      if not new and ticks % 10 == 5 and ports_misplaced(cab, core) then s.sig = nil end
      local again = s.sig == nil
      apply_ports(cab, core, bays_text(cab), ticks % 20 == 0)
      if (new or again) and s.sig ~= nil then
        s.setup = addr(core)
        local n = relay_cables(core)
        once("guest" .. s.setup, "%s: co-op guest, sockets set on this PC, %d cables drawn again", tostring(str(cab.RackName)), n)
      end
      local ds = nil
      pcall(function() ds = cab.DataSource end)
      set_sockets(cab, core)
      set_route(cab, not same(ds, core))
    end
  end
end

tick = function()
  if not is_host() then guest_tick() return end
  ticks = ticks + 1
  if ready and ticks % 4 == 0 then coop_notice() end
  local list = cabinets()
  if ready and checked_gen ~= gen and ticks % 6 == 0 then
    checked_gen = gen
    local ok, e = pcall(self_check)
    if not ok then DCT.warn("self-check failed: %s", tostring(e)) end
  end
  if ready and CFG.remove_all == true and #list > 0 then
    local n = remove_cabinets(list)
    if n > 0 then
      toast(string.format(T().removed_all, removed_n, money_text(removed_money)))
      list = cabinets()
    end
  end
  -- a cabinet is gone (sold with X, removed): its core goes at once, not only in the 5 s round
  local gone, quiet = false, {}
  local now_cabs = {}
  for _, c in ipairs(list) do local a = addr(c); if a then now_cabs[a] = true end end
  for a in pairs(prev_cabs) do
    if not now_cabs[a] then
      gone = true
      if S[a] and S[a].setup then quiet[S[a].setup] = true end   -- its core: removed without the "plug in again" toast
    end
  end
  prev_cabs = now_cabs
  if ready and (gone or ticks % 10 == 3) then clean_orphans(list, quiet) end
  if #list == 0 then return end
  local switches = DCT.find_all("DCTNetworkSwitch12") or {}
  stop_core_pickup()
  take_uplink_in_hand()
  if ready then name_cabinets(list) end
  remember_cabinets(list)
  if ready and ticks % 4 == 0 then check_parts(list) end
  for _, cab in ipairs(list) do
    local s = cab_state(cab)
    local l = loc(cab)
    local core = l and core_at(l, switches) or nil
    -- the cabinet's own core is elsewhere: the cabinet was moved (G); move the core after it instead of making a new one
    local moved_from = nil
    if not core and s.setup then
      for _, sw in ipairs(switches) do if addr(sw) == s.setup then moved_from = sw end end
      if moved_from and ready and follow_cabinet(cab, moved_from) then core = moved_from; moved_from = nil end
    end
    if not core and ready and not moved_from then
      local made, why = spawn_core(cab)
      if made then
        DCT.log("%s: core spawned at %s (paid 0)", tostring(str(cab.RackName)), key_of(l))
        core = made
        setup_core(cab, core)
      else
        once("spawn" .. key_of(l), "WARN: core for the cabinet at %s not made: %s", key_of(l), tostring(why))
      end
    end
    if core then
      if s.setup ~= addr(core) then setup_core(cab, core) end
      if ticks % 10 == 0 and hide_core_parts(core) > 0 then DCT.log("%s: core parts were visible again, hidden", tostring(str(cab.RackName))) end
      if ticks % 10 == 5 and ports_misplaced(cab, core) then
        place_core_ports(cab, core)
        s.sig = nil
        DCT.log("%s: sockets had moved, set again, %d cables laid again", tostring(str(cab.RackName)), relay_cables(core))
      end
      -- ports
      apply_ports(cab, core, bays_text(cab), ticks % 20 == 0)
      local nslots = 0
      pcall(function() nslots = len(cab.Slots) end)
      if nslots ~= SLOT_COUNT then once("slots" .. tostring(addr(cab)), "WARN: cabinet has %d slots, expected %d", nslots, SLOT_COUNT) end
      -- power rule
      local ds, outlet, st, on = nil, nil, nil, true
      pcall(function() ds = cab.DataSource; outlet = cab.DataOutlet end)
      pcall(function() st = cab.Runtime.Status end)
      pcall(function() on = cab.bPoweredOn end)
      local ctrl = slot_id(cab, SLOT_CTRL) or ""
      local uplink_mod = ctrl:sub(1, #UPLINK_PREFIX) == UPLINK_PREFIX
      if ready then set_capacity(cab, core, ctrl) end
      -- Faults (plan F3, Marvin 16.12.2026: "so lassen"): the cabinet has the faults of a storage array, i.e. none (measured
      -- 16.12.2026: storage arrays have OutageFactor 0 and no network panel; with factor 100 and failures every 3 s none
      -- came in 60 s; port and uplink modules never fail). Should the game still report a network failure (status
      -- NetworkOutage), the cabinet counts as not running and the racks behind it are offline. One toast per failure.
      if ready and st == 7 and not s.outage then
        s.outage = true
        toast(string.format(T().outage, tostring(shown_name(cab))))
      elseif st ~= 7 then
        s.outage = nil
      end
      local cin = nil
      pcall(function() cin = core.InputSource end)
      local linked = same(ds, core) and outlet == INTERNAL - 1
      if s.hold > 0 then s.hold = s.hold - 1 end
      if not ready then
        -- loading or just loaded: wait (the status is not computed yet)
      elseif linked then
        -- the uplink is in the core; the cabinet gets its network from output 97
        s.good = 0
        if valid(cin) then
          local why = (on == false and "switched off") or (not uplink_mod and "no uplink module")
            or (type(st) == "number" and st <= 3 and (ST[st] or tostring(st)))
            or (st == 7 and "network failure") or nil
          s.bad = why and s.bad + 1 or 0
          if why and s.bad >= 2 and s.hold == 0 then cut(cab, core, why); s.bad = 0; s.hold = 4 end
        else
          s.bad = 0
          unlink(cab, "the uplink was taken off at its other end")
        end
      elseif not valid(ds) then
        -- no uplink: the cabinet's socket is free, like at a rack without a network cable
        s.bad, s.good = 0, 0
        if valid(cin) then link_internal(cab, core, "the core has an uplink") end
      elseif same(ds, core) then
        link_internal(cab, core, "wrong output")
      else
        -- the uplink is in the cabinet's own socket (plugged in by the player, or kept there by the power rule)
        s.bad = 0
        if valid(cin) then drop_core_input(cab, core); cin = nil end
        local good = on ~= false and uplink_mod and (st == 4 or st == 5)
        s.good = good and s.good + 1 or 0
        if s.good >= 2 and s.hold == 0 then restore(cab, core); s.good = 0; s.hold = 4 end
      end
      pcall(function() ds = cab.DataSource end)
      set_sockets(cab, core)
      set_route(cab, not same(ds, core))
      s.status = ST[st] or tostring(st)
    end
  end
end
end

-- Hooks ------------------------------------------------------------------------------------------------------------

DCT.on_begin_play(function(actor)
  local cls = sw12_class()
  if not cls then return end
  local isa = false
  pcall(function() isa = actor:IsA(cls) end)
  if not isa then return end
  local l = loc(actor)
  if not l then return end
  local cab = cabinet_at(l)
  if not cab then return end
  core_begin_play(cab, actor)
end)

-- G, X and U at a socket act on the socket's owner, the hidden core (measured 16.12.2026: the HUD offered them there).
-- The core definition already forbids removing and moving; these hooks are the second guard and stop U (an upgrade
-- of the core's size): they change the request before the game runs it, so the game refuses it.
local function arg(p)
  local ok, v = pcall(function() return p:get() end)
  return ok and v or nil
end
local function guard(fn_path, pre)
  local ok, err = pcall(DCT.hook, fn_path, pre)
  if not ok then
    hook_errors[fn_path:match("[^.]+$") or fn_path] = tostring(err)
    DCT.warn("hook %s not set: %s", fn_path, tostring(err))
  end
end
-- U: changing ExpectedTier did not stop it (measured 16.12.2026: upgraded for 2,500 $); changing the target to the
-- player's pawn did (measured: size, paid and money unchanged).
guard("/Script/AITycoon.DCTPlayerController:ServerUpgradeBuildable", function(self, target, tier)
  local t = arg(target)
  local cab = cabinet_of_core(t)
  if not cab and valid(t) and CAB_ADDRS[addr(t) or 0] then cab = t end   -- the cabinet itself (an array copy)
  if not cab then return end
  local pawn = nil
  pcall(function() pawn = DCT.player().Pawn end)
  local ok = valid(pawn) and pcall(function() target:set(pawn) end)
  DCT.log("%s: upgrade of the cabinet or its core refused (%s)", tostring(str(cab.RackName)), ok and "request changed" or "COULD NOT change the request")
end)
guard("/Script/BaquBuild.BaquBuilderComponent:ServerRequestRemove", function(self, target)
  local cab = cabinet_of_core(arg(target))
  if not cab then return end
  -- A cabinet with parts: the request goes to it, and the game refuses it with its own message ("empty the rack
  -- first"). An empty cabinet (only its uplink socket can be aimed at then) would be removed and leave the core
  -- behind, so the request goes to the player's pawn, which is no placed object: refused.
  local has_parts = false
  for i = 1, SLOT_COUNT do if slot_id(cab, i) then has_parts = true end end
  local to = cab
  if not has_parts then pcall(function() to = DCT.player().Pawn end) end
  local ok = valid(to) and pcall(function() target:set(to) end)
  DCT.log("%s: removing the hidden core was asked: request goes to the %s (%s)", tostring(str(cab.RackName)),
    has_parts and "cabinet, the game's rules for racks apply" or "player, refused", ok and "changed" or "COULD NOT change the request")
end)
guard("/Script/BaquBuild.BaquBuilderComponent:ServerRequestMove", function(self, target)
  if moving_core then return end                    -- the mod moves a core after its cabinet
  local t = arg(target)
  local cab = cabinet_of_core(t)                    -- the core alone is not moved by the player (G at a socket)
  if not cab then return end
  local pawn = nil
  pcall(function() pawn = DCT.player().Pawn end)
  local ok = valid(pawn) and pcall(function() target:set(pawn) end)
  DCT.log("%s: moving the hidden core alone was asked: refused (%s)", tostring(str(cab.RackName)), ok and "request changed" or "COULD NOT change the request")
end)

-- The player interacts with the cabinet (E, or holding E) while looking at its network socket and the uplink is in the
-- core: the uplink goes back into the cabinet's socket first, so the game acts on the real uplink cable (takes it,
-- swaps it), exactly as at a rack. If nothing changes, the tick moves it into the core again a few seconds later.
-- The game does not report where the player aims (ServerSetAimedCablePort only fired for scripted plugs, measured
-- 16.12.2026), so the view line is compared with the socket.
local function aims_at(point)
  local pc = DCT.player()
  local cam = nil
  pcall(function() cam = pc.PlayerCameraManager end)
  if not (valid(cam) and point) then return false end
  local o, r = nil, nil
  pcall(function() o = cam:GetCameraLocation(); r = cam:GetCameraRotation() end)
  if not (o and r) then return false end
  local p, y = math.rad(r.Pitch), math.rad(r.Yaw)
  local d = { math.cos(p) * math.cos(y), math.cos(p) * math.sin(y), math.sin(p) }
  local v = { point.X - o.X, point.Y - o.Y, point.Z - o.Z }
  local t = v[1] * d[1] + v[2] * d[2] + v[3] * d[3]
  if t < 0 or t > 400 then return false end
  local cx, cy, cz = v[1] - d[1] * t, v[2] - d[2] * t, v[3] - d[3] * t
  return math.sqrt(cx * cx + cy * cy + cz * cz) <= AIM_NEAR
end

-- hold = true: holding E (unplug, "(hold)" in the game's prompt); false: pressing E, which only matters here while the
-- player carries a cable (plugging it in), so opening the rack menu from behind does not move the uplink.
local function before_interact(target, hold)
  local cab = arg(target)
  if not valid(cab) then return end
  if not hold then
    local src = nil
    pcall(function() src = DCT.player().Pawn.CarriedCableSource end)
    if not valid(src) then return end
  end
  local mine = false
  for _, c in ipairs(cabinets()) do if same(c, cab) then mine = true end end
  if not mine then return end
  local dp = nil
  pcall(function() dp = wloc(cab.DataPort) end)
  if not aims_at(dp) then return end
  local l = loc(cab)
  local core = l and core_at(l, DCT.find_all("DCTNetworkSwitch12") or {}) or nil
  if not core then return end
  local ds, outlet, cin = nil, nil, nil
  pcall(function() ds = cab.DataSource; outlet = cab.DataOutlet end)
  pcall(function() cin = core.InputSource end)
  if same(ds, core) and outlet == INTERNAL - 1 and valid(cin) then
    cut(cab, core, "player at the network socket")
    local s = cab_state(cab)
    s.hold, s.good = 6, 0
  end
end
-- Purchase view (the rack menu): the game's rack view camera hides "occluders" around the rack it shows
-- (ADCTRackViewCamera: OccluderSearchRadius, OccluderFrontMargin, UnhideDelay); to it the core is a foreign object, so
-- the sockets and boxes vanished while the menu was open (Marvin's picture 10.webp). While a cabinet's menu is open, its
-- core is shown again, whichever way it was hidden: the actor's hidden flag, the player's hidden actors list, or the
-- components' hidden-in-game flag (the mod itself only uses SetVisibility, so the core's inner parts stay hidden).
local view_fixes = 0
local function keep_core_in_view()
  if not open_rack or not CAB_ADDRS[open_rack] then return end
  local cab = nil
  for _, c in ipairs(cabinets()) do if addr(c) == open_rack then cab = c end end
  local l = cab and loc(cab) or nil
  local core = l and core_at(l, DCT.find_all("DCTNetworkSwitch12") or {}) or nil
  if not core then return end
  local how = {}
  local hidden = false
  pcall(function() hidden = core.bHidden end)
  if hidden == true then
    pcall(function() core:SetActorHiddenInGame(false) end)
    how[#how + 1] = "actor hidden"
  end
  local list = nil
  pcall(function() list = DCT.player().HiddenActors end)
  local n, found, keep = len(list), false, {}
  for i = 1, n do
    local a = at(list, i)
    if same(a, core) then found = true elseif valid(a) then keep[#keep + 1] = a end
  end
  if found then
    pcall(function() list:Empty() end)
    for i, a in ipairs(keep) do pcall(function() list[i] = a end) end
    how[#how + 1] = "player's hidden list"
  end
  local pcls = find("/Script/Engine.PrimitiveComponent")
  local comps = nil
  pcall(function() comps = core:K2_GetComponentsByClass(pcls) end)
  local shown = 0
  local shape = find("/Script/Engine.ShapeComponent")
  for i = 1, len(comps) do
    local c = at(comps, i)
    pcall(function() if type(c) == "userdata" and c.get then c = c:get() end end)
    -- never the shapes (the sockets' catch spheres): they are hidden in game by nature, and shown in game the engine
    -- draws them as red wire spheres (Marvin's picture 13.webp, 16.12.2026)
    local is_shape = false
    pcall(function() is_shape = shape ~= nil and c:IsA(shape) end)
    local hig = false
    pcall(function() hig = c.bHiddenInGame end)
    if hig == true and not is_shape then pcall(function() c:SetHiddenInGame(false, false) end); shown = shown + 1 end
  end
  if shown > 0 then how[#how + 1] = shown .. " parts hidden in game" end
  if #how > 0 then
    view_fixes = view_fixes + 1
    if view_fixes == 1 or view_fixes % 100 == 0 then
      DCT.log("rack menu of %s: the rack view had hidden the core (%s), shown again (%d times)", tostring(str(cab.RackName)),
        table.concat(how, ", "), view_fixes)
    end
  end
end

-- Moving with G: while the player holds the cabinet (the game hides it and shows a ghost), its core with sockets and
-- carrier boxes would stay visible at the old place (measured 16.12.2026 with real G). So the core is hidden while its
-- cabinet is held and shown again when the move ends (placed: the core follows, cancelled: it stays).
local held_core = nil                     -- address of the core hidden for a move
local function hide_core_while_held()
  local b, held = nil, nil
  pcall(function() b = DCT.player().Builder end)
  if valid(b) then pcall(function() held = b:GetHeldActor() end) end
  local want = nil
  if valid(held) and CAB_ADDRS[addr(held) or 0] then
    local s = S[addr(held)]
    want = s and s.setup or nil
  end
  if want == held_core then return end
  for _, sw in ipairs(DCT.find_all("DCTNetworkSwitch12") or {}) do
    local a = addr(sw)
    -- shown again only where its cabinet stands (cancelled move); after a placed move follow_cabinet shows it at the new place
    if a and a == held_core and a ~= want and cabinet_of_core(sw) then pcall(function() sw:SetActorHiddenInGame(false) end) end
    if a and a == want then pcall(function() sw:SetActorHiddenInGame(true) end) end
  end
  DCT.log("move: %s", want and "cabinet held, its core hidden" or "move ended, core shown again")
  held_core = want
end

-- Which rack's menu opens (the HUD's and the controller's calls; whichever the game routes through reflection).
local function menu_opened(rack)
  local r = arg(rack)
  open_rack = valid(r) and addr(r) or nil
end
local function menu_closed() open_rack = nil end

guard("/Script/AITycoon.DCTHUD:OpenRackService", function(self, rack) menu_opened(rack) end)
guard("/Script/AITycoon.DCTPlayerController:OpenRackService", function(self, rack) menu_opened(rack) end)
guard("/Script/AITycoon.DCTPlayerController:ClientOpenRackService", function(self, rack) menu_opened(rack) end)
guard("/Script/AITycoon.DCTHUD:CloseRackService", function() menu_closed() end)
guard("/Script/AITycoon.DCTPlayerController:CloseRackService", function() menu_closed() end)

-- Co-op: before_interact looks through the HOST's camera and carried cable, so it only acts when the interaction
-- comes from the host's own player. An unknown answer (nothing valid to compare) counts as the host, as before.
local function from_host(self)
  local comp = arg(self)
  local mine = nil
  pcall(function() mine = DCT.player().Pawn.Interaction end)
  if not (valid(comp) and valid(mine)) then return true end
  return same(comp, mine)
end
guard("/Script/InteractionSystem.InteractionComponent:Server_Interact", function(self, target)
  if from_host(self) then before_interact(target, false) end
end)
guard("/Script/InteractionSystem.InteractionComponent:Server_BeginHold", function(self, target)
  if from_host(self) then before_interact(target, true) end
end)

DCT.on("map_loaded", function()
  ready = false
  open_rack, hidden_rows, eject_tries, last_menu = nil, {}, {}, nil
  carrier_parts, hidden_places, last_card = nil, {}, nil
  sold, prev_cabs, removed_n, removed_money = {}, {}, 0, 0
  held_core = nil
  gen = gen + 1
  S = {}
end)

DCT.on("game_ready", function()
  ready = false
  coop_told = false
  gen = gen + 1
  S = {}
  sold, prev_cabs, removed_n, removed_money = {}, {}, 0, 0
  -- settings again at every load: the removal switch can be turned on in the launcher (or config.json) without a restart
  local okC, cfg = pcall(DCT.config, DEFAULTS)
  if okC and type(cfg) == "table" then
    if cfg.remove_all ~= CFG.remove_all then DCT.log("removal switch now %s", tostring(cfg.remove_all)) end
    CFG.remove_all = cfg.remove_all == true
  end
  local g = gen
  DCT.after(2000, function() if gen == g then ready = true end end)
  if not texts_done then
    local ok, done = pcall(apply_texts)
    texts_done = ok and done == true
  end
  pcall(core_def)
end)

-- The ModKit makes the cabinet and the parts in the main menu; the texts follow right after.
local tries = 0
-- The core definition must exist before a save with cores loads: it is made here as soon as the Switch 12's is loaded.
DCT.every(1000, function()
  pcall(core_def)
  if texts_done and core_def_path then return true end
  tries = tries + 1
  if not texts_done then
    local ok, done = pcall(apply_texts)
    if ok and done then texts_done = true end
    if not ok then DCT.warn("texts: %s", tostring(done)) end
  end
  if texts_done and core_def_path then return true end
  if tries >= 180 then
    DCT.warn("after 3 min: texts %s, core definition %s (see above)", texts_done and "set" or "NOT set (English)",
      core_def_path and "made" or "NOT made (cores use the Switch 12 definition)")
    return true
  end
end)

-- X on a socket: the game's key for removing (the default X; a key changed in the game's settings is not followed).
local okK, errK = pcall(DCT.key, "X", function() x_at_socket() end)
if not okK then hook_errors["key X"] = tostring(errK); DCT.warn("key X not bound: %s", tostring(errK)) end

DCT.every(150, function()
  local ok, err = pcall(filter_menu)
  if not ok then once("filter:" .. tostring(err), "WARN: parts filter: %s", tostring(err)) end
end)

DCT.every(50, function()
  local host = is_host()
  if host then
    local okT, errT = pcall(take_uplink_in_hand)
    if not okT then once("hand:" .. tostring(errT), "WARN: uplink in hand: %s", tostring(errT)) end
  end
  local ok, err = pcall(filter_aim_card)
  if not ok then once("card:" .. tostring(err), "WARN: aim card: %s", tostring(err)) end
  local okV, errV = pcall(keep_core_in_view)
  if not okV then once("view:" .. tostring(errV), "WARN: rack view: %s", tostring(errV)) end
  local okH, errH = pcall(hide_core_while_held)
  if not okH then once("held:" .. tostring(errH), "WARN: move: %s", tostring(errH)) end
  if host then
    local okP, errP = pcall(stop_core_pickup)
    if not okP then once("pick:" .. tostring(errP), "WARN: G at a socket: %s", tostring(errP)) end
  end
end)

DCT.every(TICK_MS, function()
  local ok, err = pcall(tick)
  if not ok then once("tick:" .. tostring(err), "WARN: tick: %s", tostring(err)) end
end)

-- For test probes: a read-only view (plain values).
DCT.export({
  version = VERSION,
  outputs = OUTPUTS,
  internal = INTERNAL,
  self_check = function() return self_check() end,
  x_at_socket = function() return x_at_socket() end,   -- for test probes: what X at a socket does (no key needed)
  state = function()
    local out = { ready = ready, ticks = ticks, lang = lang_code, texts = texts_done, remove_all = CFG.remove_all == true,
      removed = removed_n, removed_money = removed_money, cabinets = {} }
    for a, s in pairs(S) do
      out.cabinets[#out.cabinets + 1] = { addr = a, sig = s.sig, status = s.status, bad = s.bad, good = s.good, hold = s.hold,
        outage = s.outage == true }
    end
    return out
  end,
})

DCT.log("Fiber Cabinet %s loaded (rack copy %s, %d outputs per core, lang %s, removal switch %s)", VERSION, CAB_ID, OUTPUTS,
  tostring(CFG.lang), tostring(CFG.remove_all))
