--[[
    RenCore Module Runtime  (Modules/Core.lua)
    UNC-S v1 — read SCRIPTING.md and Modules/README.md before editing anything here.

    Bootstrap used by every script (reuses the runtime the hub already loaded):

        local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet(
            "https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()

    Public surface (stable for Api 1):
        Ren.Import / ImportAll / Prefetch     modules (disk cache + parallel download)
        Ren.Session                           per-script lifetime, re-execution safe
        Ren.Profile                           game profile: characters, teams, alive, aim part, walls
        Ren.Module / Feature                  feature base class (Enable/Disable/Set/Get/Controls)
        Ren.UI                                RenLib loader + control helpers bound to features
        Ren.Step / Every / Input              shared scheduler and input
        Ren.Targets / IsVisible / WorldToScreen / Draw / FS / Maid / Signal ...
]]

local CORE_VERSION = "1.1.0"
local CORE_API = 1

local Env = (type(getgenv) == "function" and getgenv()) or shared or _G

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
    LocalFolder = "RenCore/Modules", -- read first when getgenv().RenCoreDev == true
    CacheFolder = "RenCore/Cache",
    CacheRefresh = 600,              -- seconds before a cached file is re-checked in the background
    Debug = false,
}
Ren.ModuleBase = Ren.Repository .. "/Modules/"
Ren.CoreUrl = Ren.ModuleBase .. "Core.lua"

--==============================================================================
-- Services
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

local function log(kind, ...)
    (kind == "warn" and warn or print)("[RenCore]", ...)
end
Ren.Log = function(...) if Ren.Debug then log("print", ...) end end
Ren.Warn = function(...) log("warn", ...) end

--==============================================================================
-- Files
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
-- Http, compile, disk cache
--==============================================================================
local function resolveCompiler()
    if type(loadstring) == "function" then return loadstring end
    if type(load) == "function" then return load end
    return nil
end

function Ren.HttpGet(url)
    local ok, body = pcall(function() return game:HttpGet(url) end)
    if ok and type(body) == "string" and body ~= "" and not body:match("^404: Not Found") then return true, body end
    local req = (type(request) == "function" and request) or (type(http_request) == "function" and http_request)
        or (syn and type(syn.request) == "function" and syn.request)
    if not req then return false, ok and "empty response" or body end
    local rok, res = pcall(req, {Url = url, Method = "GET"})
    if rok and type(res) == "table" then
        local status = tonumber(res.StatusCode or res.Status)
        local text = res.Body or res.body
        if (not status or (status >= 200 and status < 300)) and type(text) == "string" and text ~= "" then return true, text end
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

local cacheIndex = nil
local function cacheEnabled() return FS.Available and rawget(Env, "RenCoreNoCache") ~= true end
local function cachePath(key) return Ren.CacheFolder .. "/" .. key:gsub("[^%w_%-%.]", "_") .. ".lua" end
local function loadIndex()
    if cacheIndex == nil then cacheIndex = FS.ReadJSON(Ren.CacheFolder .. "/index.json") or {} end
    return cacheIndex
end
local function saveIndex() FS.WriteJSON(Ren.CacheFolder .. "/index.json", loadIndex()) end

-- Stale-while-revalidate fetch: a cached copy is returned instantly and refreshed in the
-- background (at most every Ren.CacheRefresh seconds). Updates apply on the next launch.
function Ren.Fetch(url, key)
    key = key or url
    if not cacheEnabled() then return Ren.HttpGet(url) end
    local index = loadIndex()
    local cached = FS.Read(cachePath(key))
    if cached and cached ~= "" then
        local entry = index[key]
        if type(entry) ~= "table" or os.time() - (tonumber(entry.Checked) or 0) > Ren.CacheRefresh then
            index[key] = {Checked = os.time(), Url = url}
            task.spawn(function()
                local ok, body = Ren.HttpGet(url)
                if ok and body ~= cached then FS.Write(cachePath(key), body) end
                saveIndex()
            end)
        end
        return true, cached
    end
    local ok, body = Ren.HttpGet(url)
    if ok then
        FS.Write(cachePath(key), body)
        index[key] = {Checked = os.time(), Url = url}
        saveIndex()
    end
    return ok, body
end

-- Drops every cached download (next launch downloads fresh copies).
function Ren.ClearDiskCache()
    cacheIndex = {}
    if type(listfiles) == "function" then
        local ok, files = pcall(listfiles, Ren.CacheFolder)
        if ok then for _, file in ipairs(files) do FS.Delete(file) end end
    end
end

--==============================================================================
-- Maid / Signal
--==============================================================================
local function cleanupTask(t)
    local kind = typeof(t)
    if kind == "RBXScriptConnection" then t:Disconnect()
    elseif kind == "Instance" then t:Destroy()
    elseif kind == "function" then t()
    elseif kind == "thread" then pcall(task.cancel, t)
    elseif kind == "table" then
        if type(t.Destroy) == "function" then t:Destroy()
        elseif type(t.Disconnect) == "function" then t:Disconnect()
        elseif type(t.Clean) == "function" then t:Clean()
        elseif type(t.Remove) == "function" then t:Remove() end
    else
        if not pcall(function() t:Remove() end) then pcall(function() t:Destroy() end) end
    end
end
Ren.Cleanup = cleanupTask

local Maid = {}
Maid.__index = Maid
function Maid.new() return setmetatable({_tasks = {}, _keyed = {}}, Maid) end
function Maid:Give(t)
    if t ~= nil then self._tasks[#self._tasks + 1] = t end
    return t
end
function Maid:Set(key, t)
    local old = self._keyed[key]
    if old ~= nil and old ~= t then pcall(cleanupTask, old) end
    self._keyed[key] = t
    return t
end
function Maid:Get(key) return self._keyed[key] end
function Maid:Clean()
    local keyed, tasks = self._keyed, self._tasks
    self._keyed, self._tasks = {}, {}
    for _, t in pairs(keyed) do pcall(cleanupTask, t) end
    for i = #tasks, 1, -1 do
        local ok, err = pcall(cleanupTask, tasks[i])
        if not ok then Ren.Log("cleanup:", err) end
    end
end
Maid.Destroy = Maid.Clean
Ren.Maid = Maid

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
    for _, entry in ipairs(table.clone(self._handlers)) do
        if entry.fn then
            local ok, err = pcall(entry.fn, ...)
            if not ok then Ren.Warn("signal handler:", err) end
        end
    end
end
function Signal:Destroy() table.clear(self._handlers) end
Ren.Signal = Signal

--==============================================================================
-- Scheduler: one connection per RunService event shared by every module.
--   Ren.Step(fn, {Event = "RenderStepped"|"Heartbeat"|"Stepped"|"Camera", Rate = s, Name = ""})
--==============================================================================
local Buckets = {}
local EVENTS = {RenderStepped = true, Heartbeat = true, Stepped = true, Camera = true}

local function runBucket(bucket, dt)
    local now = os.clock()
    local dirty = false
    for _, job in ipairs(bucket.Jobs) do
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
        for _, job in ipairs(bucket.Jobs) do if not job.Dead then alive[#alive + 1] = job end end
        bucket.Jobs = alive
        if #alive == 0 then
            if bucket.Connection then bucket.Connection:Disconnect() end
            if bucket.BindName then pcall(RunService.UnbindFromRenderStep, RunService, bucket.BindName) end
            Buckets[bucket.Event] = nil
        end
    end
end

local function getBucket(event)
    local bucket = Buckets[event]
    if bucket then return bucket end
    bucket = {Event = event, Jobs = {}}
    if event == "Camera" then
        bucket.BindName = "RenCoreCamera_" .. HttpService:GenerateGUID(false)
        RunService:BindToRenderStep(bucket.BindName, Enum.RenderPriority.Camera.Value + 1, function(dt) runBucket(bucket, dt) end)
    elseif event == "Stepped" then
        bucket.Connection = RunService.Stepped:Connect(function(_, dt) runBucket(bucket, dt) end)
    else
        bucket.Connection = RunService[event]:Connect(function(dt) runBucket(bucket, dt) end)
    end
    Buckets[event] = bucket
    return bucket
end

function Ren.Step(fn, options)
    options = options or {}
    local event = options.Event or "RenderStepped"
    assert(EVENTS[event], "Ren.Step: unknown Event " .. tostring(event))
    local job = {Fn = fn, Rate = tonumber(options.Rate) or 0, Last = 0, Name = options.Name or "job", Errors = 0, Dead = false}
    local bucket = getBucket(event)
    bucket.Jobs[#bucket.Jobs + 1] = job
    return {
        Disconnect = function() job.Dead = true end,
        SetRate = function(_, rate) job.Rate = tonumber(rate) or 0 end,
    }
end

-- Runs fn every interval seconds on its own thread (slow polling work).
function Ren.Every(interval, fn, name)
    local alive = true
    local thread = task.spawn(function()
        while alive do
            local ok, err = pcall(fn)
            if not ok then Ren.Warn("every '" .. tostring(name) .. "' error:", err) end
            task.wait(interval)
        end
    end)
    return {Disconnect = function()
        alive = false
        if coroutine.status(thread) == "suspended" then pcall(task.cancel, thread) end
    end}
end

--==============================================================================
-- Input: one InputBegan/InputEnded pair shared by every bind (prefer RenLib keybinds in UI).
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

local function ensureInput()
    if Input.Connections then return end
    Input.Connections = {
        UserInputService.InputBegan:Connect(function(input, processed)
            local name = inputName(input)
            local typing = UserInputService:GetFocusedTextBox() ~= nil
            for _, bind in ipairs(table.clone(Input.Binds)) do
                if keyOf(bind.Key) == name and (bind.AllowProcessed or (not processed and not typing)) then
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
    local bind = {Key = key, Press = handlers.Press, Release = handlers.Release, AllowProcessed = handlers.AllowProcessed == true, Down = false}
    Input.Binds[#Input.Binds + 1] = bind
    return {
        Disconnect = function()
            for i = #Input.Binds, 1, -1 do if Input.Binds[i] == bind then table.remove(Input.Binds, i) end end
            if #Input.Binds == 0 and Input.Connections then
                for _, c in ipairs(Input.Connections) do c:Disconnect() end
                Input.Connections = nil
            end
        end,
        IsDown = function() return bind.Down end,
    }
end

-- Key names ("E", "LeftShift") or input names ("MouseButton2") / "MB2".
function Input.IsDown(spec)
    local name = keyOf(spec)
    if not name or name == "" or name == "None" then return false end
    if name == "MB1" then name = "MouseButton1" elseif name == "MB2" then name = "MouseButton2" end
    if Enum.KeyCode[name] then return UserInputService:IsKeyDown(Enum.KeyCode[name]) end
    if name:find("MouseButton") then return UserInputService:IsMouseButtonPressed(Enum.UserInputType[name]) end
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
    if type(previous) == "table" and type(previous.Destroy) == "function" then pcall(previous.Destroy, previous) end
    local session = setmetatable({Name = name, Alive = true, Maid = Maid.new()}, Session)
    Sessions[name] = session
    return session
end

function Ren.GetSession(name) return Sessions[name] end

--==============================================================================
-- Modules (disk cache + parallel prefetch)
--==============================================================================
local Loaded, Sources = {}, {}
Ren.Loaded = Loaded

local function normalizePath(path)
    return (tostring(path):gsub("\\", "/"):gsub("^/+", ""):gsub("%.lua$", ""))
end

local function readSource(key)
    if Sources[key] then return true, Sources[key] end
    if rawget(Env, "RenCoreDev") == true then
        local localSource = FS.Read(Ren.LocalFolder .. "/" .. key .. ".lua")
        if localSource then return true, localSource end
    end
    local ok, body = Ren.Fetch(Ren.ModuleBase .. key .. ".lua", "Modules/" .. key)
    if ok then Sources[key] = body end
    return ok, body
end

-- Downloads several modules at the same time (call before importing them).
function Ren.Prefetch(...)
    local pending, threads = 0, {}
    for _, path in ipairs({...}) do
        local key = normalizePath(path)
        if not Loaded[key] and not Sources[key] then
            pending += 1
            threads[#threads + 1] = task.spawn(function()
                pcall(readSource, key)
                pending -= 1
            end)
        end
    end
    local started = os.clock()
    while pending > 0 and os.clock() - started < 30 do task.wait() end
end

function Ren.Import(path, options)
    options = options or {}
    local key = normalizePath(path)
    if Loaded[key] and not options.Fresh then return Loaded[key] end
    local ok, source = readSource(key)
    if not ok then error("[RenCore] cannot download module '" .. key .. "': " .. tostring(source), 2) end
    local chunk, err = Ren.Compile(source, "@RenCore/" .. key)
    if not chunk then error("[RenCore] cannot compile module '" .. key .. "': " .. tostring(err), 2) end
    local rok, module = pcall(chunk, Ren)
    if not rok then error("[RenCore] module '" .. key .. "' failed to load: " .. tostring(module), 2) end
    if type(module) ~= "table" then error("[RenCore] module '" .. key .. "' must return a table", 2) end
    module.Path = key
    Loaded[key] = module
    return module
end

function Ren.ImportAll(...)
    Ren.Prefetch(...)
    local results = {}
    for i, path in ipairs({...}) do results[i] = Ren.Import(path) end
    return table.unpack(results)
end

function Ren.ClearCache()
    table.clear(Loaded)
    table.clear(Sources)
end

--==============================================================================
-- Helpers: math, screen, drawing, gui
--==============================================================================
function Ren.Camera() return workspace.CurrentCamera end

function Ren.WorldToScreen(position)
    local camera = workspace.CurrentCamera
    if not camera then return Vector2.zero, false, 0 end
    local point, onScreen = camera:WorldToViewportPoint(position)
    return Vector2.new(point.X, point.Y), onScreen and point.Z > 0, point.Z
end

function Ren.ViewportSize()
    local camera = workspace.CurrentCamera
    return camera and camera.ViewportSize or Vector2.new(1920, 1080)
end

function Ren.ScreenCenter()
    local size = Ren.ViewportSize()
    return Vector2.new(size.X * 0.5, size.Y * 0.5)
end

function Ren.MousePosition() return UserInputService:GetMouseLocation() end

-- UNC-S transparency (0 = opaque) -> Drawing opacity.
function Ren.Opacity(transparency) return 1 - math.clamp(tonumber(transparency) or 0, 0, 1) end

function Ren.HealthColor(ratio)
    ratio = math.clamp(ratio, 0, 1)
    return Color3.fromRGB(math.floor((1 - ratio) * 255), math.floor(ratio * 200 + 55), 40)
end

function Ren.Set(list)
    local set = {}
    for _, v in ipairs(list or {}) do set[v] = true end
    return set
end

local function deepCopy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = deepCopy(v) end
    return copy
end
Ren.DeepCopy = deepCopy

Ren.HasDrawing = type(Drawing) == "table" and type(Drawing.new) == "function"

--==============================================================================
-- Ren.Drawing: the executor's Drawing library, or a GUI stand-in with the same API for executors
-- without one (low-UNC profiles). Scripts write `local Drawing = Ren.Drawing`: executors that have
-- Drawing get the real library, so nothing changes for them.
--   Line {From, To}  Square {Position, Size, Filled}  Circle {Position, Radius, Filled, NumSides}
--   Text {Text, Position, Size, Center, Outline, OutlineColor, Font, TextBounds}
--   Triangle {PointA, PointB, PointC}  Quad {PointA..PointD}
--   shared: Visible, Color, Transparency (1 = opaque), Thickness, ZIndex, :Remove() / :Destroy()
--==============================================================================
local function buildDrawingShim()
    local TextService = Services.TextService
    local FONTS = {[0] = Enum.Font.Gotham, [1] = Enum.Font.SourceSans, [2] = Enum.Font.Arial, [3] = Enum.Font.Code}
    local DEFAULTS = {
        Visible = false, Color = Color3.new(1, 1, 1), Transparency = 1, Thickness = 1, ZIndex = 1,
        From = Vector2.zero, To = Vector2.zero, Position = Vector2.zero, Filled = false, Radius = 0, NumSides = 32,
        Text = "", Center = false, Outline = false, OutlineColor = Color3.new(0, 0, 0), Font = 0,
        PointA = Vector2.zero, PointB = Vector2.zero, PointC = Vector2.zero, PointD = Vector2.zero,
    }
    local shim = {Fonts = {UI = 0, System = 1, Plex = 2, Monospace = 3}, IsShim = true}
    local layer

    local function root()
        if layer and layer.Parent then return layer end
        layer = Instance.new("ScreenGui")
        layer.Name = "RenDrawing"
        layer.IgnoreGuiInset = true -- Drawing uses viewport coordinates
        layer.ResetOnSpawn = false
        layer.DisplayOrder = 1000000
        layer.ZIndexBehavior = Enum.ZIndexBehavior.Global
        if not pcall(function() layer.Parent = Ren.GuiParent() end) or not layer.Parent then
            layer.Parent = Ren.LocalPlayer:WaitForChild("PlayerGui")
        end
        return layer
    end

    local function frame(centered)
        local f = Instance.new("Frame")
        f.BorderSizePixel = 0
        f.BackgroundTransparency = 1
        f.Visible = false
        if centered then f.AnchorPoint = Vector2.new(0.5, 0.5) end
        f.Parent = root()
        return f
    end

    local function stroke(parent)
        local s = Instance.new("UIStroke")
        s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        s.LineJoinMode = Enum.LineJoinMode.Miter
        s.Parent = parent
        return s
    end

    local function segment(f, a, b, thickness, color, opacity)
        local delta = b - a
        f.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
        f.Size = UDim2.fromOffset(delta.Magnitude, math.max(thickness, 1))
        f.Rotation = math.deg(math.atan2(delta.Y, delta.X))
        f.BackgroundColor3 = color
        f.BackgroundTransparency = 1 - opacity
    end

    -- Each builder returns the GUI objects and a render function reading the property table p.
    local BUILD = {}
    function BUILD.Line()
        local f = frame(true)
        return {f}, function(p) segment(f, p.From, p.To, p.Thickness, p.Color, p.Transparency) end
    end
    function BUILD.Square()
        local f = frame(false)
        local s = stroke(f)
        return {f}, function(p)
            local size = typeof(p.Size) == "Vector2" and p.Size or Vector2.zero
            local inset = p.Filled and 0 or p.Thickness / 2
            f.Position = UDim2.fromOffset(p.Position.X + inset, p.Position.Y + inset)
            f.Size = UDim2.fromOffset(math.max(size.X - inset * 2, 0), math.max(size.Y - inset * 2, 0))
            f.BackgroundColor3 = p.Color
            f.BackgroundTransparency = p.Filled and (1 - p.Transparency) or 1
            s.Enabled = not p.Filled
            s.Color, s.Thickness, s.Transparency = p.Color, p.Thickness, 1 - p.Transparency
        end
    end
    function BUILD.Circle()
        local f = frame(true)
        Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
        local s = stroke(f)
        return {f}, function(p)
            local d = p.Radius * 2
            f.Position = UDim2.fromOffset(p.Position.X, p.Position.Y)
            f.Size = UDim2.fromOffset(d, d)
            f.BackgroundColor3 = p.Color
            f.BackgroundTransparency = p.Filled and (1 - p.Transparency) or 1
            s.Enabled = not p.Filled
            s.Color, s.Thickness, s.Transparency = p.Color, p.Thickness, 1 - p.Transparency
        end
    end
    function BUILD.Text(props)
        local label = Instance.new("TextLabel")
        label.BackgroundTransparency = 1
        label.Visible = false
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.TextYAlignment = Enum.TextYAlignment.Top
        label.Parent = root()
        local measured, bounds = nil, Vector2.zero
        return {label}, function(p)
            local size = typeof(p.Size) == "number" and p.Size or 13
            local font = FONTS[tonumber(p.Font) or 0] or Enum.Font.Gotham
            local text = tostring(p.Text)
            local key = text .. "\0" .. size .. "\0" .. font.Name
            if key ~= measured then -- measuring text is the costly part; only redo it when the text changes
                measured = key
                bounds = TextService:GetTextSize(text, size, font, Vector2.new(100000, 100000))
                props.TextBounds = bounds
                label.Text, label.Font, label.TextSize = text, font, size
            end
            label.TextColor3 = p.Color
            label.TextTransparency = 1 - p.Transparency
            label.TextStrokeColor3 = p.OutlineColor
            label.TextStrokeTransparency = p.Outline and (1 - p.Transparency) or 1
            label.Size = UDim2.fromOffset(bounds.X, bounds.Y)
            label.Position = UDim2.fromOffset(p.Center and (p.Position.X - bounds.X / 2) or p.Position.X, p.Position.Y)
        end
    end
    local function polygon(count, names)
        local edges = {}
        for i = 1, count do edges[i] = frame(true) end
        return edges, function(p)
            for i, f in ipairs(edges) do
                segment(f, p[names[i]], p[names[i % count + 1]], p.Filled and math.max(p.Thickness, 2) or p.Thickness, p.Color, p.Transparency)
            end
        end
    end
    function BUILD.Triangle() return polygon(3, {"PointA", "PointB", "PointC"}) end
    function BUILD.Quad() return polygon(4, {"PointA", "PointB", "PointC", "PointD"}) end

    function shim.new(class)
        local build = BUILD[class]
        if not build then error("Drawing.new: unsupported class " .. tostring(class), 2) end
        local props = {}
        local view = setmetatable({}, {__index = function(_, key)
            local value = props[key]
            if value == nil then value = DEFAULTS[key] end
            return value
        end})
        local guis, render = build(props)
        local removed = false
        local object = {}
        local function remove()
            if removed then return end
            removed = true
            for _, gui in ipairs(guis) do gui:Destroy() end
        end
        return setmetatable(object, {
            __index = function(_, key)
                if key == "Remove" or key == "Destroy" then return remove end
                return view[key]
            end,
            __newindex = function(_, key, value)
                if removed then return end
                props[key] = value
                if key == "Visible" then
                    for _, gui in ipairs(guis) do gui.Visible = value == true end
                    if value then pcall(render, view) end
                elseif key == "ZIndex" then
                    for _, gui in ipairs(guis) do gui.ZIndex = tonumber(value) or 1 end
                elseif view.Visible then
                    pcall(render, view)
                end
            end,
        })
    end

    function shim.clear()
        if layer then layer:ClearAllChildren() end
    end

    return shim
end

Ren.Drawing = Ren.HasDrawing and Drawing or buildDrawingShim()

-- Executor capability check: Ren.Has("hookmetamethod", "getconnections") -> true when every one exists.
function Ren.Has(...)
    for _, name in ipairs({...}) do
        if type(rawget(Env, name) or getfenv(0)[name]) ~= "function" then return false end
    end
    return true
end

function Ren.Draw(class, properties)
    local ok, object = pcall(Ren.Drawing.new, class)
    if not ok or object == nil then return nil end
    pcall(function() object.Visible = false end)
    for k, v in pairs(properties or {}) do pcall(function() object[k] = v end) end
    return object
end

function Ren.Instance(class, properties, parent)
    local object = Instance.new(class)
    for k, v in pairs(properties or {}) do object[k] = v end
    if parent then object.Parent = parent end
    return object
end

local guiRoot
function Ren.GuiParent()
    if guiRoot and guiRoot.Parent ~= nil then return guiRoot end
    if type(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and typeof(hui) == "Instance" then guiRoot = hui return hui end
    end
    local ok = pcall(function()
        local probe = Instance.new("Folder")
        probe.Parent = Services.CoreGui
        probe:Destroy()
    end)
    guiRoot = ok and Services.CoreGui or Ren.LocalPlayer:WaitForChild("PlayerGui")
    return guiRoot
end

function Ren.ScreenGui(name, properties)
    local gui = Ren.Instance("ScreenGui", {
        Name = name or "RenCoreGui", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    for k, v in pairs(properties or {}) do gui[k] = v end
    if syn and type(syn.protect_gui) == "function" then pcall(syn.protect_gui, gui) end
    gui.Parent = Ren.GuiParent()
    return gui
end

local adornFolder
function Ren.AdornFolder()
    if adornFolder and adornFolder.Parent ~= nil then return adornFolder end
    adornFolder = Ren.Instance("Folder", {Name = "RenCoreAdornments"}, Ren.GuiParent())
    return adornFolder
end

--==============================================================================
-- Characters / players
--==============================================================================
function Ren.GetCharacter(player) return player and player.Character or nil end
function Ren.GetHumanoid(model) return model and model:FindFirstChildOfClass("Humanoid") or nil end

local ROOT_NAMES = {"HumanoidRootPart", "Torso", "UpperTorso", "LowerTorso", "Head"}
function Ren.GetRoot(model)
    if not model then return nil end
    if model:IsA("BasePart") then return model end
    for _, name in ipairs(ROOT_NAMES) do
        local part = model:FindFirstChild(name)
        if part and part:IsA("BasePart") then return part end
    end
    if model:IsA("Model") and model.PrimaryPart then return model.PrimaryPart end
    return model:FindFirstChildWhichIsA("BasePart", true)
end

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
    return humanoid.Health > 0 and humanoid:GetState() ~= Enum.HumanoidStateType.Dead
end

function Ren.LocalCharacter() return Ren.LocalPlayer.Character end
function Ren.LocalHumanoid() return Ren.GetHumanoid(Ren.LocalPlayer.Character) end
function Ren.LocalRoot()
    local character = Ren.LocalPlayer.Character
    return character and (character:FindFirstChild("HumanoidRootPart") or Ren.GetRoot(character)) or nil
end

-- Neutral players are free-for-all; TeamColor covers games without Team instances.
function Ren.SameTeam(a, b)
    if not a or not b or a == b then return a == b end
    if a.Neutral or b.Neutral then return false end
    if a.Team ~= nil and b.Team ~= nil then return a.Team == b.Team end
    return a.TeamColor == b.TeamColor
end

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

function Ren.FindPlayer(query)
    query = tostring(query or ""):match("^%s*(.-)%s*$"):lower()
    if query == "" then return nil end
    for _, player in ipairs(Players:GetPlayers()) do
        if player.Name:lower() == query or player.DisplayName:lower() == query then return player end
    end
    for _, player in ipairs(Players:GetPlayers()) do
        if player.Name:lower():find(query, 1, true) or player.DisplayName:lower():find(query, 1, true) then return player end
    end
    return nil
end

--==============================================================================
-- Targets {Key, Model, Player, Name, Root, Humanoid, Kind, Data}
--==============================================================================
local Targets = {}
Ren.Targets = Targets

function Targets.Make(model, player, kind, data)
    if not model then return nil end
    return {
        Key = model, Model = model, Player = player, Name = player and player.Name or model.Name,
        Root = Ren.GetRoot(model), Humanoid = model:FindFirstChildOfClass("Humanoid"),
        Kind = kind or (player and "Player" or "Model"), Data = data,
    }
end

function Targets.Players(options)
    options = options or {}
    local getCharacter = options.GetCharacter or Ren.GetCharacter
    return function()
        local list = {}
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= Ren.LocalPlayer or options.IncludeLocal then
                local model = getCharacter(player)
                if model and model.Parent then
                    local target = Targets.Make(model, player, "Player")
                    if target.Root then list[#list + 1] = target end
                end
            end
        end
        return list
    end
end

function Targets.Folder(folders, options)
    options = options or {}
    return function()
        local roots = type(folders) == "function" and folders() or folders
        if typeof(roots) == "Instance" then roots = {roots} end
        local list = {}
        for _, folder in ipairs(roots or {}) do
            if folder and folder.Parent then
                for _, child in ipairs(options.Recursive and folder:GetDescendants() or folder:GetChildren()) do
                    if (child:IsA("Model") or child:IsA("BasePart")) and (not options.Filter or options.Filter(child)) then
                        local target = Targets.Make(child, Players:GetPlayerFromCharacter(child), options.Kind or "Model")
                        if target.Root then list[#list + 1] = target end
                    end
                end
            end
        end
        return list
    end
end

function Targets.Cache(provider, seconds)
    seconds = seconds or 0.016
    local stamp, cached = -1, {}
    return function()
        local now = os.clock()
        if now - stamp >= seconds then
            stamp = now
            local ok, list = pcall(provider)
            cached = ok and type(list) == "table" and list or {}
        end
        return cached
    end
end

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

-- Ren.IsVisible(position, {Target = Model, Ignore = {...}, PassThrough = bool, Origin = Vector3, Rays = 1|4})
function Ren.IsVisible(position, options)
    options = options or {}
    local camera = workspace.CurrentCamera
    local origin = options.Origin or (camera and camera.CFrame.Position)
    if not origin then return false end
    local ignore = {camera}
    if Ren.LocalPlayer.Character then ignore[#ignore + 1] = Ren.LocalPlayer.Character end
    for _, extra in ipairs(options.Ignore or {}) do ignore[#ignore + 1] = extra end
    if castClear(origin, position, ignore, options.Target, options.PassThrough) then return true end
    if (options.Rays or 1) > 1 then
        for _, offset in ipairs({Vector3.new(0.5, 0, 0), Vector3.new(-0.5, 0, 0), Vector3.new(0, 0.5, 0)}) do
            if castClear(origin, position + offset, ignore, options.Target, options.PassThrough) then return true end
        end
    end
    return false
end

--==============================================================================
-- Profiles: how a game works, shared by ESP, Aimbot, ThreatWatch...
--   Ren.Profile({
--       GetCharacter = fn(player) -> Model           where characters live
--       GetTargets   = fn() -> {Target}               custom target list (hitboxes, viewmodels, NPCs)
--       TeamMode     = "Team"|"TeamColor"|"None"|"Custom",  IsTeammate = fn(player, target) -> bool
--       FriendMode   = "Roblox"|"Custom",                  IsFriend   = fn(player) -> bool
--       AliveMode    = "Humanoid"|"Custom",                IsAlive    = fn(target) -> bool
--       AimParts     = {"Head", ...},  AimPartMode = "Child"|"Recursive"|"Custom",  GetAimPart = fn(target, names)
--       WallMode     = "Raycast"|"PassThrough"|"Custom", WallRays = 1|4, WallIgnore = fn() -> {Instance}, IsVisible = fn(target, part)
--       GetHealth = fn(target) -> hp, max     GetColor = fn(target) -> Color3     GetName / GetInfo = fn(target) -> string
--       GetEmphasis = fn(target) -> Color3    DistanceFrom = "Character"|"Camera"
--   })
--==============================================================================
local Profile = {}
Profile.__index = Profile
Ren.ProfileClass = Profile

local PROFILE_DEFAULTS = {
    TeamMode = "Team", FriendMode = "Roblox", AliveMode = "Humanoid",
    AimParts = {"Head", "HumanoidRootPart"}, AimPartMode = "Child",
    WallMode = "Raycast", WallRays = 1, DistanceFrom = "Character",
}

function Ren.Profile(definition)
    if getmetatable(definition) == Profile then return definition end
    local profile = setmetatable({}, Profile)
    for k, v in pairs(PROFILE_DEFAULTS) do profile[k] = v end
    for k, v in pairs(definition or {}) do profile[k] = v end
    if not profile.GetTargets then
        profile.GetTargets = Targets.Cache(Targets.Players({GetCharacter = profile.GetCharacter}))
    end
    return profile
end

-- Copy of this profile with some fields replaced (e.g. same game, other target list).
function Profile:Extend(overrides)
    local definition = {}
    for k, v in pairs(self) do definition[k] = v end
    for k, v in pairs(overrides or {}) do definition[k] = v end
    if overrides and overrides.GetTargets == nil and overrides.GetCharacter then definition.GetTargets = nil end
    return Ren.Profile(definition)
end

function Profile:Targets()
    local ok, list = pcall(self.GetTargets)
    return ok and type(list) == "table" and list or {}
end

function Profile:Character(player)
    if self.GetCharacter then
        local ok, model = pcall(self.GetCharacter, player)
        return ok and model or nil
    end
    return player and player.Character
end

function Profile:Teammate(player, target)
    if not player or player == Ren.LocalPlayer then return false end
    local mode = self.TeamMode
    if mode == "Custom" and self.IsTeammate then
        local ok, result = pcall(self.IsTeammate, player, target)
        return ok and result == true
    elseif mode == "None" then
        return false
    elseif mode == "TeamColor" then
        return not player.Neutral and player.TeamColor == Ren.LocalPlayer.TeamColor
    end
    return Ren.SameTeam(player, Ren.LocalPlayer)
end

function Profile:Friend(player)
    if not player then return false end
    if self.FriendMode == "Custom" and self.IsFriend then
        local ok, result = pcall(self.IsFriend, player)
        return ok and result == true
    end
    return Ren.IsFriend(player)
end

function Profile:Alive(target)
    if self.AliveMode == "Custom" and self.IsAlive then
        local ok, result = pcall(self.IsAlive, target)
        return ok and result == true
    end
    return Ren.IsAlive(target.Model)
end

function Profile:AimPart(target, names)
    names = names or self.AimParts
    if self.AimPartMode == "Custom" and self.GetAimPart then
        local ok, part = pcall(self.GetAimPart, target, names)
        if ok and typeof(part) == "Instance" then return part end
        return nil
    end
    local part = Ren.FindPart(target.Model, names, self.AimPartMode == "Recursive")
    return part or target.Root
end

function Profile:Visible(target, part)
    if self.WallMode == "Custom" and self.IsVisible then
        local ok, result = pcall(self.IsVisible, target, part)
        return ok and result == true
    end
    local ignore
    if self.WallIgnore then
        local ok, list = pcall(self.WallIgnore)
        ignore = ok and list or nil
    end
    return Ren.IsVisible(part.Position, {
        Target = target.Model, Ignore = ignore, PassThrough = self.WallMode == "PassThrough", Rays = self.WallRays,
    })
end

function Profile:Health(target)
    if self.GetHealth then
        local ok, hp, max = pcall(self.GetHealth, target)
        if ok and hp then return hp, max or 100 end
    end
    local humanoid = target.Humanoid
    if humanoid and humanoid.Parent then return humanoid.Health, humanoid.MaxHealth end
    return nil
end

local function call(fn, ...)
    if not fn then return nil end
    local ok, result = pcall(fn, ...)
    return ok and result or nil
end
function Profile:Color(target) return call(self.GetColor, target) end
function Profile:Name(target) return call(self.GetName, target) or target.Name end
function Profile:Info(target) return call(self.GetInfo, target) end
function Profile:Emphasis(target) return call(self.GetEmphasis, target) end

function Profile:Origin()
    if self.DistanceFrom == "Character" then
        local root = Ren.LocalRoot()
        if root then return root.Position end
    end
    local camera = workspace.CurrentCamera
    return camera and camera.CFrame.Position or Vector3.zero
end

-- Shared filtering for every feature. checks = {AliveCheck, TeamCheck, FriendCheck, Ignore = {names}, Filter = fn}
function Profile:Allows(target, checks)
    if not target or not target.Root or not target.Root.Parent then return false end
    if checks.AliveCheck ~= false and not self:Alive(target) then return false end
    local player = target.Player
    if player then
        if checks.Ignore and table.find(checks.Ignore, player.Name) then return false end
        if checks.TeamCheck and self:Teammate(player, target) then return false end
        if checks.FriendCheck and self:Friend(player) then return false end
    end
    if checks.Filter then
        local ok, result = pcall(checks.Filter, target)
        if not ok or result == false then return false end
    end
    return true
end

Ren.DefaultProfile = Ren.Profile({})

--==============================================================================
-- Feature base class. Modules: local M = Ren.Module("Name", {Version, Defaults})
--   hooks: Init, OnEnable, OnDisable, OnSet(key, value, old), OnDestroy, Controls(container, spec)
--==============================================================================
local Feature = {}
Feature.__index = Feature
Ren.Feature = Feature

function Feature:Enable()
    if self.Enabled or self.Destroyed then return self end
    self.Enabled = true
    if self.OnEnable then
        local ok, err = pcall(self.OnEnable, self)
        if not ok then
            Ren.Warn(self.Name .. ":Enable failed:", err)
            self.Enabled = false
            self.Active:Clean()
            self.Changed:Fire("Enabled", false, false)
            return self, err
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
function Feature:Toggle() return self:SetEnabled(not self.Enabled) end
function Feature:IsEnabled() return self.Enabled == true end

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

-- Default UI: one toggle (with optional keybind). Modules override Controls for richer UIs.
function Feature:Controls(container, spec)
    spec = spec or {}
    return {Toggle = Ren.UI.FeatureToggle(container, self, spec)}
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
        self.Enabled, self.Destroyed = false, false
        self.Maid = Maid.new()     -- instance lifetime
        self.Active = Maid.new()   -- cleaned on every Disable
        self.Changed = Signal.new()
        local startEnabled = false
        if type(options) == "table" then
            for k, v in pairs(options) do
                if k == "Enabled" then startEnabled = v == true else self.Options[k] = v end
            end
        end
        if class.Defaults.Profile ~= nil then
            self.Options.Profile = self.Options.Profile and Ren.Profile(self.Options.Profile) or Ren.DefaultProfile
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

--==============================================================================
-- Notifications
--==============================================================================
function Ren.Notify(library, title, content, duration, extra)
    if type(library) == "table" and type(library.Notify) == "function" then
        local payload = {Title = title, Content = content, Duration = duration or 3}
        for k, v in pairs(extra or {}) do payload[k] = v end
        if pcall(library.Notify, library, payload) then return end
    end
    pcall(function()
        Services.StarterGui:SetCore("SendNotification", {Title = tostring(title), Text = tostring(content), Duration = duration or 3})
    end)
end

--==============================================================================
-- UI: RenLib loader (compiled once per game session, source cached on disk)
--==============================================================================
local UI = {}
Ren.UI = UI
UI.Candidates = {
    {Name = "RenLib", Url = "https://raw.githubusercontent.com/xsakyx/RobloxUILib/main/RenLib.lua"},
    {Name = "RenLib Legacy", Url = "https://raw.githubusercontent.com/xsakyx/RobloxUILib/main/RenLibLegacy.lua"},
}
UI.FlagPrefix = ""

local chunks = rawget(Env, "__RenCoreChunks") or {}
rawset(Env, "__RenCoreChunks", chunks)

-- Compiles a remote library once per session; later calls reuse the compiled chunk.
local loadingChunks = {}
function UI.Chunk(candidate)
    local started = os.clock()
    while loadingChunks[candidate.Url] and os.clock() - started < 30 do task.wait() end -- warmup in flight
    local chunk = chunks[candidate.Url]
    if chunk then return chunk end
    loadingChunks[candidate.Url] = true
    local ok, source = Ren.Fetch(candidate.Url, "Libraries/" .. candidate.Name)
    local compiled, err
    if ok then compiled, err = Ren.Compile(source, "@" .. candidate.Name) end
    loadingChunks[candidate.Url] = nil
    if not ok then return nil, "fetch: " .. tostring(source) end
    if not compiled then return nil, "compile: " .. tostring(err) end
    chunks[candidate.Url] = compiled
    return compiled
end

-- The button instance behind a RenLib control (for press / release events).
function UI.ButtonOf(control)
    local holder = type(control) == "table" and control.Holder
    return holder and holder:FindFirstChildWhichIsA("GuiButton", true) or nil
end

-- Starts downloading/compiling RenLib in the background (hub and key system use this).
function UI.Warmup()
    task.spawn(function() pcall(UI.Chunk, UI.Candidates[1]) end)
end

-- Keeps older RenLib builds compatible with the keybind helpers older scripts used.
function UI.Prepare(library)
    if type(library) ~= "table" then return library end
    if type(library.IsCapturingKeybind) ~= "function" then
        function library:IsCapturingKeybind() return false end
    end
    return library
end

function UI.Load(options)
    options = options or {}
    local failures = {}
    for _, candidate in ipairs(options.Candidates or UI.Candidates) do
        local chunk, err = UI.Chunk(candidate)
        if chunk then
            local ok, library = pcall(chunk)
            if ok and type(library) == "table" and type(library.CreateWindow) == "function" then
                return UI.Prepare(library)
            end
            failures[#failures + 1] = candidate.Name .. " execute: " .. tostring(library)
            chunks[candidate.Url] = nil
        else
            failures[#failures + 1] = candidate.Name .. " " .. tostring(err)
        end
    end
    local message = table.concat(failures, " | ")
    Ren.Warn("UI library failed:", message)
    return nil, message
end

-- session destroyed -> library unloads; library unloaded (window X) -> session destroyed.
function UI.Attach(library, session)
    if type(library) ~= "table" or not session then return library end
    session:Give(function()
        if not library.Unloaded then pcall(library.Unload, library, "session cleanup") end
    end)
    if type(library.OnUnload) == "function" then
        pcall(library.OnUnload, library, function() task.defer(function() session:Destroy() end) end)
    else
        local original = library.Unload
        library.Unload = function(self, ...)
            local result = original(self, ...)
            task.defer(function() session:Destroy() end)
            return result
        end
    end
    return library
end

function UI.Start(session, options)
    local library, err = UI.Load(options)
    if not library then error("[RenCore] RenLib failed to load: " .. tostring(err), 2) end
    UI.Library = library
    UI.FlagPrefix = session and (session.Name .. "_") or ""
    return UI.Attach(library, session)
end

-- RenLib multi-dropdown value (map or array) -> sorted array.
function UI.Selected(value)
    local list = {}
    if type(value) == "table" then
        for k, v in pairs(value) do
            if type(k) == "number" then list[#list + 1] = v elseif v == true then list[#list + 1] = k end
        end
    elseif value ~= nil then
        list[1] = value
    end
    table.sort(list, function(a, b) return tostring(a) < tostring(b) end)
    return list
end

function UI.Flag(spec, suffix)
    if spec and spec.Flag == false then return nil end
    return ((spec and spec.Flag) or UI.FlagPrefix) .. suffix
end

-- Toggle bound to feature:SetEnabled, kept in sync when the feature stops by itself.
--   spec = {Name, Description, Flag, Default, Keybind = "F" | {Default, Mode}, OnChanged = fn(v)}
function UI.FeatureToggle(container, feature, spec)
    spec = spec or {}
    local keybind = spec.Keybind
    if type(keybind) == "string" then keybind = {Default = keybind, Mode = "Toggle"} end
    local toggle
    toggle = container:CreateToggle({
        Name = spec.Name or feature.Name, Description = spec.Description, Tooltip = spec.Tooltip,
        Flag = UI.Flag(spec, feature.Name .. "Enabled"), Default = spec.Default == true, Keybind = keybind,
        Callback = function(value)
            local _, err = feature:SetEnabled(value)
            if value and not feature.Enabled then
                task.defer(function() pcall(toggle.Set, toggle, false, true) end)
                if err and UI.Library then Ren.Notify(UI.Library, spec.Name or feature.Name, (tostring(err):gsub("^.-:%d+: ", "")), 3) end
            end
            if spec.OnChanged then task.spawn(spec.OnChanged, feature.Enabled) end
        end,
    })
    feature.Maid:Give(feature.Changed:Connect(function(key, value)
        if key == "Enabled" and toggle:Get() ~= value then pcall(toggle.Set, toggle, value, true) end
    end))
    return toggle
end

-- Option controls bound to feature options (map converts UI value -> option value).
function UI.Slider(container, feature, key, spec)
    local map = spec.Map
    return container:CreateSlider({
        Name = spec.Name, Description = spec.Description, Min = spec.Min, Max = spec.Max, Step = spec.Step or 1,
        Suffix = spec.Suffix, Default = spec.Default, Flag = UI.Flag(spec, feature.Name .. key),
        Callback = function(value) feature:Set(key, map and map(value) or value) end,
    })
end

function UI.Check(container, feature, key, spec)
    local map = spec.Map
    return container:CreateToggle({
        Name = spec.Name, Description = spec.Description, Tooltip = spec.Tooltip, Default = spec.Default == true,
        Flag = UI.Flag(spec, feature.Name .. key),
        Callback = function(value) feature:Set(key, map and map(value) or value) end,
    })
end

function UI.Color(container, feature, key, spec)
    return container:CreateColorPicker({
        Name = spec.Name, Default = spec.Default or feature:Get(key), Flag = UI.Flag(spec, feature.Name .. key),
        Callback = function(value) feature:Set(key, value) end,
    })
end

function UI.Choice(container, feature, key, spec)
    local map = spec.Map
    local create = spec.Segmented and container.CreateSegmented or container.CreateDropdown
    return create(container, {
        Name = spec.Name, Description = spec.Description, Values = spec.Values, Default = spec.Default,
        Flag = UI.Flag(spec, feature.Name .. key),
        Callback = function(value) feature:Set(key, map and map(value) or value) end,
    })
end

-- Container that only shows while a toggle is on (falls back to the container itself).
function UI.Group(container, toggle)
    if type(container.CreateDependencyBox) == "function" then
        local ok, box = pcall(container.CreateDependencyBox, container, {Toggle = toggle})
        if ok and box then return box end
    end
    return container
end

rawset(Env, "RenCore", Ren)
return Ren
