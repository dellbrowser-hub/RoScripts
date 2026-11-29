-- Arena Assist (Operation One) — RenCore UNC-S v1
-- Center FOV auto lock on characters and viewmodels, red ESP.

local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("OperationOne")
Ren.UI.Warmup()
local ESP, Aimbot, Game = Ren.ImportAll("Universal/ESP", "Universal/Aimbot", "Special/OperationOne")
local RenLib = Ren.UI.Start(Session)

local RED = Color3.fromRGB(255, 0, 0)

local Aim = Session:Give(Aimbot.new({
    Profile = Game.Profile,
    FOV = 180, FOVColor = RED, FOVThickness = 2,
    Smoothness = 0.18, MaxDistance = 1000,
    MouseBreak = true,
}))

local PlayerESP = Session:Give(ESP.new({
    Profile = Game.Profile,
    Modes = {"Box", "Name", "Distance"},
    Color = RED, MaxDistance = 1000, RefreshRate = 0.03,
}))

local Window = RenLib:CreateWindow({Name = "Arena Assist", Subtitle = "Operation One"})

local Combat = Window:CreateTab({Name = "Combat", Icon = "Dashboard"})
local AimSection = Combat:CreateSection({Name = "Aimbot", Side = "Left"})
local AimUI = Aim:Controls(AimSection, {Keybind = "X", Checks = {}, Sticky = false, Activation = false, MaxDistance = {Min = 100, Max = 5000}})
Ren.UI.Check(AimUI.Group, Aim, "MouseBreak", {Name = "Mouse Breaks Lock", Description = "Moving the mouse fast pauses the lock", Default = true})

local Visuals = Window:CreateTab({Name = "Visuals", Icon = "Glass"})
PlayerESP:Controls(Visuals:CreateSection({Name = "ESP", Side = "Left"}), {Keybind = "F2"})

local TargetSection = Combat:CreateSection({Name = "Targets", Side = "Right"})
TargetSection:CreateToggle({Name = "Characters", Default = true, Flag = "OperationOne_TargetCharacters",
    Callback = function(v) Game.Config.TargetCharacters = v end})
TargetSection:CreateToggle({Name = "Viewmodels", Default = true, Flag = "OperationOne_TargetViewmodels",
    Callback = function(v) Game.Config.TargetViewmodels = v end})

local Live = Window:CreateDashboard({}):AddCard({Name = "Arena Assist"})
local TargetMetric = Live:CreateMetric({Name = "Target", Value = "None"})
Aim:Set("OnTargetChanged", function(target) TargetMetric:SetValue(target and target.Model.Name or "None") end)

pcall(RenLib.LoadConfig, RenLib, "ArenaAssistConfig")
