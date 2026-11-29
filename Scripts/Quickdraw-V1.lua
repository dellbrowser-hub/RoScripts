-- QuickDraw — FastCast combat — made by xsakyx for RenCore — UNC-S v1
-- Ballistic aimbot (velocity lead + bullet drop), crosshair impact dot, box ESP, blacklist.

local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("Quickdraw")
Ren.UI.Warmup()
local ESP, Aimbot, Crosshair, Game = Ren.ImportAll("Universal/ESP", "Universal/Aimbot", "Universal/Crosshair", "Special/Quickdraw")
local RenLib = Ren.UI.Start(Session)
local Config = Game.Config
local Ignored = {}

local Aim = Session:Give(Aimbot.new({
    Profile = Game.Profile, Ignore = Ignored, WallCheck = true,
    GetAimPosition = function(_, part, camera) return Game.AimPoint(part, camera) end,
    FOV = 200, FOVThickness = 2, Smoothness = 0.5, MaxDistance = 500,
}))
local PlayerESP = Session:Give(ESP.new({
    Profile = Game.Profile,
    Modes = {"Box", "Name", "Info", "Distance", "Health", "HealthBar"},
    MaxDistance = 1000,
}))
local Cross = Session:Give(Crosshair.new({Dynamic = true, GetPredictionPoint = Game.ImpactPoint}))

local Window = RenLib:CreateWindow({Name = "QuickDraw", Subtitle = "FastCast combat"})

local Combat = Window:CreateTab({Name = "Combat", Icon = "Dashboard"})
local AimUI = Aim:Controls(Combat:CreateSection({Name = "Aimbot", Side = "Left"}), {
    Keybind = "V", Parts = {"Head", "HumanoidRootPart", "UpperTorso"}, Checks = {"Wall", "Friend"}, Sticky = false,
    MaxDistance = {Min = 50, Max = 1000},
})
AimUI.Group:CreateSlider({Name = "Bullet Lead", Description = "Velocity prediction used with bullet drop", Min = 0, Max = 300, Suffix = " ms",
    Default = 130, Flag = "Quickdraw_Lead", Callback = function(v) Config.Prediction = v / 1000 end})
local IgnoreDropdown = AimUI.Group:CreateDropdown({Name = "Never Target", Values = Ren.PlayerNames(), Multi = true, Default = {},
    Callback = function(value)
        table.clear(Ignored)
        for _, name in ipairs(Ren.UI.Selected(value)) do Ignored[#Ignored + 1] = name end
    end})
Cross:Controls(Combat:CreateSection({Name = "Crosshair", Side = "Right"}), {Keybind = "N"})

local Visuals = Window:CreateTab({Name = "Visuals", Icon = "Glass"})
local ESPUI = PlayerESP:Controls(Visuals:CreateSection({Name = "ESP", Side = "Left"}), {Keybind = "B", Color = false, InfoName = "Blacklist Tag"})
ESPUI.Group:CreateColorPicker({Name = "ESP Color", Description = "Blacklisted players use the opposite color", Default = Config.BaseColor,
    Flag = "Quickdraw_BaseColor", Callback = function(v) Config.BaseColor = v end})

local Blacklist = Visuals:CreateSection({Name = "Blacklist", Side = "Right"})
local BlacklistToggle = Blacklist:CreateToggle({Name = "Blacklist", Description = "Marks chosen players with an extra frame", Default = false,
    Flag = "Quickdraw_Blacklist", Callback = function(v) Config.BlacklistEnabled = v end})
local BlacklistDropdown = Ren.UI.Group(Blacklist, BlacklistToggle):CreateDropdown({Name = "Players", Values = Ren.PlayerNames(), Multi = true, Default = {},
    Callback = function(value) Config.Blacklist = Ren.UI.Selected(value) end})

local function refreshPlayers()
    local names = Ren.PlayerNames()
    pcall(IgnoreDropdown.Refresh, IgnoreDropdown, names)
    pcall(BlacklistDropdown.Refresh, BlacklistDropdown, names)
end
Session:Give(Ren.Services.Players.PlayerAdded:Connect(refreshPlayers))
Session:Give(Ren.Services.Players.PlayerRemoving:Connect(function() task.defer(refreshPlayers) end))

local Live = Window:CreateDashboard({}):AddCard({Name = "QuickDraw"})
local TargetMetric = Live:CreateMetric({Name = "Target", Value = "None"})
local DistanceMetric = Live:CreateMetric({Name = "Target Distance", Value = "-"})
Session:Give(Ren.Every(0.25, function()
    local target, root = Aim:GetTarget(), Ren.LocalRoot()
    TargetMetric:SetValue(target and target.Name or "None")
    DistanceMetric:SetValue((target and root) and (math.floor((target.Root.Position - root.Position).Magnitude) .. "m") or "-")
end, "QuickdrawStats"))
