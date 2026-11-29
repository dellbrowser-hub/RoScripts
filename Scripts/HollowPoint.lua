-- Hollow Point — made by xsakyx for RenCore — UNC-S v1
-- Team-colored corner ESP, recoil-lock aimbot, night vision and threat watch (who is aiming at you).

local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("HollowPoint")
Ren.UI.Warmup()
local ESP, Aimbot, Lighting, HeadLight, ThreatWatch, Game = Ren.ImportAll(
    "Universal/ESP", "Universal/Aimbot", "Universal/Lighting", "Universal/HeadLight", "Universal/ThreatWatch", "Special/HollowPoint")
local RenLib = Ren.UI.Start(Session)

local PlayerESP = Session:Give(ESP.new({
    Profile = Game.Profile,
    Modes = {"Box", "Name", "Health", "HealthBar", "Distance"},
    BoxStyle = "Corner", MaxDistance = 5000,
}))

local Aim = Session:Give(Aimbot.new({
    Profile = Game.Profile,
    TeamCheck = true,
    FOV = 120, FOVThickness = 1.5,
    Smoothness = 0.13, Adaptive = true, AdaptiveMin = 0.1, SnapRadius = 30,
    Sticky = true, StickyBreakMultiplier = 1.3, SwitchThreshold = 0.7,
    Prediction = 0.12, PredictionDistanceScale = true,
    MaxDistance = math.huge,
}))

local NightLighting = Session:Give(Lighting.new({Preset = "NightVision", Lock = false}))
local NightLight = Session:Give(HeadLight.new({Brightness = 1, Range = 100000}))
local Watch = Session:Give(ThreatWatch.new({Profile = Game.Profile, GetRingRadius = function() return Aim:Get("FOV") end, ExpireTime = 3}))

--==============================================================================
-- UI
--==============================================================================
local Window = RenLib:CreateWindow({Name = "Hollow Point", Subtitle = "by xsakyx"})

local Combat = Window:CreateTab({Name = "Combat", Icon = "Dashboard"})
local AimUI = Aim:Controls(Combat:CreateSection({Name = "Aimbot", Side = "Left"}), {
    Keybind = "Y", Parts = {"Head", "Torso", "HumanoidRootPart", "Left Arm", "Right Arm", "Left Leg", "Right Leg"},
    Checks = {"Wall", "Team"}, Prediction = {Max = 0.3}, FOV = {Min = 20, Max = 500},
})
Ren.UI.Slider(AimUI.Group, Aim, "SnapRadius", {Name = "Recoil Lock Zone", Description = "Inside this radius the aim snaps every frame",
    Min = 0, Max = 80, Default = 30, Suffix = " px"})
Watch:Controls(Combat:CreateSection({Name = "Threat Watch", Side = "Right"}))

local Visuals = Window:CreateTab({Name = "Visuals", Icon = "Glass"})
PlayerESP:Controls(Visuals:CreateSection({Name = "ESP", Side = "Left"}), {Keybind = "F2", Color = false, Checks = {"Team"}})

local NightSection = Visuals:CreateSection({Name = "Night Vision", Side = "Right"})
local NightToggle = NightSection:CreateToggle({Name = "Night Vision", Default = false, Flag = "HollowPoint_NightVision",
    Keybind = {Default = "U", Mode = "Toggle"}, Callback = function(v)
        NightLighting:SetEnabled(v)
        NightLight:SetEnabled(v)
    end})
Ren.UI.Slider(Ren.UI.Group(NightSection, NightToggle), NightLight, "Brightness", {Name = "Head Light", Min = 1, Max = 5, Default = 1})

local Live = Window:CreateDashboard({}):AddCard({Name = "Hollow Point"})
local TargetMetric = Live:CreateMetric({Name = "Target", Value = "None"})
local TeamMetric = Live:CreateMetric({Name = "Your Team", Value = Game.TeamOf(Ren.LocalPlayer) or "None"})
Aim:Set("OnTargetChanged", function(target) TargetMetric:SetValue(target and target.Name or "None") end)
Session:Give(Ren.Every(3, function() TeamMetric:SetValue(Game.TeamOf(Ren.LocalPlayer) or "None") end, "HollowPointTeam"))
