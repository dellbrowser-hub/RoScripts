-- RenCore Script Maker — UNC-S v1
-- A developer workbench inside the game: a sandboxed executor whose effects can be undone with
-- one click (Clean Scripts), a RenCore script generator, snippets, saved files and dev tools
-- (Infinite Yield, Dex, remote spies...). Runs next to other RenCore scripts (RenLib multi-script).

local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("ScriptMaker")
Ren.UI.Warmup()
local Env = (getgenv and getgenv()) or _G
local FOLDER = "RenCore/ScriptMaker"

--==============================================================================
-- Dev tools (edit this list to add more)
--==============================================================================
local TOOLS = {
    {Name = "Infinite Yield", Detail = "Admin commands", Url = "https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source"},
    {Name = "Dex++", Detail = "Explorer + properties", Url = "https://github.com/AZYsGithub/DexPlusPlus/releases/latest/download/out.lua"},
    {Name = "Dex (Moon)", Detail = "Classic explorer", Url = "https://raw.githubusercontent.com/infyiff/backup/main/dex.lua"},
    {Name = "Dark Dex V3", Detail = "Dark themed explorer", Url = "https://raw.githubusercontent.com/Babyhamsta/RBLX_Scripts/main/Universal/BypassedDarkDexV3.lua"},
    {Name = "SimpleSpy", Detail = "Remote spy", Url = "https://raw.githubusercontent.com/78n/SimpleSpy/main/SimpleSpySource.lua"},
    {Name = "Hydroxide", Detail = "Remote spy, upvalue / constant scanner", Code = [[
local function webImport(file)
    return loadstring(game:HttpGetAsync(("https://raw.githubusercontent.com/Upbolt/Hydroxide/revision/%s.lua"):format(file)), file .. ".lua")()
end
webImport("init")
webImport("ui/main")]]},
    {Name = "GUI Dumper", Detail = "RenCore: GUI -> LocalScript", Url = Ren.Repository .. "/Scripts/UIDumperAlpha.lua"},
    {Name = "Parkour Recorder", Detail = "RenCore: record / replay runs", Url = Ren.Repository .. "/Scripts/ParkourRecorder.lua"},
}

--==============================================================================
-- Sandbox: tracks what sandboxed code creates so Clean Scripts can undo it
--==============================================================================
local Sandbox = {Instances = {}, Drawings = {}, Threads = {}, Connections = {}, Globals = {}, Sessions = {}, Runs = 0}
local Output -- set once the console exists

local function track(list, value) list[#list + 1] = value return value end

local SandboxEnv
local function isSandboxed()
    for level = 3, 7 do
        local ok, env = pcall(getfenv, level)
        if not ok then break end
        if env == SandboxEnv then return true end
    end
    return false
end

local function trackThreads(lib)
    local proxy = setmetatable({}, {__index = lib})
    for _, name in ipairs({"spawn", "defer", "delay"}) do
        if type(lib[name]) == "function" then
            proxy[name] = function(...) return track(Sandbox.Threads, lib[name](...)) end
        end
    end
    return proxy
end

local function buildEnv()
    local real = (getfenv and getfenv(0)) or _G
    local env = setmetatable({}, {__index = function(_, key)
        local value = Env[key]
        if value == nil then value = real[key] end
        return value
    end})
    local function emit(kind, ...)
        local parts = {}
        for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
        if Output then Output(kind, table.concat(parts, " ")) end
    end
    env.print = function(...) emit("print", ...) print(...) end
    env.warn = function(...) emit("warn", ...) warn(...) end
    env.Instance = setmetatable({new = function(class, parent)
        local object = Instance.new(class)
        if parent then object.Parent = parent end
        return track(Sandbox.Instances, object)
    end}, {__index = Instance})
    if type(Drawing) == "table" then
        env.Drawing = setmetatable({new = function(class) return track(Sandbox.Drawings, Drawing.new(class)) end}, {__index = Drawing})
    end
    env.task = trackThreads(task)
    env.spawn = function(fn, ...) local thread = task.spawn(fn, ...) return track(Sandbox.Threads, thread) end
    env.delay = function(t, fn, ...) return track(Sandbox.Threads, task.delay(t, fn, ...)) end
    env.loadstring = function(source, name)
        local chunk, err = loadstring(source, name)
        if chunk and setfenv then setfenv(chunk, env) end
        return chunk, err
    end
    env.getgenv = function() return Env end
    env.getfenv = function(target) if target == nil or target == 1 then return env end return getfenv(target) end
    return env
end

-- Signal hook: every :Connect / :Once made from sandboxed code is tracked.
local signalHooked, originalIndex = false, nil
local function hookSignals()
    if signalHooked or type(hookmetamethod) ~= "function" then return end
    local wrap = type(newcclosure) == "function" and newcclosure or function(f) return f end
    local ok = pcall(function()
        originalIndex = hookmetamethod(game.Changed, "__index", wrap(function(self, key)
            local value = originalIndex(self, key)
            if (key == "Connect" or key == "Once" or key == "connect" or key == "ConnectParallel") and SandboxEnv and isSandboxed() then
                return function(signal, ...) return track(Sandbox.Connections, value(signal, ...)) end
            end
            return value
        end))
    end)
    signalHooked = ok and originalIndex ~= nil
end

local function unhookSignals()
    if signalHooked and originalIndex then pcall(hookmetamethod, game.Changed, "__index", originalIndex) end
    signalHooked = false
end
Session:Give(unhookSignals)

local function snapshot()
    if Sandbox.Runs > 0 then return end
    for key in pairs(Env) do Sandbox.Globals[key] = true end
    for name in pairs(rawget(Env, "__RenCoreSessions") or {}) do Sandbox.Sessions[name] = true end
end

function Sandbox.Run(source, name)
    SandboxEnv = SandboxEnv or buildEnv()
    hookSignals()
    snapshot()
    Sandbox.Runs += 1
    local chunk, err = loadstring(source, "@" .. (name or "sandbox"))
    if not chunk then return false, err end
    if setfenv then setfenv(chunk, SandboxEnv) end
    return pcall(chunk)
end

function Sandbox.Clean()
    local counts = {#Sandbox.Connections, #Sandbox.Threads, #Sandbox.Drawings, #Sandbox.Instances}
    for _, connection in ipairs(Sandbox.Connections) do pcall(function() connection:Disconnect() end) end
    for _, thread in ipairs(Sandbox.Threads) do if type(thread) == "thread" then pcall(task.cancel, thread) end end
    for _, drawing in ipairs(Sandbox.Drawings) do pcall(function() drawing:Remove() end) end
    for i = #Sandbox.Instances, 1, -1 do pcall(function() Sandbox.Instances[i]:Destroy() end) end
    local sessions = rawget(Env, "__RenCoreSessions") or {}
    for name, session in pairs(sessions) do
        if not Sandbox.Sessions[name] and name ~= "ScriptMaker" then pcall(session.Destroy, session) end
    end
    local globals = 0
    for key in pairs(Env) do
        if not Sandbox.Globals[key] and key ~= "RenCore" and not tostring(key):find("^__RenCore") and not tostring(key):find("^__RenLib") then
            pcall(function() Env[key] = nil end)
            globals += 1
        end
    end
    pcall(function()
        local camera = workspace.CurrentCamera
        camera.CameraType = Enum.CameraType.Custom
        local humanoid = Ren.LocalHumanoid()
        if humanoid then camera.CameraSubject = humanoid end
    end)
    Sandbox.Instances, Sandbox.Drawings, Sandbox.Threads, Sandbox.Connections = {}, {}, {}, {}
    Sandbox.Globals, Sandbox.Sessions, Sandbox.Runs = {}, {}, 0
    return ("%d connections, %d threads, %d drawings, %d instances, %d globals"):format(counts[1], counts[2], counts[3], counts[4], globals)
end

--==============================================================================
-- Generator: builds a RenCore script skeleton from picked features
--==============================================================================
local FEATURES = {
    {Key = "ESP", Module = "Universal/ESP", Code = [[
local PlayerESP = Session:Give(ESP.new({Profile = Profile, Modes = {"Box", "Name", "Distance", "HealthBar"}}))
PlayerESP:Controls(Visuals:CreateSection({Name = "ESP", Side = "Left"}), {Keybind = "F2", Checks = {"Team"}})]]},
    {Key = "Aimbot", Module = "Universal/Aimbot", Code = [[
local Aim = Session:Give(Aimbot.new({Profile = Profile, FOV = 150, Smoothness = 0.25}))
Aim:Controls(Combat:CreateSection({Name = "Aimbot", Side = "Left"}), {Keybind = "X", Parts = {"Head", "HumanoidRootPart"}, Checks = {"Wall", "Team"}})]]},
    {Key = "Fly", Module = "Universal/Fly", Code = [[
local Flight = Session:Give(Fly.new({Speed = 60}))
Flight:Controls(Movement:CreateSection({Name = "Fly", Side = "Left"}), {Keybind = "F"})]]},
    {Key = "Noclip", Module = "Universal/Noclip", Code = [[
local NoclipFeature = Session:Give(Noclip.new())
NoclipFeature:Controls(Movement:CreateSection({Name = "Noclip", Side = "Right"}), {Keybind = "N"})]]},
    {Key = "Humanoid", Module = "Universal/Humanoid", Code = [[
local Stats = Session:Give(Humanoid.new({WalkSpeed = 16, JumpPower = 50, Enabled = true}))
Stats:Controls(Movement:CreateSection({Name = "Character", Side = "Left"}), {Stats = {"WalkSpeed", "JumpPower"}})]]},
    {Key = "Lighting", Module = "Universal/Lighting", Code = [[
local Fullbright = Session:Give(Lighting.new({Preset = "Fullbright"}))
Fullbright:Controls(Visuals:CreateSection({Name = "World", Side = "Right"}), {Name = "Fullbright"})]]},
    {Key = "AntiAFK", Module = "Universal/AntiAFK", Code = [[
local AFK = Session:Give(AntiAFK.new({Method = "Both"}))
AFK:Controls(Movement:CreateSection({Name = "Misc", Side = "Right"}), {Name = "Anti-AFK"})]]},
}

local function generate(name, picked)
    local modules, names, bodies = {}, {}, {}
    for _, feature in ipairs(FEATURES) do
        if picked[feature.Key] then
            modules[#modules + 1] = '"' .. feature.Module .. '"'
            names[#names + 1] = feature.Key
            bodies[#bodies + 1] = feature.Code
        end
    end
    local session = (name ~= "" and name or "MyScript"):gsub("[^%w]", "")
    return table.concat({
        "-- " .. session .. " — RenCore UNC-S v1 (generated by the Script Maker)",
        'local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("' .. Ren.CoreUrl .. '"), "@RenCore/Core")()',
        'local Session = Ren.Session("' .. session .. '")',
        "Ren.UI.Warmup()",
        #names > 0 and ("local " .. table.concat(names, ", ") .. " = Ren.ImportAll(" .. table.concat(modules, ", ") .. ")") or "",
        "local RenLib = Ren.UI.Start(Session)",
        "",
        "-- Describe the game once; every feature reads it (see SCRIPTING.md > Profiles).",
        "local Profile = Ren.Profile({",
        "    -- GetCharacter = function(player) return workspace:FindFirstChild(player.Name) end,",
        "    -- TeamMode = \"Custom\", IsTeammate = function(player) return false end,",
        "    AimParts = {\"Head\", \"HumanoidRootPart\"},",
        "})",
        "",
        'local Window = RenLib:CreateWindow({Name = "' .. session .. '", Subtitle = "RenCore"})',
        'local Combat = Window:CreateTab({Name = "Combat", Icon = "Dashboard"})',
        'local Visuals = Window:CreateTab({Name = "Visuals", Icon = "Glass"})',
        'local Movement = Window:CreateTab({Name = "Movement", Icon = "Play"})',
        "",
        table.concat(bodies, "\n\n"),
        "",
    }, "\n")
end

local SNIPPETS = {
    {"Print my position", "print(game.Players.LocalPlayer.Character.HumanoidRootPart.Position)"},
    {"List remotes", [[for _, r in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do
    if r:IsA("RemoteEvent") or r:IsA("RemoteFunction") then print(r.ClassName, r:GetFullName()) end
end]]},
    {"Children of workspace", "for _, child in ipairs(workspace:GetChildren()) do print(child.ClassName, child.Name) end"},
    {"Hook a remote (namecall)", [[local old
old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
    if getnamecallmethod() == "FireServer" then print("FireServer", self:GetFullName(), ...) end
    return old(self, ...)
end))]]},
    {"Loop every second", "while task.wait(1) do\n    print(os.clock())\nend"},
}

--==============================================================================
-- UI (RenLib)
--==============================================================================
local RenLib = Ren.UI.Start(Session)
local Window = RenLib:CreateWindow({Name = "Script Maker", Subtitle = "Sandboxed executor + dev tools"})
local function notify(title, content, kind) RenLib:Notify({Title = title, Content = content, Duration = 3, Type = kind}) end

-- Executor
local ExecutorTab = Window:CreateTab({Name = "Executor", Icon = "Edit"})
local EditorSection = ExecutorTab:CreateSection({Name = "Editor", Side = "Full"})
if RenLib.MultipleScripts == false then
    EditorSection:CreateCallout({Type = "Warning", Content = "\"Multiple scripts at once\" is off in Settings > Interface: "
        .. "a test script that opens RenLib will close the Script Maker."})
end
local Editor = EditorSection:CreateInput({Name = "Script", MultiLine = true, Height = 280, Finished = false,
    Placeholder = "-- write or paste a script here"})
local ConsoleSection = ExecutorTab:CreateSection({Name = "Output", Side = "Full"})
local Console = ConsoleSection:CreateLogConsole({MaxLines = 300})

Output = function(kind, message)
    if kind == "warn" then Console:Warn(message)
    elseif kind == "error" then Console:Error(message)
    elseif kind == "ok" then Console:Success(message)
    else Console:Log(message) end
end

local function editorText() return tostring(Editor:Get() or "") end
local function setEditor(code) pcall(Editor.Set, Editor, code, true) end

local function runSource(source, name, sandboxed)
    if source:match("^%s*$") then notify("Executor", "Nothing to run", "Warning") return end
    Console:Info("Running " .. name .. (sandboxed and " (sandboxed)" or " (raw)"))
    task.spawn(function()
        local ok, err
        if sandboxed then
            ok, err = Sandbox.Run(source, name)
        else
            local chunk, compileError = loadstring(source, "@" .. name)
            if chunk then ok, err = pcall(chunk) else ok, err = false, compileError end
        end
        if ok then Console:Success(name .. " finished") else Console:Error(tostring(err)) end
    end)
end

local Actions = ExecutorTab:CreateSection({Name = "Run", Side = "Left"})
Actions:CreateButton({Name = "Run (sandbox)", Primary = true, Description = "Everything it creates can be removed with Clean Scripts",
    Callback = function() runSource(editorText(), "sandbox", true) end})
Actions:CreateButton({Name = "Run (raw)", Description = "Runs normally, not tracked", Callback = function() runSource(editorText(), "raw", false) end})
Actions:CreateButton({Name = "Clean Scripts", Description = "Removes every GUI, drawing, loop, connection and global the sandbox created",
    Callback = function()
        local report = Sandbox.Clean()
        Console:Success("Cleaned: " .. report)
        notify("Sandbox", "Cleaned", "Success")
    end})

local EditorActions = ExecutorTab:CreateSection({Name = "Editor", Side = "Right"})
EditorActions:CreateButton({Name = "Copy Script", Callback = function()
    local clipboard = setclipboard or toclipboard
    notify("Editor", (clipboard and pcall(clipboard, editorText())) and "Copied" or "Clipboard unavailable")
end})
EditorActions:CreateButton({Name = "Clear Editor", Confirm = "Click again to clear", Callback = function() setEditor("") end})
EditorActions:CreateButton({Name = "Clear Output", Callback = function() Console:Clear() end})

-- Tools
local ToolsTab = Window:CreateTab({Name = "Tools", Icon = "Layers"})
local ToolsSection = ToolsTab:CreateSection({Name = "Dev Tools", Side = "Left"})
local ToolOptions = ToolsTab:CreateSection({Name = "Options", Side = "Right"})
local sandboxTools = true
ToolOptions:CreateToggle({Name = "Run tools in the sandbox", Description = "Clean Scripts also removes them", Default = true,
    Flag = "ScriptMaker_SandboxTools", Callback = function(v) sandboxTools = v end})
for _, tool in ipairs(TOOLS) do
    ToolsSection:CreateButton({Name = tool.Name, Description = tool.Detail, Callback = function()
        if tool.Code then runSource(tool.Code, tool.Name, sandboxTools) return end
        Console:Info("Downloading " .. tool.Name)
        task.spawn(function()
            local ok, source = Ren.HttpGet(tool.Url)
            if not ok then Console:Error(tool.Name .. ": " .. tostring(source)) notify(tool.Name, "Download failed", "Error") return end
            runSource(source, tool.Name, sandboxTools)
        end)
    end})
end

-- Generator
local GeneratorTab = Window:CreateTab({Name = "Generator", Icon = "Dashboard"})
local Builder = GeneratorTab:CreateSection({Name = "New Script", Side = "Left"})
local NameInput = Builder:CreateInput({Name = "Script Name", Placeholder = "BloxFruits", Finished = false})
local picked = {ESP = true, Aimbot = true}
for _, feature in ipairs(FEATURES) do
    Builder:CreateToggle({Name = feature.Key, Default = picked[feature.Key] == true, Callback = function(v) picked[feature.Key] = v end})
end
Builder:CreateButton({Name = "Generate Into Editor", Primary = true, Callback = function()
    setEditor(generate(tostring(NameInput:Get() or ""), picked))
    pcall(Window.SelectTab, Window, ExecutorTab)
    notify("Generator", "RenCore skeleton written to the editor", "Success")
end})

local Snippets = GeneratorTab:CreateSection({Name = "Snippets", Side = "Right"})
for _, snippet in ipairs(SNIPPETS) do
    Snippets:CreateButton({Name = snippet[1], Callback = function()
        local current = editorText()
        setEditor((current == "" and "" or (current .. "\n\n")) .. snippet[2])
        notify("Snippets", snippet[1] .. " added")
    end})
end

-- Files
local FilesTab = Window:CreateTab({Name = "Files", Icon = "Menu"})
local SaveSection = FilesTab:CreateSection({Name = "Save", Side = "Left"})
local OpenSection = FilesTab:CreateSection({Name = "Open", Side = "Right"})
local FileName = SaveSection:CreateInput({Name = "File Name", Placeholder = "my-script", Finished = false})

local function listFiles()
    local names = {}
    if type(listfiles) ~= "function" then return names end
    Ren.FS.Ensure(FOLDER)
    local ok, list = pcall(listfiles, FOLDER)
    for _, path in ipairs(ok and list or {}) do
        local name = tostring(path):match("([^/\\]+)%.lua$")
        if name then names[#names + 1] = name end
    end
    table.sort(names)
    return names
end

local selectedFile
local FileDropdown = OpenSection:CreateDropdown({Name = "File", Values = listFiles(), AllowNone = true, Default = nil,
    Callback = function(name) selectedFile = name end})
local function refreshFiles() pcall(FileDropdown.Refresh, FileDropdown, listFiles()) end

SaveSection:CreateButton({Name = "Save Editor", Primary = true, Callback = function()
    local name = tostring(FileName:Get() or ""):gsub("[^%w_%-]", "")
    if name == "" then notify("Files", "Type a file name", "Warning") return end
    if Ren.FS.Write(FOLDER .. "/" .. name .. ".lua", editorText()) then notify("Files", "Saved " .. name, "Success") refreshFiles()
    else notify("Files", "File writing is unavailable", "Error") end
end})
OpenSection:CreateButton({Name = "Open In Editor", Callback = function()
    if not selectedFile then notify("Files", "Pick a file first", "Warning") return end
    setEditor(Ren.FS.Read(FOLDER .. "/" .. selectedFile .. ".lua") or "")
    pcall(FileName.Set, FileName, selectedFile, true)
    pcall(Window.SelectTab, Window, ExecutorTab)
end})
OpenSection:CreateButton({Name = "Delete File", Confirm = "Click again to delete", Callback = function()
    if not selectedFile then return end
    Ren.FS.Delete(FOLDER .. "/" .. selectedFile .. ".lua")
    selectedFile = nil
    refreshFiles()
end})
OpenSection:CreateButton({Name = "Refresh", Callback = refreshFiles})

-- Home: live sandbox counters
local Live = Window:CreateDashboard({}):AddCard({Name = "Sandbox"})
local TrackedMetric = Live:CreateMetric({Name = "Tracked", Value = "0 objects"})
local RunsMetric = Live:CreateMetric({Name = "Sandboxed runs", Value = "0"})
Session:Give(Ren.Every(1, function()
    TrackedMetric:SetValue(("%d instances · %d connections · %d threads · %d drawings"):format(
        #Sandbox.Instances, #Sandbox.Connections, #Sandbox.Threads, #Sandbox.Drawings))
    RunsMetric:SetValue(tostring(Sandbox.Runs))
end, "ScriptMakerStats"))

Console:Success("Script Maker ready. Sandboxed runs are tracked; Clean Scripts undoes them.")
