-- RenCore Script Maker — UNC-S v1
-- A developer workbench inside the game: a sandboxed executor whose effects can be undone with
-- one click ("Clean Scripts"), a RenCore script generator, snippets, saved files and dev tools
-- (Infinite Yield, Dex, remote spies...).
--
-- It deliberately does NOT use RenLib: RenLib allows one copy at a time, so test scripts that
-- load RenLib would otherwise close the Script Maker.

local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("ScriptMaker")
local UserInputService = Ren.Services.UserInputService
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
        if not Sandbox.Globals[key] and key ~= "RenCore" and not tostring(key):find("^__RenCore") then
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
-- UI (standalone, dark, draggable)
--==============================================================================
local C = {
    Back = Color3.fromRGB(14, 14, 19), Panel = Color3.fromRGB(21, 21, 28), Field = Color3.fromRGB(28, 28, 37),
    Stroke = Color3.fromRGB(48, 48, 62), Text = Color3.fromRGB(235, 235, 245), Sub = Color3.fromRGB(150, 150, 165),
    Accent = Color3.fromRGB(96, 112, 255), Good = Color3.fromRGB(70, 200, 130), Warn = Color3.fromRGB(240, 190, 70), Bad = Color3.fromRGB(240, 90, 90),
}
local make = Ren.Instance
local function round(object, r) make("UICorner", {CornerRadius = UDim.new(0, r or 8)}, object) return object end
local function stroke(object) make("UIStroke", {Color = C.Stroke, Thickness = 1}, object) return object end
local function text(props, parent)
    props.BackgroundTransparency = props.BackgroundTransparency or 1
    props.Font = props.Font or Enum.Font.Gotham
    props.TextColor3 = props.TextColor3 or C.Text
    props.TextSize = props.TextSize or 13
    return make("TextLabel", props, parent)
end
local function button(label, color, parent, props)
    local b = make("TextButton", {Text = label, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.Text, BackgroundColor3 = color or C.Field,
        AutoButtonColor = true, Size = UDim2.fromOffset(110, 30)}, parent)
    for k, v in pairs(props or {}) do b[k] = v end
    return round(b, 7)
end

local Gui = Session:Give(Ren.ScreenGui("RenCoreScriptMaker", {DisplayOrder = 200}))
local Main = round(stroke(make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 460),
    BackgroundColor3 = C.Back}, Gui)), 12)
make("UIScale", {Scale = math.clamp(Ren.ViewportSize().X / 1150, 0.6, 1)}, Main)

local Top = make("Frame", {Size = UDim2.new(1, 0, 0, 42), BackgroundTransparency = 1}, Main)
text({Text = "Script Maker", Font = Enum.Font.GothamBold, TextSize = 16, Position = UDim2.fromOffset(16, 0), Size = UDim2.new(0, 200, 1, 0),
    TextXAlignment = Enum.TextXAlignment.Left}, Top)
local StatusText = text({Text = "Sandbox ready", TextColor3 = C.Sub, TextSize = 12, Position = UDim2.fromOffset(140, 0), Size = UDim2.new(1, -260, 1, 0),
    TextXAlignment = Enum.TextXAlignment.Left}, Top)
local Close = button("×", C.Field, Top, {Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, -38, 0, 7), TextSize = 18})
local Minimize = button("–", C.Field, Top, {Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, -72, 0, 7), TextSize = 18})

local TabBar = make("Frame", {Position = UDim2.fromOffset(12, 42), Size = UDim2.new(1, -24, 0, 30), BackgroundTransparency = 1}, Main)
make("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6)}, TabBar)
local Body = make("Frame", {Position = UDim2.fromOffset(12, 80), Size = UDim2.new(1, -24, 1, -92), BackgroundTransparency = 1}, Main)

local pages, tabButtons = {}, {}
local function page(name)
    local frame = make("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false}, Body)
    pages[name] = frame
    tabButtons[name] = button(name, C.Panel, TabBar, {Size = UDim2.fromOffset(104, 28)})
    tabButtons[name].MouseButton1Click:Connect(function()
        for n, p in pairs(pages) do
            p.Visible = n == name
            tabButtons[n].BackgroundColor3 = n == name and C.Accent or C.Panel
        end
    end)
    return frame
end

local function status(message, color)
    StatusText.Text = message
    StatusText.TextColor3 = color or C.Sub
end

-- Executor page
local Exec = page("Executor")
local EditorHolder = round(stroke(make("ScrollingFrame", {Size = UDim2.new(1, 0, 0.6, -6), BackgroundColor3 = C.Panel, ScrollBarThickness = 5,
    AutomaticCanvasSize = Enum.AutomaticSize.XY, CanvasSize = UDim2.new()}, Exec)), 8)
local Editor = make("TextBox", {Size = UDim2.new(1, -12, 1, -8), Position = UDim2.fromOffset(8, 4), AutomaticSize = Enum.AutomaticSize.XY,
    BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 14, TextColor3 = C.Text, MultiLine = true, ClearTextOnFocus = false,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, PlaceholderText = "-- write or paste a script here",
    PlaceholderColor3 = C.Sub, Text = ""}, EditorHolder)

local Buttons = make("Frame", {Position = UDim2.new(0, 0, 0.6, 2), Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1}, Exec)
make("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6)}, Buttons)
local RunSandbox = button("▶ Run (sandbox)", C.Accent, Buttons, {Size = UDim2.fromOffset(130, 30)})
local RunRaw = button("Run (raw)", C.Field, Buttons)
local CleanBtn = button("🧹 Clean Scripts", C.Bad, Buttons, {Size = UDim2.fromOffset(130, 30)})
local ClearBtn = button("Clear Editor", C.Field, Buttons)
local CopyBtn = button("Copy", C.Field, Buttons, {Size = UDim2.fromOffset(70, 30)})

local ConsoleFrame = round(stroke(make("ScrollingFrame", {Position = UDim2.new(0, 0, 0.6, 38), Size = UDim2.new(1, 0, 0.4, -38),
    BackgroundColor3 = C.Panel, ScrollBarThickness = 5, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new()}, Exec)), 8)
make("UIListLayout", {Padding = UDim.new(0, 1)}, ConsoleFrame)
make("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 4)}, ConsoleFrame)
local lines = 0
Output = function(kind, message)
    lines += 1
    local color = kind == "warn" and C.Warn or kind == "error" and C.Bad or kind == "ok" and C.Good or C.Text
    text({Text = os.date("%H:%M:%S") .. "  " .. message, TextColor3 = color, Font = Enum.Font.Code, TextSize = 12, Size = UDim2.new(1, -12, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = lines}, ConsoleFrame)
    local children = ConsoleFrame:GetChildren()
    if #children > 202 then
        for _, child in ipairs(children) do if child:IsA("TextLabel") then child:Destroy() break end end
    end
    ConsoleFrame.CanvasPosition = Vector2.new(0, 1e6)
end

local function runSource(source, name, sandboxed)
    if source:match("^%s*$") then status("Nothing to run", C.Warn) return end
    status("Running " .. (name or "script") .. "...")
    task.spawn(function()
        local ok, err
        if sandboxed then
            ok, err = Sandbox.Run(source, name)
        else
            local chunk, compileError = loadstring(source, "@" .. (name or "raw"))
            if chunk then ok, err = pcall(chunk) else ok, err = false, compileError end
        end
        if ok then
            status((name or "Script") .. " finished" .. (sandboxed and " (tracked)" or ""), C.Good)
        else
            status("Error, see the console", C.Bad)
            Output("error", tostring(err))
        end
    end)
end

RunSandbox.MouseButton1Click:Connect(function() runSource(Editor.Text, "sandbox", true) end)
RunRaw.MouseButton1Click:Connect(function() runSource(Editor.Text, "raw", false) end)
CleanBtn.MouseButton1Click:Connect(function()
    local report = Sandbox.Clean()
    Output("ok", "Cleaned: " .. report)
    status("Sandbox cleaned", C.Good)
end)
ClearBtn.MouseButton1Click:Connect(function() Editor.Text = "" end)
CopyBtn.MouseButton1Click:Connect(function()
    local clipboard = setclipboard or toclipboard
    if clipboard and pcall(clipboard, Editor.Text) then status("Copied", C.Good) else status("Clipboard unavailable", C.Warn) end
end)

-- Tools page
local ToolsPage = page("Tools")
local ToolList = make("ScrollingFrame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScrollBarThickness = 5,
    AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new()}, ToolsPage)
make("UIGridLayout", {CellSize = UDim2.new(0.5, -6, 0, 58), CellPadding = UDim2.fromOffset(8, 8)}, ToolList)
local sandboxTools = true
for _, tool in ipairs(TOOLS) do
    local card = round(stroke(make("TextButton", {Text = "", BackgroundColor3 = C.Panel, AutoButtonColor = true}, ToolList)), 8)
    text({Text = tool.Name, Font = Enum.Font.GothamBold, TextSize = 14, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 20),
        TextXAlignment = Enum.TextXAlignment.Left}, card)
    text({Text = tool.Detail, TextColor3 = C.Sub, TextSize = 12, Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -24, 0, 18),
        TextXAlignment = Enum.TextXAlignment.Left}, card)
    card.MouseButton1Click:Connect(function()
        if tool.Code then runSource(tool.Code, tool.Name, sandboxTools) return end
        status("Downloading " .. tool.Name .. "...")
        task.spawn(function()
            local ok, source = Ren.HttpGet(tool.Url)
            if not ok then status(tool.Name .. " download failed", C.Bad) Output("error", tool.Name .. ": " .. tostring(source)) return end
            runSource(source, tool.Name, sandboxTools)
        end)
    end)
end
local SandboxToolsToggle = round(make("TextButton", {Text = "Tools run in the sandbox: ON", Font = Enum.Font.GothamBold, TextSize = 12,
    TextColor3 = C.Text, BackgroundColor3 = C.Accent, LayoutOrder = 999}, ToolList), 8)
SandboxToolsToggle.MouseButton1Click:Connect(function()
    sandboxTools = not sandboxTools
    SandboxToolsToggle.Text = "Tools run in the sandbox: " .. (sandboxTools and "ON" or "OFF")
    SandboxToolsToggle.BackgroundColor3 = sandboxTools and C.Accent or C.Field
end)

-- Generator page
local Gen = page("Generator")
text({Text = "Pick features, name the script, then generate a RenCore skeleton into the editor.", TextColor3 = C.Sub,
    Size = UDim2.new(1, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Left}, Gen)
local NameBox = round(make("TextBox", {Position = UDim2.fromOffset(0, 26), Size = UDim2.new(0.5, 0, 0, 30), BackgroundColor3 = C.Field,
    Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = C.Text, PlaceholderText = "Script name (e.g. BloxFruits)", Text = "",
    PlaceholderColor3 = C.Sub, ClearTextOnFocus = false}, Gen), 7)
local Picks = make("Frame", {Position = UDim2.fromOffset(0, 66), Size = UDim2.new(1, 0, 0, 120), BackgroundTransparency = 1}, Gen)
make("UIGridLayout", {CellSize = UDim2.fromOffset(150, 30), CellPadding = UDim2.fromOffset(8, 8)}, Picks)
local picked = {ESP = true, Aimbot = true}
for _, feature in ipairs(FEATURES) do
    local b = button(feature.Key, picked[feature.Key] and C.Accent or C.Field, Picks)
    b.MouseButton1Click:Connect(function()
        picked[feature.Key] = not picked[feature.Key]
        b.BackgroundColor3 = picked[feature.Key] and C.Accent or C.Field
    end)
end
local GenerateBtn = button("Generate Into Editor", C.Good, Gen, {Position = UDim2.fromOffset(0, 196), Size = UDim2.fromOffset(180, 32)})
GenerateBtn.MouseButton1Click:Connect(function()
    Editor.Text = generate(NameBox.Text, picked)
    tabButtons.Executor.BackgroundColor3 = C.Accent
    for n, p in pairs(pages) do p.Visible = n == "Executor" tabButtons[n].BackgroundColor3 = n == "Executor" and C.Accent or C.Panel end
    status("Skeleton generated", C.Good)
end)
text({Text = "Snippets", Font = Enum.Font.GothamBold, Position = UDim2.fromOffset(0, 240), Size = UDim2.new(1, 0, 0, 20),
    TextXAlignment = Enum.TextXAlignment.Left}, Gen)
local SnippetList = make("Frame", {Position = UDim2.fromOffset(0, 264), Size = UDim2.new(1, 0, 1, -264), BackgroundTransparency = 1}, Gen)
make("UIGridLayout", {CellSize = UDim2.fromOffset(200, 28), CellPadding = UDim2.fromOffset(8, 6)}, SnippetList)
for _, snippet in ipairs(SNIPPETS) do
    button(snippet[1], C.Field, SnippetList).MouseButton1Click:Connect(function()
        Editor.Text = (Editor.Text == "" and "" or (Editor.Text .. "\n\n")) .. snippet[2]
        status("Snippet added: " .. snippet[1], C.Good)
    end)
end

-- Files page
local Files = page("Files")
local FileName = round(make("TextBox", {Size = UDim2.new(0.5, 0, 0, 30), BackgroundColor3 = C.Field, Font = Enum.Font.Gotham, TextSize = 13,
    TextColor3 = C.Text, PlaceholderText = "file name", PlaceholderColor3 = C.Sub, Text = "", ClearTextOnFocus = false}, Files), 7)
local SaveBtn = button("Save Editor", C.Accent, Files, {Position = UDim2.new(0.5, 8, 0, 0)})
local FileList = make("ScrollingFrame", {Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 1, -40), BackgroundTransparency = 1,
    ScrollBarThickness = 5, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new()}, Files)
make("UIListLayout", {Padding = UDim.new(0, 6)}, FileList)

local function refreshFiles()
    for _, child in ipairs(FileList:GetChildren()) do if child:IsA("GuiButton") then child:Destroy() end end
    if type(listfiles) ~= "function" then return end
    Ren.FS.Ensure(FOLDER)
    local ok, list = pcall(listfiles, FOLDER)
    for _, path in ipairs(ok and list or {}) do
        local name = tostring(path):match("([^/\\]+)%.lua$")
        if name then
            local b = button("📄  " .. name, C.Panel, FileList, {Size = UDim2.new(1, -10, 0, 30), TextXAlignment = Enum.TextXAlignment.Left})
            make("UIPadding", {PaddingLeft = UDim.new(0, 10)}, b)
            b.MouseButton1Click:Connect(function()
                Editor.Text = Ren.FS.Read(path) or ""
                FileName.Text = name
                for n, p in pairs(pages) do p.Visible = n == "Executor" tabButtons[n].BackgroundColor3 = n == "Executor" and C.Accent or C.Panel end
                status("Opened " .. name, C.Good)
            end)
        end
    end
end
SaveBtn.MouseButton1Click:Connect(function()
    local name = FileName.Text:gsub("[^%w_%-]", "")
    if name == "" then status("Type a file name", C.Warn) return end
    if Ren.FS.Write(FOLDER .. "/" .. name .. ".lua", Editor.Text) then status("Saved " .. name, C.Good) refreshFiles()
    else status("File writing unavailable", C.Bad) end
end)
tabButtons.Files.MouseButton1Click:Connect(refreshFiles)

-- Window behaviour
tabButtons.Executor.BackgroundColor3 = C.Accent
pages.Executor.Visible = true
local minimized = false
Minimize.MouseButton1Click:Connect(function()
    minimized = not minimized
    Body.Visible, TabBar.Visible = not minimized, not minimized
    Main.Size = minimized and UDim2.fromOffset(700, 42) or UDim2.fromOffset(700, 460)
end)
Close.MouseButton1Click:Connect(function() Session:Destroy() end)

do
    local dragging, start, origin
    Session:Give(Top.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, start, origin = true, input.Position, Main.Position
        end
    end))
    Session:Give(UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - start
            Main.Position = UDim2.new(origin.X.Scale, origin.X.Offset + delta.X, origin.Y.Scale, origin.Y.Offset + delta.Y)
        end
    end))
    Session:Give(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end))
end

Output("ok", "Script Maker ready. Sandboxed runs are tracked; Clean Scripts undoes them.")
