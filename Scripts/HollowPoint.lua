-- HOLLOW POINT v7.0 — made by xsakyx • for RenCore — UNC-S v1
-- Corner-box team ESP, sticky recoil-lock aimbot, night vision, watch mode (who is aiming at me).

local Ren = loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("HollowPoint")
local Library = Ren.UI.Start(Session)
local ESP, Aimbot, Lighting, HeadLight, ThreatWatch, Game = Ren.ImportAll(
    "Universal/ESP", "Universal/Aimbot", "Universal/Lighting", "Universal/HeadLight", "Universal/ThreatWatch", "Special/HollowPoint")

local Filters = {ESPIgnoreTeammates = false, AimIgnoreTeammates = true}

--==============================================================================
-- Features
--==============================================================================
local PlayerESP = Session:Give(ESP.new({
    GetTargets = Game.Targets,
    Filter = function(target) return not (Filters.ESPIgnoreTeammates and Game.SameTeam(target.Player)) end,
    GetColor = function(target) return Game.TeamColor(target.Player) end,
    Modes = {"Box", "Name", "Health", "HealthBar", "Distance"},
    BoxStyle = "Corner",
    BoxSizing = "Bounds",
    BoxThickness = 2,
    TextSize = 13,
    TextFont = 0,
    HealthBarWidth = 4,
    HealthFormat = "{hp}/{max}",
    HealthTextPosition = "Bar",
    DistanceFormat = "%dm",
    DistanceFrom = "Character",
    DistanceColor = Color3.fromRGB(160, 160, 160),
    MaxDistance = math.huge,
}))

local Aim = Session:Give(Aimbot.new({
    GetTargets = Game.Targets,
    Filter = function(target) return not (Filters.AimIgnoreTeammates and Game.SameTeam(target.Player)) end,
    TargetPart = {"Head", "HumanoidRootPart"},
    FOV = 120,
    FOVThickness = 1.5,
    Smoothness = 1 / 8,
    Adaptive = true,
    AdaptiveMin = 0.10,
    SnapRadius = 30,
    Sticky = true,
    StickyBreakMultiplier = 1.3,
    SwitchThreshold = 0.7,
    Prediction = 0.12,
    PredictionDistanceScale = true,
    WallCheckRays = 4,
    MaxDistance = math.huge,
}))

local NightLighting = Session:Give(Lighting.new({Preset = "NightVision", Lock = false}))
local NightLight = Session:Give(HeadLight.new({Brightness = 10, Range = 100000, Shadows = false}))

local Watch = Session:Give(ThreatWatch.new({
    GetTargets = Game.Targets,
    Filter = function(target) return not Game.SameTeam(target.Player) end,
    GetRingRadius = function() return Aim:Get("FOV") end,
    ThreatDot = 0.85,
    LookRadius = 100,
    ExpireTime = 3,
}))

local function setNightVision(value)
    NightLighting:SetEnabled(value)
    NightLight:SetEnabled(value)
end

--==============================================================================
-- UI
--==============================================================================
local AimbotKeybind = Library:RegisterKeybind({Name = "Aimbot Toggle", Default = "Y", Flag = "HollowPointAimbotKey", Mode = "Press"})
local NightVisionKeybind = Library:RegisterKeybind({Name = "Night Vision Toggle", Default = "U", Flag = "HollowPointNightVisionKey", Mode = "Press"})

local Win = Library:CreateWindow({Name = "Hollow Point"})

local tESP = Win:CreateTab({Name = "ESP", Emoji = "👁️"})
local sEGen = tESP:CreateSection({Name = "General", Side = "Left"})
local sEInf = tESP:CreateSection({Name = "Info Display", Side = "Right"})
sEGen:CreateToggle({Name = "Enable ESP", Default = false, Flag = "esp_on", Callback = function(v) PlayerESP:SetEnabled(v) end})
sEGen:CreateToggle({Name = "Ignore Teammates", Default = false, Flag = "esp_tm", Callback = function(v) Filters.ESPIgnoreTeammates = v end})
sEInf:CreateToggle({Name = "Show Username", Default = true, Flag = "esp_nm", Callback = function(v) PlayerESP:Set("Name", v) end})
sEInf:CreateToggle({Name = "Show Health", Default = true, Flag = "esp_hp", Callback = function(v) PlayerESP:Set({Health = v, HealthBar = v}) end})
sEInf:CreateToggle({Name = "Show Distance", Default = true, Flag = "esp_ds", Callback = function(v) PlayerESP:Set("Distance", v) end})

local tAim = Win:CreateTab({Name = "Aimbot", Emoji = "🎯"})
local sASet = tAim:CreateSection({Name = "Settings", Side = "Left"})
local sAFov = tAim:CreateSection({Name = "FOV", Side = "Right"})
local AimToggle = sASet:CreateToggle({Name = "Enable Aimbot", Default = false, Flag = "aim_on", Callback = function(v) Aim:SetEnabled(v) end})
sASet:CreateDropdown({
    Name = "Aim Target", Values = {"Head", "Torso", "HumanoidRootPart", "Left Arm", "Right Arm", "Left Leg", "Right Leg"},
    Default = "Head", Flag = "aim_pt", Callback = function(v) Aim:Set("TargetPart", {v, "HumanoidRootPart"}) end,
})
sASet:CreateSlider({Name = "Smoothness  (1=Instant | 20=Smooth)", Min = 1, Max = 20, Default = 8, Flag = "aim_sm", Callback = function(v) Aim:Set("Smoothness", 1 / math.max(v, 1)) end})
sASet:CreateSlider({Name = "Sticky Radius  (px — recoil-lock zone)", Min = 5, Max = 80, Default = 30, Flag = "aim_sr", Callback = function(v) Aim:Set("SnapRadius", v) end})
sASet:CreateToggle({Name = "Target Prediction", Default = true, Flag = "aim_pr", Callback = function(v) Aim:Set("Prediction", v and 0.12 or 0) end})
sASet:CreateToggle({Name = "Ignore Teammates", Default = true, Flag = "aim_tm", Callback = function(v) Filters.AimIgnoreTeammates = v end})
sASet:CreateToggle({Name = "Wall Check", Default = false, Flag = "aim_wc", Callback = function(v) Aim:Set("WallCheck", v) end})
sAFov:CreateToggle({Name = "Show FOV Circle", Default = true, Flag = "aim_fv", Callback = function(v) Aim:Set("ShowFOV", v) end})
sAFov:CreateSlider({Name = "FOV Radius", Min = 20, Max = 500, Default = 120, Flag = "aim_fr", Callback = function(v) Aim:Set("FOV", v) end})

local tNV = Win:CreateTab({Name = "Night Vision", Emoji = "🌙"})
local sNSet = tNV:CreateSection({Name = "Settings", Side = "Left"})
local NVToggle = sNSet:CreateToggle({Name = "Enable Night Vision", Default = false, Flag = "nv_on", Callback = setNightVision})
sNSet:CreateSlider({Name = "Head Light Brightness", Min = 1, Max = 5, Default = 1, Flag = "nv_br", Callback = function(v) NightLight:Set("Brightness", v) end})

local tWatch = Win:CreateTab({Name = "Watch Mode", Emoji = "🔴"})
local sWMain = tWatch:CreateSection({Name = "Detection", Side = "Left"})
local sWVis = tWatch:CreateSection({Name = "Visuals", Side = "Right"})
sWMain:CreateToggle({Name = "Enable Watch Mode", Default = false, Flag = "watch_on", Callback = function(v) Watch:SetEnabled(v) end})
sWMain:CreateSlider({Name = "Detection Angle  (higher=wider cone)", Min = 50, Max = 99, Default = 85, Flag = "watch_dot", Callback = function(v) Watch:Set("ThreatDot", v / 100) end})
sWMain:CreateSlider({Name = "Indicator Duration  (sec)", Min = 1, Max = 6, Default = 3, Flag = "watch_exp", Callback = function(v) Watch:Set("ExpireTime", v) end})
sWVis:CreateToggle({Name = "Show Arrows", Default = true, Flag = "watch_arr", Callback = function(v) Watch:Set("Arrows", v) end})
sWVis:CreateSlider({Name = "Look Radius  (px from screen center)", Min = 30, Max = 200, Default = 100, Flag = "watch_lr", Callback = function(v) Watch:Set("LookRadius", v) end})

local tSet = Win:CreateTab({Name = "Settings", Emoji = "⚙️"})
local sSESP = tSet:CreateSection({Name = "ESP Appearance", Side = "Left"})
local sSCtl = tSet:CreateSection({Name = "Script Controls", Side = "Right"})
sSESP:CreateSlider({Name = "Text Size", Min = 9, Max = 20, Default = 13, Flag = "set_ts", Callback = function(v) PlayerESP:Set("TextSize", v) end})
sSESP:CreateSlider({Name = "Box Thickness", Min = 1, Max = 4, Default = 2, Flag = "set_bt", Callback = function(v) PlayerESP:Set("BoxThickness", v) end})
sSCtl:CreateButton({Name = "Unload Script", Callback = function() Library:Unload() end})

Session:Give(Ren.Input.Bind(AimbotKeybind, {Library = Library, Press = function()
    local value = not Aim:IsEnabled()
    Aim:SetEnabled(value)
    pcall(AimToggle.Set, AimToggle, value)
    Library:Notify({Title = "Aimbot", Content = value and "ON" or "OFF", Emoji = "🎯", Duration = 2})
end}))
Session:Give(Ren.Input.Bind(NightVisionKeybind, {Library = Library, Press = function()
    local value = not NightLighting:IsEnabled()
    setNightVision(value)
    pcall(NVToggle.Set, NVToggle, value)
    Library:Notify({Title = "Night Vision", Content = value and "ON" or "OFF", Emoji = value and "💡" or "🌙", Duration = 2})
end}))

Library:Notify({Title = "Hollow Point", Content = "v7.0 loaded! Press K to toggle UI.", Emoji = "💀", Duration = 4})
