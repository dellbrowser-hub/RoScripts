-- Criminality Helper — made by xsakyx for RenCore — UNC-S v1
-- Player ESP (role colors), Vault/Register/Crate ESP, aimbot with prediction and sticky lock.

local ScriptVersion = "1.1.0 MOTHER"

local Ren = loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("Criminality")
local RenLib = Ren.UI.Start(Session)
local ESP, Aimbot, Game = Ren.ImportAll("Universal/ESP", "Universal/Aimbot", "Special/Criminality")

local Players = Ren.Services.Players
local LocalPlayer = Ren.LocalPlayer
local Lists = Game.Lists

--==============================================================================
-- Features
--==============================================================================
local PlayerESP = Session:Give(ESP.new({
    GetTargets = Game.PlayerTargets,
    Filter = function(target) return not Game.IsIgnored(target.Player) end,
    GetColor = function(target) return Game.Color(target.Player) end,
    GetInfo = function(target) return Game.Role(target.Player) end,
    Modes = {"Box", "Name", "Distance", "Health", "Highlight"},
    BoxOutline = true,
    BoxThickness = 2,
    BoxTransparency = 0.3,
    TextSize = 14,
    TextLayout = "Stack",
    HealthFormat = "HP: {pct}%",
    HealthTextColor = Color3.fromRGB(0, 255, 0),
    DistanceFormat = "%.0f studs",
    DistanceColor = Color3.fromRGB(255, 255, 255),
    DistanceFrom = "Character",
    MaxDistance = 2000,
    HighlightFillTransparency = 0.5,
    RefreshRate = 0.016,
}))

local VaultESP = Session:Give(ESP.new({
    GetTargets = Game.VaultTargets,
    Filter = function(target)
        target.Info = Game.VaultInfo(target)
        return not target.Info.Hidden
    end,
    GetColor = function(target) return target.Info and target.Info.Color end,
    GetName = function(target) return target.Info and target.Info.Type end,
    Modes = {"Box", "Name"},
    BoxSizing = "Static",
    StaticSize = Vector2.new(100, 100),
    BoxOutline = true,
    BoxThickness = 2,
    BoxTransparency = 0.3,
    TextSize = 14,
    InfoPosition = "Bottom",
    InfoSize = 12,
    InfoColor = Color3.fromRGB(255, 255, 255),
    DistanceFrom = "Character",
    MaxDistance = 5000,
    RefreshRate = 0.05,
}))

local VaultDisplay = {ShowHealth = true, ShowDrop = true, ShowDistance = true}
VaultESP:Set("GetInfo", function(target)
    local info, parts = target.Info, {}
    if info and not info.Crate then
        if VaultDisplay.ShowHealth and info.Health then parts[#parts + 1] = ("HP: %d%%"):format(info.Health) end
        if VaultDisplay.ShowDrop and info.Drop then parts[#parts + 1] = ("$%d-$%d"):format(math.floor(info.Drop[1]), math.floor(info.Drop[2])) end
    end
    if VaultDisplay.ShowDistance then
        local root = Ren.LocalRoot()
        if root then parts[#parts + 1] = ("%.0f studs"):format((target.Root.Position - root.Position).Magnitude) end
    end
    return table.concat(parts, " | ")
end)

local AimFilters = {IgnoreFriends = true, IgnoreTeam = true}
local Aim = Session:Give(Aimbot.new({
    GetTargets = Game.PlayerTargets,
    Filter = function(target)
        local player = target.Player
        if AimFilters.IgnoreFriends and Game.IsFriend(player) then return false end
        if AimFilters.IgnoreTeam and Game.IsTeam(player) then return false end
        return not Game.IsIgnored(player)
    end,
    TargetPart = {"Head"},
    FOV = 200,
    FOVThickness = 2,
    FOVTransparency = 0.3,
    Smoothness = 0.5,
    Prediction = 0.147,
    WallCheck = true,
    WallCheckIgnore = function() return {workspace:FindFirstChild("Characters")} end,
    Sticky = true,
    StickyBreakMultiplier = math.huge,
    MaxDistance = math.huge,
}))

--==============================================================================
-- UI
--==============================================================================
local AimbotPrimaryKeybind = RenLib:RegisterKeybind({Name = "Aimbot Toggle (Primary)", Default = "LeftAlt", Flag = "CriminalityAimbotPrimaryKey", Mode = "Press"})
local AimbotSecondaryKeybind = RenLib:RegisterKeybind({Name = "Aimbot Toggle (Secondary)", Default = "RightAlt", Flag = "CriminalityAimbotSecondaryKey", Mode = "Press"})

local Window = RenLib:CreateWindow({
    Name = "Criminality Helper v" .. ScriptVersion, SidebarMode = "Dynamic", ShowUserProfile = true, EnableGlobalSearch = true,
})

local function notify(title, content, duration) RenLib:Notify({Title = title, Content = content, Duration = duration or 2}) end

-- 👁️ VISUALS
local VisualsTab = Window:CreateTab({Name = "Visuals", Icon = 6034316009})
local PlayerESPSection = VisualsTab:CreateSection({Name = "Player ESP", Side = "Left"})

local ESPToggle = PlayerESPSection:CreateToggle({Name = "Enable Player ESP", Default = false, Flag = "ESPToggle", Callback = function(v) PlayerESP:SetEnabled(v) end})
PlayerESPSection:CreateSlider({Name = "ESP Scale", Min = 0.5, Max = 2, Step = 0.1, Default = 1.0, Flag = "ESPScale", Callback = function(v) PlayerESP:Set("BoxScale", v) end})
PlayerESPSection:CreateToggle({Name = "Show Health", Default = true, Flag = "ShowHealth", Callback = function(v) PlayerESP:Set("Health", v) end})
PlayerESPSection:CreateToggle({Name = "Show Distance", Default = true, Flag = "ShowDistance", Callback = function(v) PlayerESP:Set("Distance", v) end})
PlayerESPSection:CreateToggle({Name = "Show Username", Default = true, Flag = "ShowUsername", Callback = function(v) PlayerESP:Set("Name", v) end})
PlayerESPSection:CreateToggle({
    Name = "Show Role Labels", Default = true, Flag = "ShowRole",
    Callback = function(v) PlayerESP:Set("GetInfo", v and function(target) return Game.Role(target.Player) end or false) end,
})
PlayerESPSection:CreateToggle({Name = "Box ESP", Default = true, Flag = "BoxESP", Callback = function(v) PlayerESP:Set("Box", v) end})
PlayerESPSection:CreateToggle({Name = "Highlight ESP", Default = true, Flag = "HighlightESP", Callback = function(v) PlayerESP:Set("Highlight", v) end})
PlayerESPSection:CreateToggle({Name = "Team Check", Default = false, Flag = "TeamCheck", Callback = function(v) Game.TeamCheck = v end})

local CustomizationSection = VisualsTab:CreateSection({Name = "Customization", Side = "Right"})
CustomizationSection:CreateSlider({Name = "Text Size", Min = 10, Max = 30, Step = 1, Default = 14, Flag = "TextSize", Callback = function(v) PlayerESP:Set("TextSize", v) end})
CustomizationSection:CreateSlider({Name = "Max Distance", Min = 500, Max = 10000, Step = 100, Default = 2000, Flag = "MaxDistance", Callback = function(v) PlayerESP:Set("MaxDistance", v) end})
CustomizationSection:CreateSlider({Name = "Box Transparency", Min = 0, Max = 1, Step = 0.1, Default = 0.7, Flag = "BoxTransparency", Callback = function(v) PlayerESP:Set("BoxTransparency", 1 - v) end})
CustomizationSection:CreateSlider({Name = "Highlight Transparency", Min = 0, Max = 1, Step = 0.1, Default = 0.5, Flag = "HighlightTransparency", Callback = function(v) PlayerESP:Set("HighlightFillTransparency", v) end})

local ColorSection = VisualsTab:CreateSection({Name = "Color Settings", Side = "Left"})
ColorSection:CreateColorPicker({
    Name = "Normal Player Color", Default = Color3.fromRGB(255, 255, 255), Flag = "NormalColor",
    Callback = function(v) Game.Palette(v) end,
})
ColorSection:CreateLabel("ℹ️ Other colors auto-generated for maximum visibility")

local VaultSection = VisualsTab:CreateSection({Name = "Vault/Register/Crate ESP", Side = "Right"})
local VaultToggle = VaultSection:CreateToggle({Name = "Enable Vault/Register/Crate ESP", Default = false, Flag = "VaultESPToggle", Callback = function(v) VaultESP:SetEnabled(v) end})
VaultSection:CreateSlider({Name = "ESP Scale", Min = 0.5, Max = 2, Step = 0.1, Default = 1.0, Flag = "VaultESPScale", Callback = function(v) VaultESP:Set("BoxScale", v) end})
VaultSection:CreateToggle({Name = "Show Vault/Register Health", Default = true, Flag = "VaultShowHealth", Callback = function(v) VaultDisplay.ShowHealth = v end})
VaultSection:CreateToggle({Name = "Show Drop Amount", Default = true, Flag = "VaultShowDrop", Callback = function(v) VaultDisplay.ShowDrop = v end})
VaultSection:CreateToggle({Name = "Show Distance", Default = true, Flag = "VaultShowDistance", Callback = function(v) VaultDisplay.ShowDistance = v end})
VaultSection:CreateSlider({Name = "Max Distance", Min = 1000, Max = 10000, Step = 100, Default = 5000, Flag = "VaultMaxDistance", Callback = function(v) VaultESP:Set("MaxDistance", v) end})
VaultSection:CreateSlider({Name = "Transparency", Min = 0, Max = 1, Step = 0.1, Default = 0.7, Flag = "VaultTransparency", Callback = function(v) VaultESP:Set("BoxTransparency", 1 - v) end})
VaultSection:CreateLabel("🎨 Vaults, Registers, and Crates use distinct colors")

-- 🎯 COMBAT
local CombatTab = Window:CreateTab({Name = "Combat", Icon = 6031154871})
local AimbotSection = CombatTab:CreateSection({Name = "Aimbot Settings", Side = "Left"})
local AimbotToggle = AimbotSection:CreateToggle({Name = "Enable Aimbot", Default = false, Flag = "AimbotToggle", Callback = function(v) Aim:SetEnabled(v) end})
AimbotSection:CreateToggle({
    Name = "Stick to Target", Default = true, Flag = "StickToTarget",
    Callback = function(v) Aim:Set("Sticky", v) Aim:ClearTarget() end,
})
AimbotSection:CreateToggle({Name = "Wall Check", Default = true, Flag = "WallCheck", Callback = function(v) Aim:Set("WallCheck", v) end})
AimbotSection:CreateDropdown({
    Name = "Target Part", Values = {"Head", "Torso", "HumanoidRootPart"}, Default = "Head", Multi = false, Flag = "TargetPart",
    Callback = function(v) Aim:Set("TargetPart", {v}) end,
})

local TuningSection = CombatTab:CreateSection({Name = "Aimbot Tuning", Side = "Right"})
TuningSection:CreateSlider({Name = "FOV", Min = 50, Max = 500, Step = 10, Default = 200, Flag = "FOV", Callback = function(v) Aim:Set("FOV", v) end})
TuningSection:CreateSlider({Name = "Smoothness", Min = 0.1, Max = 1, Step = 0.05, Default = 0.5, Flag = "Smoothness", Callback = function(v) Aim:Set("Smoothness", v) end})
TuningSection:CreateSlider({Name = "Prediction", Min = 0, Max = 0.5, Step = 0.001, Default = 0.147, Flag = "Prediction", Callback = function(v) Aim:Set("Prediction", v) end})

local FiltersSection = CombatTab:CreateSection({Name = "Target Filters", Side = "Left"})
FiltersSection:CreateToggle({Name = "Ignore Friends", Default = true, Flag = "IgnoreFriends", Callback = function(v) AimFilters.IgnoreFriends = v end})
FiltersSection:CreateToggle({Name = "Ignore Team", Default = true, Flag = "IgnoreTeam", Callback = function(v) AimFilters.IgnoreTeam = v end})

local AimVisualSection = CombatTab:CreateSection({Name = "Visual Settings", Side = "Right"})
AimVisualSection:CreateToggle({Name = "Show FOV Circle", Default = true, Flag = "ShowFOV", Callback = function(v) Aim:Set("ShowFOV", v) end})
AimVisualSection:CreateColorPicker({Name = "FOV Color", Default = Color3.fromRGB(255, 255, 255), Flag = "FOVColor", Callback = function(v) Aim:Set("FOVColor", v) end})
AimVisualSection:CreateSlider({Name = "FOV Transparency", Min = 0, Max = 1, Step = 0.1, Default = 0.7, Flag = "FOVTransparency", Callback = function(v) Aim:Set("FOVTransparency", 1 - v) end})
AimVisualSection:CreateLabel("⌨️ Aimbot shortcuts are editable in the Keybind Manager")
AimVisualSection:CreateLabel("💡 Enable 'Stick to Target' to keep tracking targets")

-- 👥 PLAYERS (list editors refresh automatically)
local PlayersTab = Window:CreateTab({Name = "Players", Icon = 6022668898})
local AddDropdowns = {}

local function listEditor(section, listName, addLabel, removeLabel, flagSuffix, addNote, removeNote)
    local list = Lists[listName]
    local removeDropdown
    local function refreshRemove() if removeDropdown then pcall(removeDropdown.Refresh, removeDropdown, table.clone(list)) end end
    AddDropdowns[#AddDropdowns + 1] = section:CreateDropdown({
        Name = addLabel, Values = Ren.PlayerNames(), Default = nil, Multi = false, Flag = "Add" .. flagSuffix,
        Callback = function(name)
            if name and not table.find(list, name) then
                table.insert(list, name)
                refreshRemove()
                notify(addNote[1], name .. addNote[2])
            end
        end,
    })
    removeDropdown = section:CreateDropdown({
        Name = removeLabel, Values = table.clone(list), Default = nil, Multi = false, Flag = "Remove" .. flagSuffix,
        Callback = function(name)
            local index = name and table.find(list, name)
            if index then
                table.remove(list, index)
                refreshRemove()
                notify(removeNote[1], name .. removeNote[2])
            end
        end,
    })
    return refreshRemove
end

local refreshers = {}
refreshers[#refreshers + 1] = listEditor(PlayersTab:CreateSection({Name = "👫 Friends List", Side = "Left"}),
    "Friends", "Add Friend", "Remove Friend", "Friend", {"✅ Friend Added", " added to friends"}, {"❌ Friend Removed", " removed from friends"})
refreshers[#refreshers + 1] = listEditor(PlayersTab:CreateSection({Name = "🤝 Team List", Side = "Right"}),
    "Team", "Add to Team", "Remove from Team", "Team", {"✅ Team Member Added", " added to team"}, {"❌ Team Member Removed", " removed from team"})
local BlacklistSection = PlayersTab:CreateSection({Name = "⛔ Blacklist", Side = "Left"})
BlacklistSection:CreateInput({Name = "Search Player", Placeholder = "Enter player name...", Callback = function() end})
refreshers[#refreshers + 1] = listEditor(BlacklistSection,
    "Blacklist", "Add to Blacklist", "Remove from Blacklist", "Blacklist", {"🚫 Player Blacklisted", " added to blacklist"}, {"✅ Player Removed", " removed from blacklist"})
local IgnoreSection = PlayersTab:CreateSection({Name = "🙈 Ignore List", Side = "Right"})
refreshers[#refreshers + 1] = listEditor(IgnoreSection,
    "Ignore", "Add to Ignore", "Remove from Ignore", "Ignore", {"👻 Player Ignored", " added to ignore list"}, {"✅ Player Unignored", " removed from ignore list"})
IgnoreSection:CreateLabel("ℹ️ Each list shows different ESP colors automatically")

local function refreshPlayerDropdowns()
    local names = Ren.PlayerNames()
    for _, dropdown in ipairs(AddDropdowns) do pcall(dropdown.Refresh, dropdown, names) end
    for _, refresh in ipairs(refreshers) do refresh() end
end
Session:Give(Players.PlayerAdded:Connect(refreshPlayerDropdowns))
Session:Give(Players.PlayerRemoving:Connect(function(player)
    Game.Forget(player)
    task.defer(refreshPlayerDropdowns)
end))

-- ⚙️ SETTINGS
local SettingsTab = Window:CreateTab({Name = "Settings", Icon = 6031280882})
local ControlsSection = SettingsTab:CreateSection({Name = "Script Controls", Side = "Left"})

local function disableAll()
    for _, control in ipairs({ESPToggle, VaultToggle, AimbotToggle}) do pcall(control.Set, control, false) end
    PlayerESP:Disable() VaultESP:Disable() Aim:Disable()
end

ControlsSection:CreateButton({Name = "🛑 Disable All Features", Callback = function()
    disableAll()
    notify("⚠️ Features Disabled", "All features have been disabled")
end})
ControlsSection:CreateButton({Name = "⚡ Force Kill All Features", Callback = function()
    disableAll()
    PlayerESP:Destroy() VaultESP:Destroy() Aim:Destroy()
    notify("⚠️ Features Killed", "All features have been force killed")
end})
ControlsSection:CreateButton({Name = "🔴 Kill Script Completely", Callback = function()
    notify("💀 Script Terminating", "Killing script in 2 seconds...")
    task.wait(2)
    RenLib:Unload("script cleanup")
    print("[Criminality Helper] Script terminated")
end})

local InfoSection = SettingsTab:CreateSection({Name = "Information", Side = "Right"})
InfoSection:CreateLabel("📦 Version: " .. ScriptVersion)
InfoSection:CreateLabel("👤 Author: Saky")
InfoSection:CreateLabel("✅ Script Status: Running")

local function toggleAimbot()
    local value = not Aim:IsEnabled()
    Aim:SetEnabled(value)
    pcall(AimbotToggle.Set, AimbotToggle, value)
    RenLib:Notify({Title = "Aimbot " .. (value and "ENABLED" or "DISABLED"), Content = "Shortcut managed by RenLib Keybind Manager", Duration = 1})
end
Session:Give(Ren.Input.Bind(AimbotPrimaryKeybind, {Library = RenLib, Press = toggleAimbot}))
Session:Give(Ren.Input.Bind(AimbotSecondaryKeybind, {Library = RenLib, Press = toggleAimbot}))

print("[Criminality Helper] Script loaded successfully")
