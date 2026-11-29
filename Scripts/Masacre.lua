-- Masacre — RenCore UNC-S v1 (PC + mobile)
-- Killer ESP, killer-or-everyone aimbot, noclip, light helmet, sprint, no jump cooldown.

local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("Masacre")
Ren.UI.Warmup()
local ESP, Aimbot, Noclip, Sprint, HeadLight, NoJumpCooldown, MobileButton, Game = Ren.ImportAll(
    "Universal/ESP", "Universal/Aimbot", "Universal/Noclip", "Universal/Sprint", "Universal/HeadLight",
    "Universal/NoJumpCooldown", "Universal/MobileButton", "Special/Masacre")
local RenLib = Ren.UI.Start(Session)

local IsMobile = Ren.IsMobile
Game.LoadWeaponNames()

--==============================================================================
-- Features
--==============================================================================
local State = {TargetEveryone = false, MobileAiming = false}

local PlayerESP = Session:Give(ESP.new({
    Profile = Game.Profile,
    Modes = {"Box", "HealthBar", "Name", "Info", "Distance", "Highlight"},
    Off = {"Highlight"},
    MaxDistance = 3000,
}))

local Aim = Session:Give(Aimbot.new({
    Profile = Game.Profile,
    FOV = 100, Smoothness = 0.2, WallCheck = true,
    Activation = IsMobile and "Always" or "Hold",
    Trigger = IsMobile and function() return State.MobileAiming end or nil,
    Filter = function(target) return State.TargetEveryone or Game.IsKiller(target.Player) end,
}))

local NoclipFeature = Session:Give(Noclip.new())
local SprintFeature = Session:Give(Sprint.new({Speed = 20, NormalSpeed = 15, Mode = IsMobile and "Always" or "Hold"}))
local Helmet = Session:Give(HeadLight.new({Brightness = 5, Range = 60}))
Session:Give(NoJumpCooldown.new({Enabled = true}))

-- Mobile: hold 🎯 to aim, tap 🏃 to sprint
local AimButton = Session:Give(MobileButton.new({Text = "🎯", Position = UDim2.new(1, -80, 0.6, 0),
    OnPress = function() State.MobileAiming = true end, OnRelease = function() State.MobileAiming = false end}))
local SprintButton = Session:Give(MobileButton.new({Text = "🏃", Position = UDim2.new(1, -80, 0.75, 0), ActiveColor = Color3.fromRGB(0, 180, 60)}))
SprintButton:Set("OnRelease", function(isTap)
    if not isTap then return end
    SprintFeature:SetEnabled(not SprintFeature:IsEnabled())
end)
if IsMobile then
    Session:Give(Aim.Changed:Connect(function(key, value) if key == "Enabled" then AimButton:SetEnabled(value) end end))
    SprintButton:Enable()
    Session:Give(SprintFeature.Changed:Connect(function(key, value) if key == "Enabled" then SprintButton:SetActive(value) end end))
    Session:Give(Ren.Step(function() AimButton:SetActive(State.MobileAiming) end, {Rate = 0.05, Name = "MasacreAimButton"}))
end

--==============================================================================
-- UI
--==============================================================================
local Window = RenLib:CreateWindow({Name = "Masacre", Subtitle = IsMobile and "Mobile" or "PC"})

local Combat = Window:CreateTab({Name = "Combat", Icon = "Dashboard"})
local AimSection = Combat:CreateSection({Name = "Aimbot", Side = "Left"})
local AimUI = Aim:Controls(AimSection, {Keybind = "F", Checks = {"Wall", "Team", "Friend"}, Sticky = false, Activation = not IsMobile})
AimUI.Group:CreateToggle({Name = "Target Everyone", Description = "Off = only the killer", Default = false, Flag = "Masacre_TargetEveryone",
    Keybind = {Default = "B", Mode = "Toggle"}, Callback = function(v) State.TargetEveryone = v end})

local Visuals = Window:CreateTab({Name = "Visuals", Icon = "Glass"})
PlayerESP:Controls(Visuals:CreateSection({Name = "ESP", Side = "Left"}), {Keybind = "F2", InfoName = "Killer Tag", Color = false,
    Checks = {"Team", "Friend"}})
Helmet:Controls(Visuals:CreateSection({Name = "Light Helmet", Side = "Right"}), {Name = "Light Helmet", Keybind = "H"})

local Movement = Window:CreateTab({Name = "Movement", Icon = "Play"})
local MoveSection = Movement:CreateSection({Name = "Movement", Side = "Left"})
NoclipFeature:Controls(MoveSection, {Name = "Noclip", Keybind = "G"})
SprintFeature:Controls(MoveSection, {Name = "Infinite Sprint", Description = IsMobile and "Tap the 🏃 button" or "Hold the sprint key"})
MoveSection:CreateCallout({Type = "Info", Content = "No jump cooldown is always on."})
