--// Arena Assist (Operation One) — RenCore UNC-S v1
--// Center FOV aim assist + auto lock + quick toggle, bright red ESP.
--// Targets: workspace[PlayerName] characters and workspace.Viewmodels.

local Ren = loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("OperationOne")
local RenLib = Ren.UI.Start(Session)
local ESP, Aimbot, Game = Ren.ImportAll("Universal/ESP", "Universal/Aimbot", "Special/OperationOne")

local RED = Color3.fromRGB(255, 0, 0)
local Config = Game.Config
Config.MaxDistance = 1000
local GetTargets = Game.Targets

--==============================================================================
-- Features
--==============================================================================
local PlayerESP = Session:Give(ESP.new({
    GetTargets = GetTargets,
    Color = RED,
    Modes = {"Box", "Name", "Distance"},
    BoxSizing = "Fixed",
    BoxThickness = 2,
    MaxDistance = Config.MaxDistance,
    RefreshRate = 0.03,
}))

local Aim = Session:Give(Aimbot.new({
    GetTargets = GetTargets,
    GetAimPart = function(target) return target.Root end,
    FOV = 180,
    FOVColor = RED,
    FOVThickness = 2,
    Smoothness = 0.18,
    MaxDistance = Config.MaxDistance,
    MouseBreak = true,
    MouseBreakThreshold = 9,
    MouseBreakCooldown = 0.28,
}))

--==============================================================================
-- UI
--==============================================================================
local AimbotToggleKeybind = RenLib:RegisterKeybind({
    Name = "Aimbot Toggle", Default = "X", Flag = "ArenaAimbotToggleKey", Mode = "Press",
})

local Window = RenLib:CreateWindow({
    Name = "Arena Assist", Icon = 6034316009, SidebarMode = "Dynamic", ShowUserProfile = true, EnableGlobalSearch = true,
})

local CombatTab = Window:CreateTab({Name = "Combat", Icon = 6031154871})
local ESPTab = Window:CreateTab({Name = "ESP", Icon = 6034316009})
local SettingsTab = Window:CreateTab({Name = "Settings", Icon = 6031280882})

local CombatControls = CombatTab:CreateSection({Name = "Controls", Side = "Left"})
CombatControls:CreateParagraph({Title = "Smoothness Notice", Content = "Put smoothness on 100 for snappier aim, and 1 for smoother aim."})

local AimbotToggle = CombatControls:CreateToggle({
    Name = "Aimbot / Auto Lock", Default = false, Flag = "AimbotEnabled",
    Callback = function(value) Aim:SetEnabled(value) end,
})
CombatControls:CreateLabel("Aimbot shortcut is editable in the Keybind Manager.")
CombatControls:CreateSlider({
    Name = "FOV Radius", Min = 50, Max = 600, Step = 5, Default = 180, Flag = "FOVRadius",
    Callback = function(value) Aim:Set("FOV", value) end,
})
CombatControls:CreateSlider({
    Name = "Smoothness", Min = 1, Max = 100, Step = 1, Default = 18, Flag = "Smoothness",
    Callback = function(value) Aim:Set("Smoothness", math.clamp(value / 100, 0.01, 1)) end,
})
CombatControls:CreateSlider({
    Name = "Max Target Distance", Min = 100, Max = 5000, Step = 50, Default = Config.MaxDistance, Flag = "MaxDistance",
    Callback = function(value)
        Config.MaxDistance = value
        Aim:Set("MaxDistance", value)
        PlayerESP:Set("MaxDistance", value)
    end,
})
CombatControls:CreateToggle({
    Name = "Use FOV Limit", Default = true, Flag = "FOVEnabled",
    Callback = function(value) Aim:Set("UseFOV", value) end,
})
CombatControls:CreateToggle({
    Name = "Mouse Break Lock", Default = true, Flag = "MouseBreakLock",
    Callback = function(value) Aim:Set("MouseBreak", value) end,
})

local ESPControls = ESPTab:CreateSection({Name = "Controls", Side = "Left"})
ESPControls:CreateToggle({Name = "ESP Enabled", Default = false, Flag = "ESPEnabled", Callback = function(v) PlayerESP:SetEnabled(v) end})
ESPControls:CreateToggle({Name = "Show Names", Default = true, Flag = "ShowNames", Callback = function(v) PlayerESP:Set("Name", v) end})
ESPControls:CreateToggle({Name = "Show Distance", Default = true, Flag = "ShowDistance", Callback = function(v) PlayerESP:Set("Distance", v) end})

local SettingsControls = SettingsTab:CreateSection({Name = "Controls", Side = "Left"})
SettingsControls:CreateToggle({Name = "Target Viewmodels", Default = true, Flag = "TargetViewmodels", Callback = function(v) Config.TargetViewmodels = v end})
SettingsControls:CreateToggle({Name = "Target Characters", Default = true, Flag = "TargetCharacters", Callback = function(v) Config.TargetCharacters = v end})
SettingsControls:CreateButton({Name = "Destroy UI / Cleanup", Callback = function() RenLib:Unload("script cleanup") end})

Session:Give(Ren.Input.Bind(AimbotToggleKeybind, {
    Library = RenLib,
    Press = function()
        local value = not Aim:IsEnabled()
        Aim:SetEnabled(value)
        pcall(AimbotToggle.Set, AimbotToggle, value)
        RenLib:Notify({Title = "Aimbot", Content = value and "Aimbot enabled." or "Aimbot disabled.", Duration = 2, Image = "crosshair"})
    end,
}))

RenLib:Notify({
    Title = "Arena Assist Loaded",
    Content = "Center FOV, auto lock, " .. AimbotToggleKeybind:Get() .. " quick toggle, bright red ESP.",
    Duration = 5, Image = "crosshair",
})

RenLib:LoadConfig("ArenaAssistConfig")
