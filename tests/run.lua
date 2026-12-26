-- Tests of the co-op logic. In the folder of this repository, with Lua 5.4:   lua tests/run.lua
local ROOT = (arg[0]:match("^(.*)[/\\]tests[/\\]") or ".")
local mock = assert(loadfile(ROOT .. "/tests/mock.lua"))()

local passed, failed = 0, 0
local function test(name, fn)
  local ok, e = xpcall(fn, debug.traceback)
  if ok then passed = passed + 1 else failed = failed + 1; print("FAILED  " .. name .. "\n  " .. tostring(e)) end
end
local function eq(got, want, what)
  if type(got) == "number" and type(want) == "number" and math.abs(got - want) < 0.01 then return end
  if got ~= want then error(string.format("%s: got %s, want %s", what or "value", tostring(got), tostring(want)), 2) end
end
local function entries(pc, mod)
  local out = {}
  for i = 1, #pc.marks do
    local s = pc.marks[i]:ToString()
    if s:find("^Mod_" .. mod .. "_Coop") then out[#out + 1] = s end
  end
  return out
end
local function read(path)
  local f = assert(io.open(ROOT .. "/" .. path, "rb"))
  local s = f:read("a")
  f:close()
  return s
end

-- coop.lua ------------------------------------------------------------------------------------------

test("coop.lua is the same in every mod", function()
  for _, d in ipairs({ "PowerStripPlus", "CableManagement", "FastFeet" }) do
    eq(read(d .. "/coop.lua") == read("BigUPS/coop.lua"), true, d)
  end
end)

local function coop_of(pc)
  pc.DCT = nil
  pc:load("BigUPS")
  return assert(loadfile(ROOT .. "/BigUPS/coop.lua", "t", setmetatable({ DCT = pc.DCT }, { __index = _G })))()
end

test("coop: single player writes nothing into the save", function()
  local h = mock.pc(true)
  local c = coop_of(h)
  h:world({ mock.name("XP_FirstRack") })
  eq(c.share({ 1, 2 }), false)
  eq(#h.marks, 1)
end)

test("coop: one entry, overwritten in place, other marks untouched", function()
  local h, g = mock.pc(true), mock.pc(false)
  local c, cg = coop_of(h), coop_of(g)
  h:world({ mock.name("XP_FirstRack") }, 2)
  g:world({})
  eq(cg.host_values(3), nil, "before the entry is there")
  eq(c.share({ 40, true, 0.4 }), true)
  h.marks[3] = mock.name("XP_Later")
  eq(c.share({ 80, false, 0.4 }), true)
  eq(#h.marks, 3)
  eq(h.marks[1]:ToString(), "XP_FirstRack")
  eq(h.marks[3]:ToString(), "XP_Later")
  mock.replicate(h, g)
  local v = cg.host_values(3)
  eq(v[1], 80) eq(v[2], 0) eq(v[3], 0.4)
  eq(cg.host_values(2), nil, "wrong number of values")
end)

test("coop: a guest never writes, even alone in its copy of the game", function()
  local g = mock.pc(false)
  local c = coop_of(g)
  g:world({}, 2)
  eq(c.share({ 1 }), false)
  eq(#g.marks, 0)
end)

test("coop: other versions and broken entries are ignored", function()
  for _, text in ipairs({ "Mod_BigUPS_Coop2_40_End", "Mod_BigUPS_Coop1_4x_End", "Mod_BigUPS_Coop1__End", "Mod_BigUPS_Coop1_40",
    "Mod_BigUPSPlus_Coop1_40_End" }) do
    local g = mock.pc(false)
    local c = coop_of(g)
    g:world({ mock.name(text) })
    eq(c.host_values(1), nil, text)
  end
end)

test("coop: an entry of another format is replaced by the host", function()
  local h = mock.pc(true)
  local c = coop_of(h)
  h:world({ mock.name("Mod_BigUPS_Coop9_1_End") })
  eq(c.share({ 7 }), true)
  eq(#h.marks, 1)
  eq(h.marks[1]:ToString(), "Mod_BigUPS_Coop1_7_End")
end)

-- Big UPS -------------------------------------------------------------------------------------------

local function ups(pc, large)
  return pc:add(mock.object(large and "DCTUpsLarge" or "DCTUps", { CapacityKW = large and 30 or 8, ChargeKW = large and 3 or 1,
    BackupSeconds = 90 }, { "DCTUps" }))
end

test("Big UPS: single player as before", function()
  local h = mock.pc(true):load("BigUPS")
  h:world({})
  local a, b = ups(h), ups(h, true)
  h:ready() h:run(6000)
  eq(a.CapacityKW, 40) eq(a.ChargeKW, 5) eq(b.CapacityKW, 150) eq(b.ChargeKW, 15)
  eq(#h.marks, 0)
end)

test("Big UPS: a guest shows the host's capacity, not its own, and never the charge power", function()
  local h, g = mock.pc(true):load("BigUPS", { ups_kw = 60 }), mock.pc(false):load("BigUPS", { ups_kw = 20 })
  h:world({}, 2) h:ready() h:run(4000)
  g:world({})
  local a = ups(g)
  g:ready() g:run(4000)
  eq(a.CapacityKW, 8, "without the host's settings")
  mock.replicate(h, g) g:run(4000)
  eq(a.CapacityKW, 60) eq(a.ChargeKW, 1)
  local later = ups(g, true)
  g:run(2000)
  eq(later.CapacityKW, 150, "built later")
end)

test("Big UPS: values from the host are limited", function()
  local g = mock.pc(false):load("BigUPS")
  g:world({ mock.name("Mod_BigUPS_Coop1_0_99999_End") })
  local a, b = ups(g), ups(g, true)
  g:ready() g:run(2000)
  eq(a.CapacityKW, 80) eq(b.CapacityKW, 30)
end)

-- Power Strip Plus ----------------------------------------------------------------------------------

local function strip(host, config)
  local pc = mock.pc(host)
  pc.settings.DCTCableSettings = { SplitterSizes = mock.array({ 20, 50, 200, 400 }) }
  return pc:load("PowerStripPlus", config), pc.settings.DCTCableSettings.SplitterSizes
end

test("Power Strip Plus: single player as before", function()
  local h, sizes = strip(true)
  eq(sizes[4], 1200, "main menu")
  h:world({}) h:ready() h:run(6000)
  eq(sizes[4], 1200) eq(#h.marks, 0)
end)

test("Power Strip Plus: guest uses the host's limits, and its own again afterwards", function()
  local h = strip(true, { tier4_kw = 2000, transformer_kw = 100 })
  h:world({}, 2) h:ready() h:run(4000)
  local g, sizes = strip(false, { tier4_kw = 800 })
  g:world({})
  local t = g:add(mock.object("DCTTransformer", { CapacityKW = 50 }))
  local sub = g:add(mock.object("DCTSubstation", { CapacityKW = 800 }, { "DCTTransformer" }))
  g:ready() g:run(3000)
  eq(sizes[4], 400, "without the host's settings: the game's value")
  mock.replicate(h, g) g:run(3000)
  eq(sizes[4], 2000) eq(t.CapacityKW, 100) eq(sub.CapacityKW, 800)
  g.host = true
  g:world({}) g:run(250)
  eq(sizes[4], 800, "own game before game ready")
  g:ready() g:run(4000)
  eq(sizes[4], 800, "own game")
end)

test("Power Strip Plus: inputs 6 to 10 on a guest", function()
  local g = strip(false)
  g:world({ mock.name("Mod_PowerStripPlus_Coop1_20_50_200_400_7_50_160_800_End") })
  local inlets = {}
  for i = 1, 6 do inlets[i] = g:add(mock.object("DCTCombinerInlet", { at = { X = 100, Y = 200, Z = 7 } })) end
  local comb = g:add(mock.object("DCTPowerCombiner", { at = { X = 100, Y = 200, Z = 0 }, yaw = 90, Inlets = mock.array(inlets) }))
  g:ready() g:run(2000)
  eq(inlets[5].at.X, 100, "the game's own input stays")
  eq(inlets[6].at.X, 162) eq(inlets[6].at.Y, 200) eq(inlets[6].at.Z, 7) eq(inlets[6].yaw, 0)
  eq(#comb.Inlets, 6, "a guest makes no inputs")
  comb.Inlets[7] = g:add(mock.object("DCTCombinerInlet", { at = { X = 100, Y = 200, Z = 7 } }))
  g:run(2000)
  eq(comb.Inlets[7].at.X, 38, "input 7 arrived later")
end)

-- Cable Management ----------------------------------------------------------------------------------

local SHELF = "/Game/DCT/Data/DA_Build_CableShelf.DA_Build_CableShelf"
local function cable(host, config)
  local pc = mock.pc(host)
  local s = { ShelfLaneWidth = 20, BundleGap = 0.4, WallShelfHeights = mock.array({ 94, 204 }), IsValid = function() return true end }
  pc.settings.DCTCableSettings = s
  pc.assets[SHELF] = { Placement = { bAllowStacking = false, bSupportsBuilding = false, bRequireGround = true } }
  return pc:load("CableManagement", config), s, pc.assets[SHELF].Placement
end

test("Cable Management: single player as before", function()
  local h, s, p = cable(true)
  h:world({}) h:ready() h:run(6000)
  eq(s.ShelfLaneWidth, 25) eq(s.BundleGap, 0) eq(p.bAllowStacking, true) eq(#s.WallShelfHeights, 3) eq(#h.marks, 0)
end)

test("Cable Management: guest follows the host, then its own settings again", function()
  local h = cable(true, { cable_values = { ShelfLaneWidth = 22, BundleGap = 0.2 } })
  h:world({}, 2) h:ready() h:run(3000)
  local g, s, p = cable(false)              -- no config.json: only the defaults
  g:world({}) g:ready() g:run(3000)
  eq(s.ShelfLaneWidth, 20) eq(p.bAllowStacking, false) eq(#s.WallShelfHeights, 2, "without the host's settings")
  mock.replicate(h, g) g:run(3000)
  eq(s.ShelfLaneWidth, 22) eq(s.BundleGap, 0.2) eq(p.bAllowStacking, true) eq(#s.WallShelfHeights, 3)
  h.config.stacking = false
  h:emit("data_reloaded") h:run(3000)
  mock.replicate(h, g) g:run(3000)
  eq(p.bAllowStacking, false, "host turned stacking off") eq(s.ShelfLaneWidth, 22)
  g.host = true
  g:world({}) g:ready() g:run(3000)
  eq(s.ShelfLaneWidth, 25, "own game") eq(p.bAllowStacking, true)
end)

test("Cable Management: a lane that crashed the game is not taken from the host", function()
  local g, s = cable(false)
  g:world({ mock.name("Mod_CableManagement_Coop1_1_40_0_1_9_1_End") }) g:ready()
  eq(s.ShelfLaneWidth, 25) eq(#s.WallShelfHeights, 3)
end)

-- Fast Feet -----------------------------------------------------------------------------------------

local function walker(pc, own, walk, sprint)
  local mv = mock.object("DCTCharacterMovementComponent", { MaxWalkSpeed = walk or 160, SprintSpeed = sprint or 400 })
  pc:add(mock.object("DCTCharacter", { IsLocallyControlled = function() return own end, CharacterMovement = mv }))
  return mv
end

test("Fast Feet: default leaves guests alone and writes nothing", function()
  local h = mock.pc(true):load("FastFeet")
  h:world({}, 2)
  local me, other = walker(h, true), walker(h, false)
  h:ready() h:run(3000)
  eq(me.MaxWalkSpeed, 240) eq(me.SprintSpeed, 600) eq(other.MaxWalkSpeed, 160) eq(#h.marks, 0)
end)

test("Fast Feet: coop_guests gives host and guest the same speed", function()
  local h, g = mock.pc(true):load("FastFeet", { coop_guests = true }), mock.pc(false):load("FastFeet", { speed_factor = 2 })
  h:world({}, 2)
  local copy = walker(h, false)
  walker(h, true)
  h:ready() h:run(2000)
  g:world({})
  local me, other = walker(g, true), walker(g, false)
  g:ready() g:run(2000)
  eq(me.MaxWalkSpeed, 160, "without the host's settings")
  mock.replicate(h, g) g:run(3000)
  eq(copy.MaxWalkSpeed, 240) eq(me.MaxWalkSpeed, 240) eq(me.SprintSpeed, 600) eq(other.MaxWalkSpeed, 160)
  g.keys.F8() g:run(1000)
  eq(me.MaxWalkSpeed, 240, "the guest's key does nothing")
  h.keys.F8() h:run(1000)
  mock.replicate(h, g) g:run(1000)
  eq(copy.MaxWalkSpeed, 160, "host switched off") eq(me.MaxWalkSpeed, 160) eq(me.SprintSpeed, 400)
  eq(#entries(h, "FastFeet"), 1)
end)

test("Fast Feet: a speed that already came from the host is not multiplied again", function()
  local g = mock.pc(false):load("FastFeet")
  g:world({ mock.name("Mod_FastFeet_Coop1_240_600_End") })
  local me = walker(g, true, 240, 600)
  g:ready() g:run(5000)
  eq(me.MaxWalkSpeed, 240) eq(me.SprintSpeed, 600)
end)

test("Fast Feet: coop_guests off again brings an old entry up to date", function()
  local h = mock.pc(true):load("FastFeet")
  h:world({ mock.name("Mod_FastFeet_Coop1_240_600_End") })
  walker(h, true)
  h:ready() h:run(1000)
  eq(h.marks[1]:ToString(), "Mod_FastFeet_Coop1_0_0_End")
end)

-- Auto Counteroffer ---------------------------------------------------------------------------------

local function staff(pc, on_answer)
  local worker = { ID = 7, Name = "Kim", Salary = 100 }
  local c = pc:add(mock.object("DCTStaffComponent", { Clock = 10, Employees = mock.array({ worker }),
    Poach = { EmployeeId = 7, Rival = "Rival", CounterSalary = 125, ExpiresAt = 100 } }))
  pc.answers = 0
  pc.DCT.player().ServerAnswerPoach = function() pc.answers = pc.answers + 1; on_answer(c, worker) end
  return c, worker
end
local function accept(c, worker) worker.Salary = 125; c.Poach = { EmployeeId = -1, Rival = "", CounterSalary = 0, ExpiresAt = 0 } end

test("Auto Counteroffer: the host answers once, a guest never", function()
  for _, host in ipairs({ true, false }) do
    local pc = mock.pc(host):load("AutoCounter")
    pc:world({}, 2)
    staff(pc, accept)
    pc:ready() pc:run(5000)
    eq(pc.answers, host and 1 or 0)
  end
end)

test("Auto Counteroffer: another player was faster", function()
  local pc = mock.pc(true):load("AutoCounter")
  pc:world({}, 2)
  staff(pc, function(c) c.Poach.EmployeeId = -1 end)
  pc:ready() pc:run(5000)
  eq(pc.answers, 1)
  eq(#pc.toasts, 1) eq(pc.toasts[1]:find("is closed", 1, true) ~= nil, true, "message")
end)

test("Auto Counteroffer: a result check does not reach into the next world", function()
  local pc = mock.pc(true):load("AutoCounter")
  pc:world({})
  staff(pc, function() end)
  pc:ready() pc:run(1000)
  eq(pc.answers, 1)
  pc:world({})
  staff(pc, accept)
  pc:run(3000)
  eq(pc.answers, 1, "one answer to the new world's offer") eq(#pc.toasts, 1)
end)

-- SLA Diagnose --------------------------------------------------------------------------------------

-- A cloud with one contract on one rack, and old events of the save.
local function sla(host)
  local pc = mock.pc(host):load("SlaDiagnose")
  local gs = pc:world({})
  local toasts = {}
  pc:add(mock.object("BaquSteamMPSubsystem", { PushNotification = function(_, t) toasts[#toasts + 1] = t end }))
  local slot = { bUp = true, Delivered = 1, DownSeconds = 0 }
  local contract = { Offer = { ID = 5, Sla = 0.95, DurationSeconds = 600 }, MeasuredSeconds = 10, UpSeconds = 10,
    Racks = mock.array({ slot }) }
  gs.Cloud = pc:add(mock.object("DCTCloudComponent", { Clock = 1, Contracts = mock.array({ contract }), Events = mock.array() }))
  pc:ready()
  return pc, gs.Cloud, slot, toasts
end
local function breach(id) return { ID = id, Kind = 4, OfferId = 5 } end

test("SLA Diagnose: a guest gets no toasts for events from before it joined", function()
  local pc, cloud, _, toasts = sla(false)
  pc:run(2000)                                    -- the event list has not arrived yet
  for i = 1, 5 do cloud.Events[i] = breach(i) end
  pc:run(5000)
  eq(#toasts, 0, "old events")
  for kind = 1, 9 do cloud.Events[5 + kind] = { ID = 5 + kind, Kind = kind, OfferId = 5 } end
  pc:run(12000)
  eq(#toasts > 0, true, "new events are shown")
  eq(pc:logged("WARN"), false, "warnings")
end)

test("SLA Diagnose: racks that have not arrived on a guest give no toast", function()
  local pc, _, slot, toasts = sla(false)
  pc:run(2000)
  slot.bUp, slot.Delivered = false, 0
  pc:run(3000)
  eq(#toasts, 0)
  slot.Rack = pc:add(mock.object("DCTRack", { GetRackName = function() return "Rack 01" end, RackMode = 0 }))
  slot.bUp, slot.Delivered = true, 1
  pc:run(2000)
  slot.bUp, slot.Delivered = false, 0
  pc:run(3000)
  eq(#toasts, 1, "a known rack that goes down")
  eq(pc:logged("WARN"), false, "warnings")
end)

-- Fiber Cabinet -------------------------------------------------------------------------------------

-- A cabinet with its core as the game sends them. writes: every field a mod sets on them.
local function fiber(host)
  local pc = mock.pc(host):load("GlasfaserSchrank")
  local gs = pc:world({}, 2)
  local writes, calls = {}, { spawned = 0, look = 0 }
  local function part(at)
    local p = mock.object("SceneComponent", { at = at or { X = 0, Y = 0, Z = 0 } })
    p.SetVisibility = function() calls.look = calls.look + 1 end
    p.SetHiddenInGame, p.SetCollisionEnabled = p.SetVisibility, function() end
    p.IsVisible = function() return true end
    p.CatchSphere = { SetCollisionEnabled = function() end, IsValid = function() return true end }
    return p
  end
  local ports = {}
  for i = 1, 97 do ports[i] = part() end
  local core = mock.object("DCTNetworkSwitch12", { at = { X = 500, Y = 0, Z = 0 }, OutletPorts = mock.array(ports),
    InputPort = part(), CapacityClass = 1, OnRep_Input = function() end, K2_GetComponentsByClass = function() return mock.array() end })
  pc:add(core)
  local cab = mock.object("DCTStorageRackS1", { at = { X = 500, Y = 0, Z = 0 }, RackName = mock.name("Fiber Cabinet 01"),
    CustomRackName = mock.name(""), DataPort = part(), DataRoute = part(), OnRep_Sources = function() end,
    Slots = mock.array(), K2_GetComponentsByClass = function() return mock.array() end })
  pc:add(cab)
  local wcab, wcore = mock.watch(cab, writes), mock.watch(core, writes)
  cab.DataSource = wcore
  for i, o in ipairs(pc.objects) do pc.objects[i] = o == cab and wcab or o == core and wcore or o end
  pc.placed = host and { wcab } or {}             -- a guest: the build manager may not list it
  pc.gs = gs
  return pc, writes, calls
end

test("Fiber Cabinet: a guest finds the cabinet by its name and changes no value of the game", function()
  local pc, writes, calls = fiber(false)
  pc:ready() pc:run(15000)
  eq(calls.look > 0, true, "looks are set")
  eq(table.concat(writes, " "), "", "fields written")
  for _, w in ipairs({ "WARN: tick", "WARN: rack view", "WARN: move", "WARN: aim card", "WARN: parts filter" }) do
    eq(pc:logged(w), false, table.concat(pc.log, "\n"))
  end
end)

-- Files ---------------------------------------------------------------------------------------------

local MODS = { AutoCounter = "main.lua", BigUPS = "main.lua", CableManagement = "logic.lua", FastFeet = "main.lua",
  GlasfaserSchrank = "main.lua", PowerStripPlus = "main.lua", SlaDiagnose = "diag.lua" }

test("version in the code = version in mod.json = README", function()
  for mod, file in pairs(MODS) do
    local v = read(mod .. "/mod.json"):match('"version":%s*"([%d%.]+)"')
    local code = read(mod .. "/" .. file)
    eq(code:match('VERSION = "([%d%.]+)"'), v, mod)
    eq(read("README.md"):find("(" .. mod .. "/)", 1, true) ~= nil, true, mod .. " in README.md")
    eq(read("CHANGELOG.md"):find(" " .. v, 1, true) ~= nil, true, mod .. " " .. v .. " in CHANGELOG.md")
  end
end)

print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
