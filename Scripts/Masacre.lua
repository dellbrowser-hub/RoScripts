-- Masacre Script — RenCore UNC-S v1 (Mobile + PC)
-- ESP, Aimbot (FOV circle, killer-only or everyone), Noclip, Light Helmet, Sprint, No Jump Cooldown.

local Ren = loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("Masacre")
local Library = Ren.UI.Start(Session)
local ESP, Aimbot, Noclip, Sprint, HeadLight, NoJumpCooldown, MobileButton, Game = Ren.ImportAll(
    "Universal/ESP", "Universal/Aimbot", "Universal/Noclip", "Universal/Sprint", "Universal/HeadLight",
    "Universal/NoJumpCooldown", "Universal/MobileButton", "Special/Masacre")

local UserInputService = Ren.Services.UserInputService
local IsMobile = Ren.IsMobile
local KILLER = Color3.fromRGB(255, 0, 0)
local WHITE = Color3.fromRGB(255, 255, 255)

Game.LoadWeaponNames()

local AimbotToggleKeybind = Library:RegisterKeybind({Name = "Aimbot Toggle", Default = "F", Flag = "MasacreAimbotKey", Mode = "Press"})
local TargetModeKeybind = Library:RegisterKeybind({Name = "Target Everyone Toggle", Default = "B", Flag = "MasacreTargetModeKey", Mode = "Press"})
local LightHelmetKeybind = Library:RegisterKeybind({Name = "Light Helmet Toggle", Default = "H", Flag = "MasacreLightHelmetKey", Mode = "Press"})
local NoclipKeybind = Library:RegisterKeybind({Name = "Noclip Toggle", Default = "G", Flag = "MasacreNoclipKey", Mode = "Press"})
local SprintKeybind = Library:RegisterKeybind({Name = "Sprint", Default = "LeftShift", Flag = "MasacreSprintKey", Mode = "Hold"})

--==============================================================================
-- Features
--==============================================================================
local Filters = {ESPFriendCheck = false, AimFriendCheck = false, TargetEveryone = false}
local MobileAimActive = false

local PlayerESP = Session:Give(ESP.new({
    Modes = {"Box", "HealthBar", "Name"},
    BoxThickness = 2,
    TextSize = 14,
    HealthBarWidth = 2,
    DistanceFrom = "Character",
    MaxDistance = math.huge,
    GetColor = function(target) return Game.IsKiller(target.Player) and KILLER or WHITE end,
    Filter = function(target)
        if not target.Model:FindFirstChild("Head") then return false end
        return not (Filters.ESPFriendCheck and Ren.IsFriend(target.Player))
    end,
}))
local ShowDistances = true
PlayerESP:Set("GetName", function(target)
    local text = target.Name
    local root = Ren.LocalRoot()
    if ShowDistances and root then text ..= " [" .. math.floor((target.Root.Position - root.Position).Magnitude) .. "m]" end
    if Game.IsKiller(target.Player) then text = "[KILLER] " .. text end
    return text
end)

local Aim = Session:Give(Aimbot.new({
    FOV = 100,
    FOVTransparency = 0.3,
    Smoothness = 1 / 5,
    WallCheck = true,
    MaxDistance = 1000,
    Filter = function(target)
        if not Filters.TargetEveryone and not Game.IsKiller(target.Player) then return false end
        return not (Filters.AimFriendCheck and Ren.IsFriend(target.Player))
    end,
    Trigger = function()
        if IsMobile then return MobileAimActive end
        return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    end,
}))

local NoclipFeature = Session:Give(Noclip.new())
local SprintFeature = Session:Give(Sprint.new({Speed = 20, NormalSpeed = 15, HoldKey = IsMobile and false or SprintKeybind}))
local HelmetLight = Session:Give(HeadLight.new({Brightness = 5, Range = 60}))
Session:Give(NoJumpCooldown.new({Enabled = true}))

-- Mobile buttons: hold 🎯 to aim (red while aiming), tap 🏃 to toggle sprint (green when active)
local AimButton = Session:Give(MobileButton.new({
    Text = "🎯", Position = UDim2.new(1, -80, 0.6, 0),
    OnPress = function() MobileAimActive = true end,
    OnRelease = function() MobileAimActive = false end,
}))
local SprintButton = Session:Give(MobileButton.new({
    Text = "🏃", Position = UDim2.new(1, -80, 0.75, 0), ActiveColor = Color3.fromRGB(0, 180, 60),
    OnRelease = function(isTap)
        if not isTap then return end
        local active = not SprintFeature.Forced
        SprintFeature:SetEngaged(active)
        SprintButton:SetActive(active)
    end,
}))

local function updateMobileButtons()
    AimButton:SetEnabled(IsMobile and Aim:IsEnabled())
    SprintButton:SetEnabled(IsMobile and SprintFeature:IsEnabled())
end

if IsMobile then
    Session:Give(Ren.Step(function() AimButton:SetActive(MobileAimActive and Aim:IsEnabled()) end, {Rate = 0.05, Name = "MasacreAimButton"}))
end

--==============================================================================
-- UI
--==============================================================================
local Window = Library:CreateWindow({Name = "Masacre Script"})
local Controls = {}
local function notify(title, content, emoji) Library:Notify({Title = title, Content = content, Emoji = emoji, Duration = 2}) end

local ESPTab = Window:CreateTab({Name = "ESP", Emoji = "👁️"})
local ESPSection = ESPTab:CreateSection({Name = "ESP Settings", Side = "Left"})
Controls.ESP = ESPSection:CreateToggle({Name = "Enable ESP", Default = false, Flag = "ESPEnabled", Callback = function(v) PlayerESP:SetEnabled(v) end})
ESPSection:CreateToggle({Name = "Use Boxes", Default = true, Flag = "ESPBoxes", Callback = function(v) PlayerESP:Set({Box = v, Name = v}) end})
ESPSection:CreateToggle({Name = "Use Highlights", Default = false, Flag = "ESPHighlights", Callback = function(v) PlayerESP:Set("Highlight", v) end})
ESPSection:CreateToggle({Name = "Show Health", Default = true, Flag = "ESPHealth", Callback = function(v) PlayerESP:Set("HealthBar", v) end})
ESPSection:CreateToggle({Name = "Show Distance", Default = true, Flag = "ESPDistance", Callback = function(v) ShowDistances = v end})

local ESPFilters = ESPTab:CreateSection({Name = "Filters", Side = "Right"})
ESPFilters:CreateToggle({Name = "Team Check", Default = false, Flag = "ESPTeamCheck", Callback = function(v) PlayerESP:Set("TeamCheck", v) end})
ESPFilters:CreateToggle({Name = "Friend Check", Default = false, Flag = "ESPFriendCheck", Callback = function(v) Filters.ESPFriendCheck = v end})

local AimbotTab = Window:CreateTab({Name = "Aimbot", Emoji = "🎯"})
local AimbotSection = AimbotTab:CreateSection({Name = "Aimbot Settings", Side = "Left"})

local function setAimbot(value, announce)
    Aim:SetEnabled(value)
    updateMobileButtons()
    if announce then
        notify("Aimbot", value and ("Enabled" .. (IsMobile and " (use 🎯 button)" or " (hold RMB)")) or "Disabled", value and "✅" or "❌")
    end
end

local function setTargetEveryone(value)
    Filters.TargetEveryone = value
    notify("Aimbot Target", value and "Targeting ALL players" or "Targeting KILLER only", value and "🌐" or "🔪")
end

Controls.Aimbot = AimbotSection:CreateToggle({Name = "Enable Aimbot", Default = false, Flag = "AimbotEnabled", Callback = function(v) setAimbot(v, true) end})
Controls.TargetEveryone = AimbotSection:CreateToggle({Name = "Target Everyone", Default = false, Flag = "AimbotTargetAll", Callback = setTargetEveryone})
AimbotSection:CreateLabel("OFF = killer only | ON = everyone")
AimbotSection:CreateSlider({Name = "FOV (circle radius)", Min = 50, Max = 500, Default = 100, Flag = "AimbotFOV", Callback = function(v) Aim:Set("FOV", v) end})
AimbotSection:CreateSlider({Name = "Smoothness", Min = 1, Max = 20, Default = 5, Flag = "AimbotSmooth", Callback = function(v) Aim:Set("Smoothness", 1 / math.max(1, v)) end})
AimbotSection:CreateLabel("Smoothness: 1 = instant snap | 20 = very slow tracking")

local AimbotFilters = AimbotTab:CreateSection({Name = "Filters", Side = "Right"})
AimbotFilters:CreateToggle({Name = "Wall Check", Default = true, Flag = "AimbotWallCheck", Callback = function(v) Aim:Set("WallCheck", v) end})
AimbotFilters:CreateToggle({Name = "Team Check", Default = false, Flag = "AimbotTeamCheck", Callback = function(v) Aim:Set("TeamCheck", v) end})
AimbotFilters:CreateToggle({Name = "Friend Check", Default = false, Flag = "AimbotFriendCheck", Callback = function(v) Filters.AimFriendCheck = v end})

local FOVSection = AimbotTab:CreateSection({Name = "FOV Circle", Side = "Right"})
FOVSection:CreateToggle({Name = "Show FOV Circle", Default = true, Flag = "FOVCircleVisible", Callback = function(v) Aim:Set("ShowFOV", v) end})
FOVSection:CreateToggle({Name = "Filled Circle", Default = false, Flag = "FOVCircleFilled", Callback = function(v) Aim:Set("FOVFilled", v) end})
FOVSection:CreateSlider({Name = "Circle Thickness", Min = 1, Max = 5, Default = 1, Flag = "FOVCircleThickness", Callback = function(v) Aim:Set("FOVThickness", v) end})
local FOV_COLORS = {
    White = WHITE, Red = Color3.fromRGB(255, 0, 0), Green = Color3.fromRGB(0, 255, 0), Blue = Color3.fromRGB(0, 150, 255),
    Yellow = Color3.fromRGB(255, 255, 0), Cyan = Color3.fromRGB(0, 255, 255), Purple = Color3.fromRGB(180, 0, 255),
}
FOVSection:CreateDropdown({
    Name = "Circle Color", Values = {"White", "Red", "Green", "Blue", "Yellow", "Cyan", "Purple"}, Default = "White", Flag = "FOVCircleColor",
    Callback = function(v) Aim:Set("FOVColor", FOV_COLORS[v] or WHITE) end,
})

local MiscTab = Window:CreateTab({Name = "Misc", Emoji = "⚙️"})
local MiscSection = MiscTab:CreateSection({Name = "Features", Side = "Left"})
Controls.Light = MiscSection:CreateToggle({
    Name = "Light Helmet", Default = false, Flag = "LightHelmet",
    Callback = function(v)
        if HelmetLight:IsEnabled() == v then return end
        HelmetLight:SetEnabled(v)
        notify("Light Helmet", v and "Enabled" or "Disabled", v and "💡" or "❌")
    end,
})
Controls.Noclip = MiscSection:CreateToggle({
    Name = "Noclip", Default = false, Flag = "Noclip",
    Callback = function(v)
        NoclipFeature:SetEnabled(v)
        notify("Noclip", v and "Enabled" or "Disabled", v and "👻" or "❌")
    end,
})
Controls.Sprint = MiscSection:CreateToggle({
    Name = "Infinite Sprint", Default = false, Flag = "SprintEnabled",
    Callback = function(v)
        SprintFeature:SetEnabled(v)
        SprintButton:SetActive(false)
        updateMobileButtons()
        notify("Sprint", v and ("Enabled" .. (IsMobile and " (tap 🏃 button)" or " (hold Shift)")) or "Disabled", v and "🏃" or "❌")
    end,
})
MiscSection:CreateLabel("No Jump Cooldown is always active")

local ScriptControls = MiscTab:CreateSection({Name = "Script Controls", Side = "Right"})
ScriptControls:CreateButton({Name = "Disable All Features", Callback = function()
    for _, control in pairs(Controls) do pcall(control.Set, control, false) end
    for _, feature in ipairs({PlayerESP, Aim, HelmetLight, NoclipFeature, SprintFeature}) do feature:Disable() end
    Filters.TargetEveryone = false
    updateMobileButtons()
    Library:Notify({Title = "Settings", Content = "All features disabled", Emoji = "✅"})
end})
ScriptControls:CreateButton({Name = "Destroy Script", Callback = function() Library:Unload() end})

local HelpTab = Window:CreateTab({Name = "Help", Emoji = "❓"})
local KeybindsSection = HelpTab:CreateSection({Name = "Keybinds (PC)", Side = "Left"})
KeybindsSection:CreateLabel("Feature shortcuts are editable in the Keybind Manager")
KeybindsSection:CreateLabel("Managed: Aimbot, Target Everyone, Light Helmet, Noclip, Sprint")
KeybindsSection:CreateLabel("RMB (hold) = Aim at target")
KeybindsSection:CreateLabel("The UI visibility shortcut is managed there too")
local MobileSection = HelpTab:CreateSection({Name = "Mobile Controls", Side = "Right"})
MobileSection:CreateLabel("🎯 button appears when Aimbot is ON")
MobileSection:CreateLabel("Hold 🎯 to aim, release to stop")
MobileSection:CreateLabel("🏃 button appears when Sprint is ON")
MobileSection:CreateLabel("Tap 🏃 to toggle sprint (green = active)")
MobileSection:CreateLabel("Both buttons are draggable anywhere on screen")
local InfoSection = HelpTab:CreateSection({Name = "How It Works", Side = "Left"})
InfoSection:CreateLabel("ESP: Shows players through walls with boxes/highlights and health bars")
InfoSection:CreateLabel("Aimbot: FOV circle always shows when aimbot is ON")
InfoSection:CreateLabel("Target Everyone OFF = aims at killer only. ON = aims at anyone")
InfoSection:CreateLabel("Noclip: Walk through walls; its shortcut is managed by RenLib")
InfoSection:CreateLabel("Sprint: Hold its managed PC shortcut or tap the mobile button for speed 20")
InfoSection:CreateLabel("Light Helmet: Adds a light to your head for dark maps")
InfoSection:CreateLabel("No Jump Cooldown: Always active, jump immediately after landing")

--==============================================================================
-- Keybinds (PC)
--==============================================================================
-- The UI toggle owns the state: setting it runs its callback (and the notification) once.
local function bindToggle(keybind, getState, control, apply)
    Session:Give(Ren.Input.Bind(keybind, {Library = Library, Press = function()
        local value = not getState()
        pcall(control.Set, control, value)
        if getState() ~= value then apply(value) end
    end}))
end

bindToggle(AimbotToggleKeybind, function() return Aim:IsEnabled() end, Controls.Aimbot, function(v) setAimbot(v, true) end)
bindToggle(TargetModeKeybind, function() return Filters.TargetEveryone end, Controls.TargetEveryone, setTargetEveryone)
bindToggle(LightHelmetKeybind, function() return HelmetLight:IsEnabled() end, Controls.Light, function(v) HelmetLight:SetEnabled(v) end)
bindToggle(NoclipKeybind, function() return NoclipFeature:IsEnabled() end, Controls.Noclip, function(v) NoclipFeature:SetEnabled(v) end)

Library:Notify({
    Title = "Masacre Script",
    Content = IsMobile and "Loaded! Mobile mode active. Enable features to show buttons." or "Loaded! F:Aimbot B:TargetAll H:Light G:Noclip",
    Emoji = "🔥", Duration = 5,
})
