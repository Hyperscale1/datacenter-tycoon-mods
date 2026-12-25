-- A small stand-in for the game and the DCT ModKit, only what the tests need. It checks the logic of the mods, not the
-- game: whether the game really sends a value to guests can only be seen in the game.
-- One mock.pc() is one PC: its own objects, its own copy of the mods, its own clock.

local mock = {}

-- Engine values -----------------------------------------------------------------------------------

-- In the game these are userdata, and some mods ask for that.
local lua_type, engine = type, setmetatable({}, { __mode = "k" })
function type(v) return engine[v] and "userdata" or lua_type(v) end

local FNameMT = {}
FNameMT.__index = { ToString = function(s) return s.text end, type = function() return "FName" end }
function mock.name(text)
  local n = setmetatable({ text = text }, FNameMT)
  engine[n] = true
  return n
end
FName = mock.name                       -- globals in UE4SS too
FText = function(s) return s end
StaticFindObject = function() return nil end
StaticConstructObject = function() error("not in the mock") end

-- A game array: 1-based, grows by one when [n + 1] is written, like UE4SS.
function mock.array(items)
  local data = { table.unpack(items or {}) }
  local methods = {
    type = function() return "TArray" end,
    GetArrayNum = function() return #data end,
    Empty = function() for i = #data, 1, -1 do data[i] = nil end end,
    ForEach = function(_, fn)
      for i = 1, #data do
        local e = { get = function() return data[i] end, type = function() return "RemoteUnrealParam" end }
        engine[e] = true
        fn(i, e)
      end
    end,
  }
  local a = setmetatable({}, {
    __index = function(_, k) if type(k) == "number" then return data[k] end return methods[k] end,
    __newindex = function(_, k, v)
      assert(type(k) == "number" and k >= 1 and k <= #data + 1, "write outside the array")
      data[k] = v
    end,
    __len = function() return #data end,
  })
  engine[a] = true
  return a
end

local address = 1000
-- fields: values of the object. class: e.g. "DCTUps" (with its parents in `parents`).
function mock.object(class, fields, parents)
  address = address + 1
  local id = address
  local o = fields or {}
  local isa = { [class] = true }
  for _, p in ipairs(parents or {}) do isa[p] = true end
  o.IsValid = function() return not o.gone end
  o.GetAddress = function() return id end
  o.GetFullName = function() return class .. " /Game/Map.Map:PersistentLevel." .. class .. "_" .. id end
  o.GetFName = function() return mock.name(class .. "_" .. id) end
  o.IsA = function(_, c) return isa[c.short] == true end
  o.HasAuthority = o.HasAuthority or function() return o.pc.host end
  o.type = function() return "UObject" end
  o.classes = isa
  engine[o] = true
  if o.at then
    o.K2_GetActorLocation = function() return { X = o.at.X, Y = o.at.Y, Z = o.at.Z } end
    o.K2_GetActorRotation = function() return { Pitch = 0, Yaw = o.yaw or 0, Roll = 0 } end
    o.K2_SetActorLocationAndRotation = function(_, l, r) o.at, o.yaw = l, r.Yaw end
  end
  return o
end

-- The same object, but every write to one of its fields is noted in `writes`.
function mock.watch(o, writes)
  local w = setmetatable({}, { __index = o, __newindex = function(_, k, v)
    if k ~= "pc" then writes[#writes + 1] = o:GetFName():ToString() .. "." .. tostring(k) end
    o[k] = v
  end })
  engine[w] = true
  return w
end

-- One PC --------------------------------------------------------------------------------------------

local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\]") or "."
mock.ROOT = ROOT

local function get_path(obj, path)
  local cur = obj
  for key in path:gmatch("[%w_]+") do cur = cur[tonumber(key) or key] end
  return cur
end
local function set_path(obj, path, value)
  local parent, last = path:match("^(.*)[%.%[]([%w_]+)%]?$")
  if not parent then obj[path] = value return end
  get_path(obj, parent)[tonumber(last) or last] = value
end

function mock.pc(host)
  local pc = { host = host, objects = {}, settings = {}, assets = {}, timers = {}, delayed = {}, spawn = {}, events = {},
    keys = {}, hooks = {}, toasts = {}, log = {}, now = 0 }

  function pc:add(o) o.pc = self; self.objects[#self.objects + 1] = o; return o end

  -- A new world: a game state with the marks list, and a controller for every player this PC knows.
  function pc:world(marks, players)
    self.objects = {}
    self.marks = mock.array(marks)
    local progression = { XPMarks = self.marks }
    self.gs = self:add(mock.object("DCTGameState", { GetProgression = function() return progression end,
      Progression = progression, CompanyMoney = 0 }))
    self.gs.PlayerArray = mock.array()
    for i = 1, players or 1 do
      self.gs.PlayerArray[i] = i
      if i == 1 or self.host then
        self:add(mock.object("DCTPlayerController", { IsLocalPlayerController = function() return i == 1 end,
          IsLocalController = function() return i == 1 end }))
      end
    end
    for _, fn in ipairs(self.spawn.DCTGameState or {}) do fn(self.gs) end
    return self.gs
  end
  function pc:join() self:add(mock.object("DCTPlayerController", { IsLocalPlayerController = function() return false end,
    IsLocalController = function() return false end })) end
  function pc:emit(name, ...) for _, fn in ipairs(self.events[name] or {}) do fn(...) end end
  function pc:ready() self:apply_tweaks(); self:emit("game_ready", self.gs) end

  local find_all
  -- Clock: runs timers in steps of 50 ms.
  function pc:run(ms)
    FindFirstOf, FindAllOf = function(c) return find_all(c)[1] end, find_all
    for _ = 1, ms / 50 do
      self.now = self.now + 50
      for _, t in ipairs(self.timers) do
        if not t.stopped and self.now % t.ms == 0 then t.stopped = t.fn() == true end
      end
      local due = self.delayed
      self.delayed = {}
      for _, d in ipairs(due) do if d.at <= self.now then d.fn() else self.delayed[#self.delayed + 1] = d end end
    end
  end

  -- Tweaks like the ModKit: originals back, then every entry again. The table of an entry is kept, not copied.
  pc.tweaks, pc.originals = {}, {}
  function pc:apply_tweaks()
    for _, o in ipairs(self.originals) do set_path(o[1], o[2], o[3]) end
    self.originals = {}
    if self.multiplayer ~= "any" and self.gs and not self.host then return end
    for _, e in ipairs(self.tweaks) do
      local obj = self.settings[e.target:match("^settings:(.+)$")]
      for path, v in pairs(e.set) do
        self.originals[#self.originals + 1] = { obj, path, get_path(obj, path) }
        set_path(obj, path, v)
      end
    end
  end

  find_all = function(class)
    local out = {}
    for _, o in ipairs(pc.objects) do if o.classes[class] and not o.gone then out[#out + 1] = o end end
    return out
  end

  -- Loads a mod folder of this repository. config: what config.json holds (nil: no such file).
  function pc:load(folder, config)
    local json = assert(io.open(ROOT .. "/" .. folder .. "/mod.json")):read("a")
    self.multiplayer = json:match('"multiplayer":%s*"([%w_]+)"')
    self.config = config or {}
    local DCT = { mod = { id = folder, dir = ROOT .. "/" .. folder }, find_all = find_all, get = get_path, set = set_path }
    function DCT.log(fmt, ...) self.log[#self.log + 1] = select("#", ...) > 0 and fmt:format(...) or fmt end
    function DCT.warn(fmt, ...) DCT.log("WARN: " .. fmt, ...) end
    function DCT.on(name, fn) self.events[name] = self.events[name] or {}; table.insert(self.events[name], fn) end
    function DCT.on_spawn(c, fn) self.spawn[c] = self.spawn[c] or {}; table.insert(self.spawn[c], fn) end
    function DCT.on_begin_play(fn) self.begin_play = fn; return true end
    function DCT.hook(path, pre, post) self.hooks[path] = pre or post; return 1 end
    function DCT.every(ms, fn) table.insert(self.timers, { ms = ms, fn = fn }) end
    function DCT.after(ms, fn) table.insert(self.delayed, { at = self.now + ms, fn = fn }) end
    function DCT.key(k, m, fn) self.keys[k] = fn or m end
    function DCT.find(c) return find_all(c)[1] end
    function DCT.game_state() return find_all("DCTGameState")[1] end
    function DCT.player() return find_all("DCTPlayerController")[1] end
    function DCT.world() return self.gs end
    function DCT.has_authority() return self.gs == nil or self.host end
    function DCT.settings(name) return self.settings[name] end
    function DCT.object(path)
      if self.assets[path] then return self.assets[path] end
      local short = path:match("^/Script/AITycoon%.([%w_]+)$")
      if short then return { short = short, IsValid = function() return true end } end
    end
    function DCT.value(v) return type(v) == "userdata" and getmetatable(v) == FNameMT and v:ToString() or v end
    function DCT.toast(text) self.toasts[#self.toasts + 1] = text end
    function DCT.language() return "en" end
    function DCT.tweak(e) table.insert(self.tweaks, e); DCT.after(200, function() self:apply_tweaks() end) end
    function DCT.reapply() DCT.after(200, function() self:apply_tweaks() end) end
    function DCT.placed() return self.placed or {} end
    function DCT.buildable() return nil end
    function DCT.export() end
    DCT.ports = { count = function(d) return #d.OutletPorts end,
      add = function(d, total) while #d.OutletPorts < total do d.OutletPorts[#d.OutletPorts + 1] = self.new_port() end end }
    function DCT.config(defaults)
      local c = {}
      for k, v in pairs(defaults or {}) do c[k] = v end
      for k, v in pairs(self.config) do c[k] = v end
      return c
    end
    self.DCT = DCT
    local env = setmetatable({ DCT = DCT }, { __index = _G })
    assert(loadfile(ROOT .. "/" .. folder .. "/main.lua", "t", env))()
    self:apply_tweaks()
    return self
  end

  function pc:logged(text)
    for _, l in ipairs(self.log) do if l:find(text, 1, true) then return true end end
    return false
  end
  return pc
end

-- What the game does: the host's marks arrive on a guest's PC.
function mock.replicate(host, guest)
  guest.marks:Empty()
  for i = 1, #host.marks do guest.marks[i] = host.marks[i] end
end

return mock
