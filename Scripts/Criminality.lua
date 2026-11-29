-- Criminality Helper — made by xsakyx for RenCore — UNC-S v1
-- Role-colored player ESP, vault / register / crate ESP, aimbot with prediction and sticky lock.

local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("Criminality")
Ren.UI.Warmup()
local ESP, Aimbot, Game = Ren.ImportAll("Universal/ESP", "Universal/Aimbot", "Special/Criminality")
local RenLib = Ren.UI.Start(Session)

local Players = Ren.Services.Players
local Lists = Game.Lists

--==============================================================================
-- Features
--==============================================================================
local PlayerESP = Session:Give(ESP.new({
    Profile = Game.Profile,
    Modes = {"Box", "Name", "Info", "Health", "Distance", "Highlight"},
    Ignore = Lists.Ignore,
    MaxDistance = 2000,
}))

local VaultESP = Session:Give(ESP.new({
    Profile = Game.VaultProfile,
    Modes = {"Box", "Name", "Info", "Distance"},
    MaxDistance = 5000,
    RefreshRate = 0.03,
}))

local Aim = Session:Give(Aimbot.new({
    Profile = Game.Profile,
    Ignore = Lists.Ignore,
    TeamCheck = true, FriendCheck = true, WallCheck = true,
    FOV = 200, Smoothness = 0.5, Prediction = 0.147,
    Sticky = true, StickyBreakMultiplier = math.huge,
    MaxDistance = math.huge,
}))

--==============================================================================
-- UI
--==============================================================================
local Window = RenLib:CreateWindow({Name = "Criminality Helper", Subtitle = "by Saky"})
local function notify(title, content) RenLib:Notify({Title = title, Content = content, Duration = 2}) end

local Visuals = Window:CreateTab({Name = "Visuals", Icon = "Glass"})
local PlayerSection = Visuals:CreateSection({Name = "Players", Side = "Left"})
local PlayerUI = PlayerESP:Controls(PlayerSection, {Keybind = "F2", InfoName = "Roles", Color = false, Distance = {Min = 500, Max = 10000}})
PlayerUI.Group:CreateColorPicker({Name = "Base Color", Description = "Friend, team and blacklist colors are generated from it",
    Default = Color3.fromRGB(255, 255, 255), Flag = "Criminality_BaseColor", Callback = Game.Palette})

local VaultSection = Visuals:CreateSection({Name = "Vaults, Registers & Crates", Side = "Right"})
VaultESP:Controls(VaultSection, {Name = "Vault ESP", Flag = "Criminality_Vault", InfoName = "Health & Drop", Color = false,
    Distance = {Min = 1000, Max = 10000}})

local Combat = Window:CreateTab({Name = "Combat", Icon = "Dashboard"})
Aim:Controls(Combat:CreateSection({Name = "Aimbot", Side = "Left"}), {
    Keybind = "LeftAlt", Parts = {"Head", "Torso", "HumanoidRootPart"}, Checks = {"Wall", "Team", "Friend"}, Prediction = true,
})

-- Player lists
local PlayersTab = Window:CreateTab({Name = "Players", Icon = "Profile"})
local AddDropdowns, Refreshers = {}, {}

local function listEditor(side, title, key, added, removed)
    local section = PlayersTab:CreateSection({Name = title, Side = side})
    local list = Lists[key]
    local remove
    local function refresh() pcall(remove.Refresh, remove, table.clone(list)) end
    AddDropdowns[#AddDropdowns + 1] = section:CreateDropdown({Name = "Add", Values = Ren.PlayerNames(), AllowNone = true, Default = nil,
        Callback = function(name)
            if name and not table.find(list, name) then
                table.insert(list, name)
                refresh()
                notify(title, name .. added)
            end
        end})
    remove = section:CreateDropdown({Name = "Remove", Values = {}, AllowNone = true, Default = nil, Callback = function(name)
        local index = name and table.find(list, name)
        if index then
            table.remove(list, index)
            refresh()
            notify(title, name .. removed)
        end
    end})
    Refreshers[#Refreshers + 1] = refresh
    return section
end

listEditor("Left", "Friends", "Friends", " added to friends", " removed from friends")
local TeamSection = listEditor("Right", "Team", "Team", " added to team", " removed from team")
TeamSection:CreateToggle({Name = "Count Roblox Teammates", Default = false, Flag = "Criminality_RealTeams",
    Callback = function(v) Game.UseRealTeams = v end})
listEditor("Left", "Blacklist", "Blacklist", " blacklisted", " removed from blacklist")
listEditor("Right", "Ignore", "Ignore", " ignored", " no longer ignored"):CreateCallout({Type = "Info",
    Content = "Ignored players are hidden from ESP and never targeted."})

local function refreshPlayers()
    local names = Ren.PlayerNames()
    for _, dropdown in ipairs(AddDropdowns) do pcall(dropdown.Refresh, dropdown, names) end
    for _, refresh in ipairs(Refreshers) do refresh() end
end
Session:Give(Players.PlayerAdded:Connect(refreshPlayers))
Session:Give(Players.PlayerRemoving:Connect(function(player)
    Game.Forget(player)
    task.defer(refreshPlayers)
end))

-- Home
local Live = Window:CreateDashboard({}):AddCard({Name = "Criminality"})
local TargetMetric = Live:CreateMetric({Name = "Aimbot Target", Value = "None"})
local TrackedMetric = Live:CreateMetric({Name = "Players Tracked", Value = "0"})
Aim:Set("OnTargetChanged", function(target) TargetMetric:SetValue(target and target.Name or "None") end)
Session:Give(Ren.Every(1, function() TrackedMetric:SetValue(tostring(PlayerESP:GetCount())) end, "CriminalityStats"))
