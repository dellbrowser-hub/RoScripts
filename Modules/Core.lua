--[[
    RenCore Module Runtime  (Modules/Core.lua)
    UNC-S v1 — see Modules/README.md before editing anything here.

    Every script loads this file once through the standard bootstrap:

        local Ren = loadstring(game:HttpGet(
            "https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"
        ), "@RenCore/Core")()

    Then imports features:

        local ESP    = Ren.Import("Universal/ESP")
        local Aimbot = Ren.Import("Universal/Aimbot")

    Contract kept stable across every Api 1 release:
        Ren.Import, Ren.Session, Ren.Step, Ren.Input, Ren.UI, Ren.Maid, Ren.Signal,
        Ren.Module, Ren.Targets, Ren.IsVisible, Ren.WorldToScreen, Ren.Draw, ...
]]

local CORE_VERSION = "1.0.0"
local CORE_API = 1

local Env = (type(getgenv) == "function" and getgenv()) or shared or _G

-- One runtime per session. A newer Core version replaces the cached one;
-- scripts already running keep the instance they captured.
do
    local existing = rawget(Env, "RenCore")
    if type(existing) == "table" and existing.Version == CORE_VERSION and existing.Api == CORE_API then
        return existing
    end
end

local Ren = {
    Version = CORE_VERSION,
    Api = CORE_API,
    Repository = "https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main",
    LocalFolder = "RenCore/Modules", -- used only when getgenv().RenCoreDev == true
    Debug = false,
}
Ren.ModuleBase = Ren.Repository .. "/Modules/"

--==============================================================================
-- Services (cloneref when available)
--==============================================================================
local clone = (type(cloneref) == "function" and cloneref) or function(x) return x end
Ren.Services = setmetatable({}, {
    __index = function(self, name)
        local service = clone(game:GetService(name))
        rawset(self, name, service)
        return service
    end,
})
local Services = Ren.Services
local Players = Services.Players
local RunService = Services.RunService
local UserInputService = Services.UserInputService
local HttpService = Services.HttpService

Ren.LocalPlayer = Players.LocalPlayer
Ren.IsMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

function Ren.Camera()
    return workspace.CurrentCamera
end

local function log(kind, ...)
    local fn = kind == "warn" and warn or print
    fn("[RenCore]", ...)
end
Ren.Log = function(...) if Ren.Debug then log("print", ...) end end
Ren.Warn = function(...) log("warn", ...) end

--==============================================================================
-- Http / compile
--==============================================================================
local function resolveCompiler()
    if type(loadstring) == "function" then return loadstring end
    if type(load) == "function" then return load end
    return nil
end

function Ren.HttpGet(url)
    local ok, body = pcall(function() return game:HttpGet(url) end)
    if ok and type(body) == "string" and body ~= "" then return true, body end
    local req = (type(request) == "function" and request)
        or (type(http_request) == "function" and http_request)
        or (syn and type(syn.request) == "function" and syn.request)
    if not req then return false, body end
    local rok, res = pcall(req, {Url = url, Method = "GET"})
    if rok and type(res) == "table" then
        local status = tonumber(res.StatusCode or res.Status)
        local text = res.Body or res.body
        if (not status or (status >= 200 and status < 300)) and type(text) == "string" and text ~= "" then
            return true, text
        end
        return false, "HTTP " .. tostring(status)
    end
    return false, res
end

function Ren.Compile(source, chunkName)
    local compiler = resolveCompiler()
    if not compiler then return nil, "no compiler (loadstring) available" end
    if source:sub(1, 3) == "\239\187\191" then source = source:sub(4) end
    local ok, chunk, err = pcall(compiler, source, chunkName)
    if not ok then return nil, chunk end
    if type(chunk) ~= "function" then return nil, err or "compile failed" end
    return chunk
end

--==============================================================================
-- Maid (cleanup bag) and Signal
--==============================================================================
local function cleanupTask(t)
    local kind = typeof(t)
    if kind == "RBXScriptConnection" then
        t:Disconnect()
    elseif kind == "Instance" then
        t:Destroy()
    elseif kind == "function" then
        t()
    elseif kind == "thread" then
        pcall(task.cancel, t)
    elseif kind == "table" then
        if type(t.Destroy) == "function" then t:Destroy()
        elseif type(t.Disconnect) == "function" then t:Disconnect()
        elseif type(t.Clean) == "function" then t:Clean()
        elseif type(t.Remove) == "function" then t:Remove() end
    else -- Drawing userdata and friends
        local ok = pcall(function() t:Remove() end)
        if not ok then pcall(function() t:Destroy() end) end
    end
end

local Maid = {}
Maid.__index = Maid
function Maid.new() return setmetatable({_tasks = {}, _keyed = {}}, Maid) end
function Maid:Give(t)
    if t ~= nil then self._tasks[#self._tasks + 1] = t end
    return t
end
function Maid:Set(key, t) -- replaces (and cleans) the previous task stored under key
    local old = self._keyed[key]
    if old ~= nil and old ~= t then pcall(cleanupTask, old) end
    self._keyed[key] = t
    return t
end
function Maid:Get(key) return self._keyed[key] end
function Maid:Clean()
    local keyed, tasks = self._keyed, self._tasks
    self._keyed, self._tasks = {}, {}
    for _, t in pairs(keyed) do
        local ok, err = pcall(cleanupTask, t)
        if not ok then Ren.Log("cleanup:", err) end
    end
    for i = #tasks, 1, -1 do
        local ok, err = pcall(cleanupTask, tasks[i])
        if not ok then Ren.Log("cleanup:", err) end
    end
end
Maid.Destroy = Maid.Clean
Ren.Maid = Maid
Ren.Cleanup = cleanupTask

local Signal = {}
Signal.__index = Signal
function Signal.new() return setmetatable({_handlers = {}}, Signal) end
function Signal:Connect(fn)
    local handlers = self._handlers
    local entry = {fn = fn}
    handlers[#handlers + 1] = entry
    return {
        Connected = true,
        Disconnect = function(conn)
            conn.Connected = false
            entry.fn = nil
            for i = #handlers, 1, -1 do
                if handlers[i] == entry then table.remove(handlers, i) break end
            end
        end,
    }
end
function Signal:Fire(...)
    local handlers = table.clone(self._handlers)
    for i = 1, #handlers do
        local fn = handlers[i].fn
        if fn then
            local ok, err = pcall(fn, ...)
            if not ok then Ren.Warn("signal handler:", err) end
        end
    end
end
function Signal:Destroy() table.clear(self._handlers) end
Ren.Signal = Signal

--==============================================================================
-- Scheduler: ONE connection per RunService event, shared by every module.
--   Ren.Step(fn, {Event = "RenderStepped"|"Heartbeat"|"Stepped"|"Camera", Rate = seconds})
--   returns a handle with :Disconnect(). "Camera" binds after the camera update
--   (RenderPriority.Camera + 1) so camera writes are not overwritten.
--==============================================================================
local Scheduler = {Buckets = {}}
local EVENT_NAMES = {RenderStepped = true, Heartbeat = true, Stepped = true, Camera = true}

local function runBucket(bucket, dt)
    local jobs = bucket.Jobs
    local now = os.clock()
    local dirty = false
    for i = 1, #jobs do
        local job = jobs[i]
        if job.Dead then
            dirty = true
        elseif job.Rate <= 0 or now - job.Last >= job.Rate then
            local elapsed = job.Last > 0 and (now - job.Last) or dt
            job.Last = now
            local ok, err = pcall(job.Fn, job.Rate > 0 and elapsed or dt)
            if not ok then
                job.Errors += 1
                if job.Errors <= 3 then Ren.Warn("step '" .. job.Name .. "' error:", err) end
            end
        end
    end
    if dirty then
        local alive = {}
        for i = 1, #jobs do
            if not jobs[i].Dead then alive[#alive + 1] = jobs[i] end
        end
        bucket.Jobs = alive
        if #alive == 0 then
            if bucket.Connection then bucket.Connection:Disconnect() end
            if bucket.BindName then pcall(RunService.UnbindFromRenderStep, RunService, bucket.BindName) end
            Scheduler.Buckets[bucket.Event] = nil
        end
    end
end

local function getBucket(event)
    local bucket = Scheduler.Buckets[event]
    if bucket then return bucket end
    bucket = {Event = event, Jobs = {}}
    if event == "Camera" then
        bucket.BindName = "RenCoreCamera_" .. HttpService:GenerateGUID(false)
        RunService:BindToRenderStep(bucket.BindName, Enum.RenderPriority.Camera.Value + 1, function(dt)
            runBucket(bucket, dt)
        end)
    elseif event == "Stepped" then
        bucket.Connection = RunService.Stepped:Connect(function(_, dt) runBucket(bucket, dt) end)
    else
        bucket.Connection = RunService[event]:Connect(function(dt) runBucket(bucket, dt) end)
    end
    Scheduler.Buckets[event] = bucket
    return bucket
end

function Ren.Step(fn, options)
    options = options or {}
    local event = options.Event or "RenderStepped"
    assert(EVENT_NAMES[event], "Ren.Step: unknown Event " .. tostring(event))
    local job = {
        Fn = fn,
        Rate = tonumber(options.Rate) or 0,
        Last = 0,
        Name = options.Name or "job",
        Errors = 0,
        Dead = false,
    }
    local bucket = getBucket(event)
    bucket.Jobs[#bucket.Jobs + 1] = job
    return {
        Disconnect = function()
            job.Dead = true
        end,
        SetRate = function(_, rate) job.Rate = tonumber(rate) or 0 end,
    }
end

-- Repeats fn every `interval` seconds on its own thread (for slow polling work).
function Ren.Every(interval, fn, name)
    local alive = true
    local thread = task.spawn(function()
        while alive do
            local ok, err = pcall(fn)
            if not ok then Ren.Warn("every '" .. tostring(name) .. "' error:", err) end
            task.wait(interval)
        end
    end)
    return {
        Disconnect = function()
            alive = false
            if coroutine.status(thread) == "suspended" then pcall(task.cancel, thread) end
        end,
    }
end

--==============================================================================
-- Input: ONE InputBegan/InputEnded pair shared by every bind.
--   Ren.Input.Bind(key, {Press = fn, Release = fn, Library = RenLib, AllowProcessed = false})
--   key: KeyCode name string, Enum.KeyCode, Enum.UserInputType, or a controller with :Get()
--==============================================================================
local Input = {Binds = {}, Connections = nil}
Ren.Input = Input

local function keyOf(spec)
    local kind = typeof(spec)
    if kind == "EnumItem" then return spec.Name end
    if kind == "string" then return spec end
    if kind == "table" and type(spec.Get) == "function" then
        local ok, value = pcall(spec.Get, spec)
        if ok then return typeof(value) == "EnumItem" and value.Name or tostring(value) end
    end
    return nil
end

local function inputName(input)
    if input.UserInputType == Enum.UserInputType.Keyboard then return input.KeyCode.Name end
    return input.UserInputType.Name
end

local function isCapturing(lib)
    if type(lib) ~= "table" or type(lib.IsCapturingKeybind) ~= "function" then return false end
    local ok, capturing = pcall(lib.IsCapturingKeybind, lib)
    return ok and capturing == true
end

local function ensureInput()
    if Input.Connections then return end
    Input.Connections = {
        UserInputService.InputBegan:Connect(function(input, processed)
            local name = inputName(input)
            local typing = UserInputService:GetFocusedTextBox() ~= nil
            for _, bind in ipairs(table.clone(Input.Binds)) do
                if keyOf(bind.Key) == name and (bind.AllowProcessed or (not processed and not typing))
                    and not isCapturing(bind.Library) then
                    bind.Down = true
                    if bind.Press then task.spawn(bind.Press, input) end
                end
            end
        end),
        UserInputService.InputEnded:Connect(function(input)
            local name = inputName(input)
            for _, bind in ipairs(table.clone(Input.Binds)) do
                if bind.Down and keyOf(bind.Key) == name then
                    bind.Down = false
                    if bind.Release then task.spawn(bind.Release, input) end
                end
            end
        end),
    }
end

function Input.Bind(key, handlers)
    handlers = handlers or {}
    ensureInput()
    local bind = {
        Key = key,
        Press = handlers.Press,
        Release = handlers.Release,
        Library = handlers.Library,
        AllowProcessed = handlers.AllowProcessed == true,
        Down = false,
    }
    Input.Binds[#Input.Binds + 1] = bind
    return {
        Disconnect = function()
            for i = #Input.Binds, 1, -1 do
                if Input.Binds[i] == bind then table.remove(Input.Binds, i) end
            end
            if #Input.Binds == 0 and Input.Connections then
                for _, c in ipairs(Input.Connections) do c:Disconnect() end
                Input.Connections = nil
            end
        end,
        IsDown = function() return bind.Down end,
    }
end

function Input.IsDown(spec)
    local name = keyOf(spec)
    if not name then return false end
    if Enum.KeyCode[name] then return UserInputService:IsKeyDown(Enum.KeyCode[name]) end
    if name:find("MouseButton") then
        return UserInputService:IsMouseButtonPressed(Enum.UserInputType[name])
    end
    return false
end

--==============================================================================
-- Sessions: re-executing a script destroys its previous run first.
--==============================================================================
local Sessions = rawget(Env, "__RenCoreSessions") or {}
rawset(Env, "__RenCoreSessions", Sessions)

local Session = {}
Session.__index = Session
function Session:Give(t) return self.Maid:Give(t) end
function Session:Set(key, t) return self.Maid:Set(key, t) end
function Session:Destroy()
    if not self.Alive then return end
    self.Alive = false
    if Sessions[self.Name] == self then Sessions[self.Name] = nil end
    self.Maid:Clean()
end

function Ren.Session(name)
    local previous = Sessions[name]
    if type(previous) == "table" and type(previous.Destroy) == "function" then
        pcall(previous.Destroy, previous)
    end
    local session = setmetatable({Name = name, Alive = true, Maid = Maid.new()}, Session)
    Sessions[name] = session
    return session
end

--==============================================================================
-- Files (executor filesystem, always safe to call)
--==============================================================================
local FS = {}
Ren.FS = FS
FS.Available = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"

function FS.Ensure(folder)
    if type(makefolder) ~= "function" or type(isfolder) ~= "function" then return false end
    local path = ""
    for part in tostring(folder):gmatch("[^/\\]+") do
        path = path == "" and part or (path .. "/" .. part)
        if not isfolder(path) then pcall(makefolder, path) end
    end
    return true
end

function FS.Read(path)
    if not FS.Available then return nil end
    local ok, exists = pcall(isfile, path)
    if not ok or not exists then return nil end
    local rok, data = pcall(readfile, path)
    return rok and data or nil
end

function FS.Write(path, data)
    if not FS.Available then return false end
    local folder = tostring(path):match("^(.*)[/\\][^/\\]+$")
    if folder then FS.Ensure(folder) end
    return (pcall(writefile, path, data))
end

function FS.ReadJSON(path)
    local raw = FS.Read(path)
    if not raw then return nil end
    local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
    return ok and data or nil
end

function FS.WriteJSON(path, data)
    local ok, raw = pcall(HttpService.JSONEncode, HttpService, data)
    return ok and FS.Write(path, raw) or false
end

function FS.Delete(path)
    if type(delfile) == "function" then pcall(delfile, path) end
end

--==============================================================================
-- Module system
--==============================================================================
local Loaded = {}
Ren.Loaded = Loaded

local function devMode()
    return rawget(Env, "RenCoreDev") == true
end

local function normalizePath(path)
    path = tostring(path):gsub("\\", "/"):gsub("^/+", ""):gsub("%.lua$", "")
    return path
end

-- Ren.Import(path [, options]) -> module table
--   options.Fresh = true  ignores the cache
--   options.Api   = n     warns when the module's Api differs
function Ren.Import(path, options)
    options = options or {}
    local key = normalizePath(path)
    if Loaded[key] and not options.Fresh then return Loaded[key] end

    local source
    if devMode() then source = FS.Read(Ren.LocalFolder .. "/" .. key .. ".lua") end
    if not source then
        local ok, body = Ren.HttpGet(Ren.ModuleBase .. key .. ".lua")
        if not ok then error("[RenCore] cannot download module '" .. key .. "': " .. tostring(body), 2) end
        source = body
    end

    local chunk, err = Ren.Compile(source, "@RenCore/" .. key)
    if not chunk then error("[RenCore] cannot compile module '" .. key .. "': " .. tostring(err), 2) end

    local ok, module = pcall(chunk, Ren)
    if not ok then error("[RenCore] module '" .. key .. "' failed to load: " .. tostring(module), 2) end
    if type(module) ~= "table" then error("[RenCore] module '" .. key .. "' must return a table", 2) end

    module.Path = key
    if options.Api and module.Api and module.Api ~= options.Api then
        Ren.Warn(("module '%s' Api %s does not match requested Api %s"):format(key, tostring(module.Api), tostring(options.Api)))
    end
    Loaded[key] = module
    return module
end

-- Imports several modules at once: local ESP, Aim = Ren.ImportAll("Universal/ESP", "Universal/Aimbot")
function Ren.ImportAll(...)
    local results = {}
    for i, path in ipairs({...}) do results[i] = Ren.Import(path) end
    return table.unpack(results)
end

function Ren.ClearCache()
    table.clear(Loaded)
end

--==============================================================================
-- Feature base class. Every feature module is built with Ren.Module.
--   local M = Ren.Module("ESP", {Version = "1.0.0", Defaults = {...}})
--   function M:OnEnable() end  function M:OnDisable() end
--   function M:OnSet(key, value, old) end  function M:OnDestroy() end
--   function M:Init() end  (constructor hook)
--==============================================================================
local Feature = {}
Feature.__index = Feature

local function deepCopy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = deepCopy(v) end
    return copy
end
Ren.DeepCopy = deepCopy

function Feature:Enable()
    if self.Enabled or self.Destroyed then return self end
    self.Enabled = true
    if self.OnEnable then
        local ok, err = pcall(self.OnEnable, self)
        if not ok then
            Ren.Warn(self.Name .. ":Enable failed:", err)
            self.Enabled = false
            self.Active:Clean()
            return self
        end
    end
    self.Changed:Fire("Enabled", true, false)
    return self
end

function Feature:Disable()
    if not self.Enabled then return self end
    self.Enabled = false
    if self.OnDisable then
        local ok, err = pcall(self.OnDisable, self)
        if not ok then Ren.Warn(self.Name .. ":Disable error:", err) end
    end
    self.Active:Clean()
    self.Changed:Fire("Enabled", false, true)
    return self
end

function Feature:SetEnabled(state)
    if state then return self:Enable() end
    return self:Disable()
end

function Feature:Toggle()
    return self:SetEnabled(not self.Enabled)
end

function Feature:IsEnabled()
    return self.Enabled == true
end

function Feature:Set(key, value)
    if type(key) == "table" then
        for k, v in pairs(key) do self:Set(k, v) end
        return self
    end
    if key == "Enabled" then return self:SetEnabled(value) end
    local old = self.Options[key]
    self.Options[key] = value
    if old ~= value then
        if self.OnSet then
            local ok, err = pcall(self.OnSet, self, key, value, old)
            if not ok then Ren.Warn(self.Name .. ":Set(" .. tostring(key) .. ") error:", err) end
        end
        self.Changed:Fire(key, value, old)
    end
    return self
end

function Feature:Get(key)
    if key == "Enabled" then return self.Enabled end
    return self.Options[key]
end

function Feature:Destroy()
    if self.Destroyed then return end
    self:Disable()
    self.Destroyed = true
    if self.OnDestroy then pcall(self.OnDestroy, self) end
    self.Maid:Clean()
    self.Changed:Destroy()
end

function Ren.Module(name, definition)
    local class = definition or {}
    class.Name = name
    class.Api = class.Api or 1
    class.Version = class.Version or "1.0.0"
    class.Defaults = class.Defaults or {}
    class.__index = class
    setmetatable(class, {__index = Feature})

    function class.new(options)
        local self = setmetatable({}, class)
        self.Options = deepCopy(class.Defaults)
        self.Enabled = false
        self.Destroyed = false
        self.Maid = Maid.new()   -- lifetime of the instance
        self.Active = Maid.new() -- cleaned on every Disable
        self.Changed = Signal.new()
        local startEnabled = false
        if type(options) == "table" then
            for k, v in pairs(options) do
                if k == "Enabled" then startEnabled = v == true else self.Options[k] = v end
            end
        end
        if self.Init then
            local ok, err = pcall(self.Init, self)
            if not ok then Ren.Warn(name .. ":Init error:", err) end
        end
        if startEnabled then self:Enable() end
        return self
    end

    return class
end
Ren.Feature = Feature

--==============================================================================
-- Math / screen helpers
--==============================================================================
function Ren.WorldToScreen(position)
    local camera = workspace.CurrentCamera
    if not camera then return Vector2.zero, false, 0 end
    local point, onScreen = camera:WorldToViewportPoint(position)
    return Vector2.new(point.X, point.Y), onScreen and point.Z > 0, point.Z
end

function Ren.ScreenCenter()
    local camera = workspace.CurrentCamera
    local size = camera and camera.ViewportSize or Vector2.new(1920, 1080)
    return Vector2.new(size.X * 0.5, size.Y * 0.5)
end

function Ren.ViewportSize()
    local camera = workspace.CurrentCamera
    return camera and camera.ViewportSize or Vector2.new(1920, 1080)
end

function Ren.MousePosition()
    return UserInputService:GetMouseLocation()
end

-- Drawing opacity <-> Roblox transparency. UNC-S options always use Roblox
-- semantics (0 = opaque, 1 = invisible); modules convert with this helper.
function Ren.Opacity(transparency)
    return 1 - math.clamp(tonumber(transparency) or 0, 0, 1)
end

function Ren.HealthColor(ratio)
    ratio = math.clamp(ratio, 0, 1)
    return Color3.fromRGB(math.floor((1 - ratio) * 255), math.floor(ratio * 200 + 55), 40)
end

function Ren.TieredHealthColor(percent)
    if percent > 75 then return Color3.fromRGB(0, 255, 0) end
    if percent > 50 then return Color3.fromRGB(255, 255, 0) end
    if percent > 25 then return Color3.fromRGB(255, 165, 0) end
    return Color3.fromRGB(255, 0, 0)
end

function Ren.HSVShift(color, hueOffset, satOffset, valOffset)
    local h, s, v = color:ToHSV()
    return Color3.fromHSV((h + (hueOffset or 0)) % 1,
        math.clamp(s + (satOffset or 0), 0, 1), math.clamp(v + (valOffset or 0), 0, 1))
end

--==============================================================================
-- Drawing / GUI helpers
--==============================================================================
Ren.HasDrawing = type(Drawing) == "table" and type(Drawing.new) == "function"

function Ren.Draw(class, properties)
    if not Ren.HasDrawing then return nil end
    local ok, object = pcall(Drawing.new, class)
    if not ok or object == nil then return nil end
    pcall(function() object.Visible = false end)
    for k, v in pairs(properties or {}) do
        pcall(function() object[k] = v end)
    end
    return object
end

local guiRoot
function Ren.GuiParent()
    if guiRoot and guiRoot.Parent ~= nil then return guiRoot end
    if type(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and typeof(hui) == "Instance" then guiRoot = hui return hui end
    end
    local ok, coreGui = pcall(function() return Services.CoreGui end)
    if ok and coreGui then
        local test = Instance.new("Folder")
        if pcall(function() test.Parent = coreGui end) then
            test:Destroy()
            guiRoot = coreGui
            return coreGui
        end
        test:Destroy()
    end
    guiRoot = Ren.LocalPlayer:WaitForChild("PlayerGui")
    return guiRoot
end

function Ren.ScreenGui(name, properties)
    local gui = Instance.new("ScreenGui")
    gui.Name = name or "RenCoreGui"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    for k, v in pairs(properties or {}) do gui[k] = v end
    if syn and type(syn.protect_gui) == "function" then pcall(syn.protect_gui, gui) end
    gui.Parent = Ren.GuiParent()
    return gui
end

-- Shared folder for Highlights / Billboards so nothing is parented into characters.
local adornFolder
function Ren.AdornFolder()
    if adornFolder and adornFolder.Parent ~= nil then return adornFolder end
    adornFolder = Instance.new("Folder")
    adornFolder.Name = "RenCoreAdornments"
    adornFolder.Parent = Ren.GuiParent()
    return adornFolder
end

function Ren.Instance(class, properties, parent)
    local object = Instance.new(class)
    for k, v in pairs(properties or {}) do object[k] = v end
    if parent then object.Parent = parent end
    return object
end

--==============================================================================
-- Characters / players
--==============================================================================
function Ren.GetCharacter(player)
    return player and player.Character or nil
end

function Ren.GetHumanoid(model)
    return model and model:FindFirstChildOfClass("Humanoid") or nil
end

local ROOT_NAMES = {"HumanoidRootPart", "Torso", "UpperTorso", "LowerTorso", "Head"}
function Ren.GetRoot(model)
    if not model then return nil end
    for _, name in ipairs(ROOT_NAMES) do
        local part = model:FindFirstChild(name)
        if part and part:IsA("BasePart") then return part end
    end
    if model:IsA("Model") and model.PrimaryPart then return model.PrimaryPart end
    return model:FindFirstChildWhichIsA("BasePart")
end

-- Finds the first existing part from a name or a list of names (recursive optional).
function Ren.FindPart(model, names, recursive)
    if not model then return nil end
    if type(names) == "string" then names = {names} end
    for _, name in ipairs(names or {}) do
        local part = model:FindFirstChild(name, recursive == true)
        if part and part:IsA("BasePart") then return part end
    end
    return nil
end

function Ren.IsAlive(model)
    if not model or not model.Parent then return false end
    local humanoid = model:FindFirstChildOfClass("Humanoid")
    if not humanoid then return true end
    if humanoid.Health <= 0 then return false end
    return humanoid:GetState() ~= Enum.HumanoidStateType.Dead
end

function Ren.LocalCharacter() return Ren.LocalPlayer.Character end
function Ren.LocalHumanoid() return Ren.GetHumanoid(Ren.LocalPlayer.Character) end
function Ren.LocalRoot() return Ren.GetRoot(Ren.LocalPlayer.Character) end

-- Neutral players are free-for-all. TeamColor covers games without Team instances.
function Ren.SameTeam(a, b)
    if not a or not b or a == b then return a == b end
    if a.Neutral or b.Neutral then return false end
    if a.Team ~= nil and b.Team ~= nil then return a.Team == b.Team end
    return a.TeamColor == b.TeamColor
end

-- Friend lookups are web calls; cache them and never yield the caller.
local friendCache = {}
function Ren.IsFriend(player)
    if not player then return false end
    local cached = friendCache[player.UserId]
    if cached == nil then
        friendCache[player.UserId] = false
        task.spawn(function()
            local ok, result = pcall(Ren.LocalPlayer.IsFriendsWith, Ren.LocalPlayer, player.UserId)
            friendCache[player.UserId] = ok and result == true
        end)
        return false
    end
    return cached
end

function Ren.PlayerNames(includeLocal)
    local names = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if includeLocal or player ~= Ren.LocalPlayer then names[#names + 1] = player.Name end
    end
    table.sort(names)
    return names
end

--==============================================================================
-- Targets (shared record used by ESP, Aimbot, Radar, Tracers...)
--   {Key, Model, Player, Name, Root, Humanoid, Kind, Data}
--==============================================================================
local Targets = {}
Ren.Targets = Targets

function Targets.Make(model, player, kind, data)
    if not model then return nil end
    return {
        Key = model,
        Model = model,
        Player = player,
        Name = player and player.Name or model.Name,
        Root = Ren.GetRoot(model),
        Humanoid = model:FindFirstChildOfClass("Humanoid"),
        Kind = kind or (player and "Player" or "Model"),
        Data = data,
    }
end

-- Provider for every other player's character.
--   options.GetCharacter(player) -> Model   (custom character locations)
--   options.IncludeDead = false
function Targets.Players(options)
    options = options or {}
    local getCharacter = options.GetCharacter or Ren.GetCharacter
    return function()
        local list = {}
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= Ren.LocalPlayer or options.IncludeLocal then
                local model = getCharacter(player)
                if model and (options.IncludeDead or Ren.IsAlive(model)) then
                    local target = Targets.Make(model, player, "Player")
                    if target.Root then list[#list + 1] = target end
                end
            end
        end
        return list
    end
end

-- Provider for the children of folders (NPCs, items, vaults...).
--   folders: Instance | {Instance} | function() -> {Instance}
--   options.Filter(child) -> bool, options.Kind, options.Recursive
function Targets.Folder(folders, options)
    options = options or {}
    return function()
        local roots = type(folders) == "function" and folders() or folders
        if typeof(roots) == "Instance" then roots = {roots} end
        local list = {}
        for _, folder in ipairs(roots or {}) do
            if folder and folder.Parent then
                local children = options.Recursive and folder:GetDescendants() or folder:GetChildren()
                for _, child in ipairs(children) do
                    if (child:IsA("Model") or child:IsA("BasePart")) and (not options.Filter or options.Filter(child)) then
                        local target = Targets.Make(child, Players:GetPlayerFromCharacter(child), options.Kind or "Model")
                        if target.Root or child:IsA("BasePart") then
                            target.Root = target.Root or child
                            list[#list + 1] = target
                        end
                    end
                end
            end
        end
        return list
    end
end

-- Memoizes a provider so ESP + Aimbot + Radar share one scan per frame.
function Targets.Cache(provider, seconds)
    seconds = seconds or 0.016
    local stamp, cached = -1, {}
    return function()
        local now = os.clock()
        if now - stamp >= seconds then
            stamp = now
            local ok, list = pcall(provider)
            cached = ok and list or {}
        end
        return cached
    end
end

-- Concatenates providers.
function Targets.Merge(...)
    local providers = {...}
    return function()
        local list = {}
        for _, provider in ipairs(providers) do
            for _, target in ipairs(provider()) do list[#list + 1] = target end
        end
        return list
    end
end

--==============================================================================
-- Visibility
--   Ren.IsVisible(position, {Target = Model, Ignore = {...}, PassThrough = bool,
--                            Origin = Vector3, Rays = 1|4})
--   PassThrough: rays continue through parts with Transparency >= 0.9 or CanCollide=false.
--==============================================================================
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function castClear(origin, goal, ignore, target, passThrough)
    local filter = table.clone(ignore)
    local direction = goal - origin
    for _ = 1, passThrough and 6 or 1 do
        rayParams.FilterDescendantsInstances = filter
        local hit = workspace:Raycast(origin, direction, rayParams)
        if not hit then return true end
        local part = hit.Instance
        if target and part:IsDescendantOf(target) then return true end
        if not passThrough or (part.Transparency < 0.9 and part.CanCollide) then return false end
        filter[#filter + 1] = part
    end
    return false
end

function Ren.IsVisible(position, options)
    options = options or {}
    local camera = workspace.CurrentCamera
    local origin = options.Origin or (camera and camera.CFrame.Position)
    if not origin then return false end
    local ignore = {camera}
    local localCharacter = Ren.LocalPlayer.Character
    if localCharacter then ignore[#ignore + 1] = localCharacter end
    for _, extra in ipairs(options.Ignore or {}) do ignore[#ignore + 1] = extra end
    if castClear(origin, position, ignore, options.Target, options.PassThrough) then return true end
    if (options.Rays or 1) > 1 then
        local offsets = {Vector3.new(0.5, 0, 0), Vector3.new(-0.5, 0, 0), Vector3.new(0, 0.5, 0)}
        for _, offset in ipairs(offsets) do
            if castClear(origin, position + offset, ignore, options.Target, options.PassThrough) then return true end
        end
    end
    return false
end

--==============================================================================
-- Notifications (RenLib when available, StarterGui otherwise)
--==============================================================================
function Ren.Notify(library, title, content, duration, extra)
    if type(library) == "table" and type(library.Notify) == "function" then
        local payload = {Title = title, Content = content, Duration = duration or 3}
        for k, v in pairs(extra or {}) do payload[k] = v end
        local ok = pcall(library.Notify, library, payload)
        if ok then return end
    end
    pcall(function()
        Services.StarterGui:SetCore("SendNotification", {Title = tostring(title), Text = tostring(content), Duration = duration or 3})
    end)
end

--==============================================================================
-- UI (RenLib loader + compatibility shims)
--==============================================================================
local UI = {}
Ren.UI = UI
UI.Candidates = {
    {Name = "RenLib", Url = "https://raw.githubusercontent.com/xsakyx/RobloxUILib/main/RenLib.lua"},
    {Name = "RenLib Legacy", Url = "https://raw.githubusercontent.com/xsakyx/RobloxUILib/main/RenLibLegacy.lua"},
}

-- Adds RegisterKeybind / IsCapturingKeybind when the loaded RenLib build lacks them.
function UI.Prepare(library)
    if type(library) ~= "table" then return library end

    if type(library.IsCapturingKeybind) ~= "function" then
        function library:IsCapturingKeybind()
            local overlay = self.KeybindManagerOverlay
            if not overlay or not overlay.Visible then return false end
            for _, descendant in ipairs(overlay:GetDescendants()) do
                if descendant:IsA("TextButton") and (descendant.Text == "Press…" or descendant.Text == "Press...") then
                    return true
                end
            end
            return false
        end
    end

    if type(library.RegisterKeybind) ~= "function" then
        library.Flags = library.Flags or {}
        library.KeybindList = library.KeybindList or {}
        library.KeybindDefaults = library.KeybindDefaults or {}
        library.Options = library.Options or {}

        function library:RegisterKeybind(options)
            options = options or {}
            local name = tostring(options.Name or "Shortcut")
            local flag = tostring(options.Flag or name)
            local mode = tostring(options.Mode or "Press")
            local defaultKey = typeof(options.Default) == "EnumItem" and options.Default.Name or tostring(options.Default or "None")
            local currentKey = self.Flags[flag] or defaultKey
            currentKey = typeof(currentKey) == "EnumItem" and currentKey.Name or tostring(currentKey)
            if not Enum.KeyCode[currentKey] then currentKey = defaultKey end

            for index = #self.KeybindList, 1, -1 do
                local existing = self.KeybindList[index]
                if existing.Virtual == true and existing.flag == flag then table.remove(self.KeybindList, index) end
            end

            local entry = {name = name, key = currentKey, default = defaultKey, mode = mode, flag = flag, Virtual = true}
            local controller = {Type = "RegisteredKeybind", Name = name}
            local lib = self

            function controller:Set(value)
                local keyName = typeof(value) == "EnumItem" and value.Name or tostring(value)
                if not Enum.KeyCode[keyName] then return self end
                entry.key = keyName
                lib.Flags[flag] = keyName
                if type(options.OnChanged) == "function" then pcall(options.OnChanged, keyName) end
                return self
            end
            function controller:Get() return entry.key end
            function controller:GetKey() return entry.key end

            entry.controller = controller
            self.Flags[flag] = currentKey
            self.KeybindDefaults[flag] = defaultKey
            table.insert(self.KeybindList, entry)
            if type(self.RegisterOption) == "function" then
                self:RegisterOption(flag, controller)
            else
                self.Options[flag] = controller
            end
            return controller
        end
    end

    return library
end

-- Loads RenLib with the fallback chain. Returns library or nil, error.
function UI.Load(options)
    options = options or {}
    local failures = {}
    for _, candidate in ipairs(options.Candidates or UI.Candidates) do
        local ok, source = Ren.HttpGet(candidate.Url)
        if ok then
            local chunk, err = Ren.Compile(source, "@" .. candidate.Name)
            if chunk then
                local rok, library = pcall(chunk)
                if rok and type(library) == "table" and type(library.CreateWindow) == "function" then
                    return UI.Prepare(library)
                end
                failures[#failures + 1] = candidate.Name .. " execute: " .. tostring(library)
            else
                failures[#failures + 1] = candidate.Name .. " compile: " .. tostring(err)
            end
        else
            failures[#failures + 1] = candidate.Name .. " fetch: " .. tostring(source)
        end
    end
    local message = table.concat(failures, " | ")
    Ren.Warn("UI library failed:", message)
    return nil, message
end

-- Ties a RenLib instance to a session both ways:
--   session destroyed (re-execution / script unload) -> library unloads
--   library unloaded (window X / Settings unload)   -> session destroyed (features stop)
function UI.Attach(library, session)
    if type(library) ~= "table" or not session then return library end
    session:Give(function()
        if not library.Unloaded then pcall(library.Unload, library, "session cleanup") end
    end)
    local original = library.Unload
    if type(original) == "function" then
        library.Unload = function(self, ...)
            local result = original(self, ...)
            task.defer(function() session:Destroy() end)
            return result
        end
    end
    return library
end

-- Loads RenLib, applies shims and attaches it to the session in one call.
function UI.Start(session, options)
    local library, err = UI.Load(options)
    if not library then error("[RenCore] RenLib failed to load: " .. tostring(err), 2) end
    return UI.Attach(library, session)
end

-- Converts a RenLib multi-dropdown value (map or array) into a sorted array.
function UI.Selected(value)
    local list = {}
    if type(value) == "table" then
        for k, v in pairs(value) do
            if type(k) == "number" then list[#list + 1] = v
            elseif v == true then list[#list + 1] = k end
        end
    elseif value ~= nil then
        list[1] = value
    end
    table.sort(list, function(a, b) return tostring(a) < tostring(b) end)
    return list
end

-- Builds a set table from an array: {"A","B"} -> {A = true, B = true}
function Ren.Set(list)
    local set = {}
    for _, v in ipairs(list or {}) do set[v] = true end
    return set
end

rawset(Env, "RenCore", Ren)
return Ren
