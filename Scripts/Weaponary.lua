-- Weaponary — Ultimate Aimbot + ESP — made by xsakyx for RenCore — UNC-S v1
-- Aimbot targets workspace.Hitboxes[UserId].HitboxHead and always ignores dead players.

local Ren = loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("Weaponary")
local RenLib = Ren.UI.Start(Session)
local ESP, Aimbot, Game = Ren.ImportAll("Universal/ESP", "Universal/Aimbot", "Special/Weaponary")

local Players = Ren.Services.Players

--==============================================================================
-- Features
--==============================================================================
local PlayerESP = Session:Give(ESP.new({
    Modes = {"Box", "Name", "Health", "HealthBar", "Distance"},
    BoxThickness = 2,
    TextSize = 14,
    NameColor = Color3.fromRGB(255, 255, 255),
    DistanceColor = Color3.fromRGB(200, 200, 200),
    DistanceFormat = "%dm",
    HealthFormat = "{hp}/{max} HP",
    HealthColorMode = "Tiered",
    HealthBarSide = "Bottom",
    HealthBarWidth = 4,
    TracerColor = Color3.fromRGB(255, 255, 255),
    MaxDistance = 2000,
}))

local Accuracy = 5
local Aim = Session:Give(Aimbot.new({
    GetTargets = Game.HitboxTargets,
    GetAimPart = function(target) return target.Root end,
    FOV = 150,
    FOVThickness = 2,
    StandbyFOV = true,
    Smoothness = Accuracy / 10,
    WallCheckPassThrough = true,
    WallCheckIgnore = Game.VisibilityIgnore,
    MaxDistance = math.huge,
}))

--==============================================================================
-- UI
--==============================================================================
local HotkeyLabel
local AimbotKeybind = RenLib:RegisterKeybind({
    Name = "Aimbot Toggle", Default = "X", Flag = "WeaponaryAimbotKey", Mode = "Press",
    OnChanged = function(keyName)
        if HotkeyLabel then HotkeyLabel:SetText("Hotkey: Press " .. keyName .. " to toggle") end
    end,
})

local Window = RenLib:CreateWindow({
    Name = "Ultimate Aimbot + ESP V2.1", SidebarMode = "Dynamic", ShowUserProfile = true, EnableGlobalSearch = true,
})
local function notify(title, content, duration)
    RenLib:Notify({Title = title, Content = content, Duration = duration or 2, Image = 4483362458})
end

local MainTab = Window:CreateTab({Name = "Aimbot", Icon = 6031154871})
local ESPTab = Window:CreateTab({Name = "ESP", Icon = 6034316009})
local VisualsTab = Window:CreateTab({Name = "Visuals", Icon = 6034925618})
local SettingsTab = Window:CreateTab({Name = "Settings", Icon = 6031280882})
local DebugTab = Window:CreateTab({Name = "Debug", Icon = 6031091002})

local MainControls = MainTab:CreateSection({Name = "Controls", Side = "Left"})
local StatusLabel = MainControls:CreateLabel("Status: 🔴 Disabled - Press " .. AimbotKeybind:Get() .. " to enable")
local TargetLabel = MainControls:CreateLabel("Target: None")
HotkeyLabel = MainControls:CreateLabel("Hotkey: Press " .. AimbotKeybind:Get() .. " to toggle instantly")

local ESPControls = ESPTab:CreateSection({Name = "Controls", Side = "Left"})
local ESPStatusLabel = ESPControls:CreateLabel("ESP Status: 🔴 Disabled - Enable in ESP tab")
local ESPCountLabel = ESPControls:CreateLabel("Tracking: 0 players")

Aim:Set("OnTargetChanged", function(target)
    if target then
        TargetLabel:SetText("Target: " .. target.Player.Name)
    else
        TargetLabel:SetText(Aim:IsEnabled() and "Target: None in FOV" or "Target: None")
    end
end)

local AimbotToggle
local function setAimbot(value, announce)
    Aim:SetEnabled(value)
    StatusLabel:SetText(value and "Status: 🟢 ACTIVE (Anti-Death ON)" or "Status: 🔴 Disabled")
    if not value then TargetLabel:SetText("Target: None") end
    if announce then
        print(value and "🎯 Aimbot ENABLED (anti-death active)" or "🎯 Aimbot DISABLED")
        notify(value and "Aimbot Enabled" or "Aimbot Disabled", value and "Locking targets (ignoring dead players)" or "Aimbot is now off")
    end
end

local MainSection2 = MainTab:CreateSection({Name = "🎯 Aimbot Controls", Side = "Right"})
MainSection2:CreateParagraph({Title = "Anti-Death Protection", Content = "✅ Built-in! Aimbot automatically ignores dead players. No need to toggle - always active for your safety."})
AimbotToggle = MainSection2:CreateToggle({Name = "Enable Aimbot", Default = false, Flag = "AimbotEnabled", Callback = function(v) setAimbot(v, false) end})

local MainSection3 = MainTab:CreateSection({Name = "⚙️ Aimbot Settings", Side = "Left"})
MainSection3:CreateSlider({Name = "FOV Radius", Min = 50, Max = 500, Step = 10, Default = 150, Flag = "FOVRadius", Callback = function(v) Aim:Set("FOV", v) end})
MainSection3:CreateSlider({
    Name = "Accuracy (Speed)", Min = 1, Max = 10, Step = 1, Default = 5, Flag = "Accuracy",
    Callback = function(v) Accuracy = v Aim:Set("Smoothness", v / 10) end,
})
MainSection3:CreateParagraph({Title = "Accuracy Guide", Content = "1-3: Smooth & Slow (Legit)\n4-6: Balanced (Recommended)\n7-10: Fast & Snappy (Rage)"})

local ESPSection2 = ESPTab:CreateSection({Name = "👁️ ESP Controls", Side = "Right"})
ESPSection2:CreateToggle({
    Name = "Enable ESP", Default = false, Flag = "ESPEnabled",
    Callback = function(v)
        PlayerESP:SetEnabled(v)
        ESPStatusLabel:SetText(v and "ESP Status: 🟢 ACTIVE" or "ESP Status: 🔴 Disabled")
        if v then notify("ESP Enabled", "Player information visible") end
    end,
})

local ESPSection3 = ESPTab:CreateSection({Name = "📋 Display Options", Side = "Left"})
for _, info in ipairs({
    {"Show Box", "ShowBox", "Box", true}, {"Show Name", "ShowName", "Name", true}, {"Show Health", "ShowHealth", "Health", true},
    {"Show Health Bar", "ShowHealthBar", "HealthBar", true}, {"Show Distance", "ShowDistance", "Distance", true},
    {"Show Tracers", "ShowTracers", "Tracer", false},
}) do
    ESPSection3:CreateToggle({Name = info[1], Default = info[4], Flag = info[2], Callback = function(v) PlayerESP:Set(info[3], v) end})
end

local ESPSection4 = ESPTab:CreateSection({Name = "⚙️ ESP Settings", Side = "Right"})
ESPSection4:CreateSlider({Name = "Max Distance (meters)", Min = 100, Max = 5000, Step = 100, Default = 2000, Flag = "MaxDistance", Callback = function(v) PlayerESP:Set("MaxDistance", v) end})
ESPSection4:CreateSlider({Name = "Text Size", Min = 10, Max = 20, Step = 1, Default = 14, Flag = "TextSize", Callback = function(v) PlayerESP:Set("TextSize", v) end})
ESPSection4:CreateSlider({Name = "Box Thickness", Min = 1, Max = 5, Step = 1, Default = 2, Flag = "BoxThickness", Callback = function(v) PlayerESP:Set("BoxThickness", v) end})
ESPSection4:CreateToggle({Name = "Team Check (ESP)", Default = false, Flag = "ESPTeamCheck", Callback = function(v) PlayerESP:Set("TeamCheck", v) end})

local VisualsSection1 = VisualsTab:CreateSection({Name = "🎨 FOV Circle", Side = "Left"})
VisualsSection1:CreateToggle({Name = "Show FOV Circle", Default = true, Flag = "ShowFOV", Callback = function(v) Aim:Set("ShowFOV", v) end})
VisualsSection1:CreateColorPicker({Name = "FOV Circle Color", Default = Color3.fromRGB(255, 255, 255), Flag = "FOVColor", Callback = function(v) Aim:Set("FOVColor", v) end})
VisualsSection1:CreateSlider({Name = "FOV Circle Thickness", Min = 1, Max = 5, Step = 1, Default = 2, Flag = "FOVThickness", Callback = function(v) Aim:Set("FOVThickness", v) end})
VisualsSection1:CreateToggle({
    Name = "Filled FOV Circle", Default = false, Flag = "FOVFilled",
    Callback = function(v) Aim:Set({FOVFilled = v, FOVTransparency = v and 0.8 or 0}) end,
})

local VisualsSection2 = VisualsTab:CreateSection({Name = "🎨 ESP Colors", Side = "Right"})
VisualsSection2:CreateColorPicker({Name = "Box Color", Default = Color3.fromRGB(255, 255, 255), Flag = "BoxColor", Callback = function(v) PlayerESP:Set("BoxColor", v) end})
VisualsSection2:CreateColorPicker({Name = "Name Color", Default = Color3.fromRGB(255, 255, 255), Flag = "NameColor", Callback = function(v) PlayerESP:Set("NameColor", v) end})
VisualsSection2:CreateColorPicker({Name = "Distance Color", Default = Color3.fromRGB(200, 200, 200), Flag = "DistanceColor", Callback = function(v) PlayerESP:Set("DistanceColor", v) end})
VisualsSection2:CreateColorPicker({Name = "Tracer Color", Default = Color3.fromRGB(255, 255, 255), Flag = "TracerColor", Callback = function(v) PlayerESP:Set("TracerColor", v) end})
VisualsSection2:CreateParagraph({Title = "Health Bar Colors", Content = "Health bar automatically changes:\n• Green (>75%)\n• Yellow (50-75%)\n• Orange (25-50%)\n• Red (<25%)"})

local SettingsSection1 = SettingsTab:CreateSection({Name = "🔧 Aimbot Advanced", Side = "Left"})
SettingsSection1:CreateToggle({Name = "Team Check (Aimbot)", Default = false, Flag = "TeamCheck", Callback = function(v) Game.Config.TeamCheck = v end})
SettingsSection1:CreateToggle({
    Name = "Visibility Check (Wall Check)", Default = false, Flag = "VisibilityCheck",
    Callback = function(v)
        Aim:Set("WallCheck", v)
        if v then notify("Wall Check Enabled", "Only targeting visible enemies") end
    end,
})
SettingsSection1:CreateParagraph({Title = "Visibility Check Info", Content = "When enabled, aimbot ignores targets behind walls. Hitboxes are properly filtered!\n\nRecommended: Keep OFF for maximum locks."})

local SettingsSection2 = SettingsTab:CreateSection({Name = "🛡️ Anti-Death System", Side = "Right"})
SettingsSection2:CreateParagraph({Title = "Anti-Death Protection", Content = "✅ ALWAYS ACTIVE\n\nThe aimbot automatically detects and ignores:\n• Dead players (0 HP)\n• Dying players\n• Respawning players\n\nThis prevents locking onto corpses and ensures you only target alive enemies."})

local SettingsSection3 = SettingsTab:CreateSection({Name = "⌨️ Hotkey", Side = "Left"})
SettingsSection3:CreateParagraph({Title = "Toggle Hotkey", Content = "The aimbot shortcut is registered in RenLib's Keybind Manager, where it can be edited, reset, saved, and autoloaded."})
SettingsSection3:CreateButton({Name = "Show Current Hotkey", Callback = function() notify("Hotkey Test", "Press " .. AimbotKeybind:Get() .. " to toggle aimbot") end})

--==============================================================================
-- Debug
--==============================================================================
local function healthOf(player)
    local humanoid = player and player.Character and player.Character:FindFirstChild("Humanoid")
    if not humanoid then return 0, 100 end
    return humanoid.Health, humanoid.MaxHealth
end

local DebugSection1 = DebugTab:CreateSection({Name = "🔍 Detection Tests", Side = "Left"})
DebugSection1:CreateButton({Name = "Test Hitbox Detection", Callback = function()
    local hitboxes = Game.Folder()
    if not hitboxes then
        print("❌ Hitboxes folder not found!")
        notify("Error", "Hitboxes folder not found!", 3)
        return
    end
    local active, empty, dead, alive = 0, 0, 0, 0
    print("\n" .. string.rep("=", 60) .. "\n🔍 HITBOX DETECTION TEST\n" .. string.rep("=", 60))
    for _, folder in ipairs(hitboxes:GetChildren()) do
        if folder:IsA("Folder") then
            local count = #folder:GetChildren()
            if count > 0 then
                active += 1
                local player = Game.PlayerFromFolder(folder)
                local isAlive = player and Game.IsAlive(player)
                if isAlive then alive += 1 else dead += 1 end
                print(("\n✅ Active Hitbox: %s\n   Player: %s\n   Status: %s\n   Children: %d\n   Has Head: %s"):format(
                    folder.Name, player and player.Name or "Unknown", isAlive and "🟢 ALIVE" or "💀 DEAD", count,
                    folder:FindFirstChild("HitboxHead") and "Yes" or "No"))
                if isAlive then
                    local hp, max = healthOf(player)
                    print(("   Health: %d/%d (%.1f%%)"):format(math.floor(hp), math.floor(max), hp / math.max(max, 1) * 100))
                end
            else
                empty += 1
            end
        end
    end
    print(("%s\n📊 Summary:\n   Total Active: %d\n   🟢 Alive: %d (will be targeted)\n   💀 Dead: %d (will be ignored)\n   Empty Slots: %d\n%s\n"):format(
        string.rep("=", 60), active, alive, dead, empty, string.rep("=", 60)))
    notify("Detection Test", ("%d alive, %d dead"):format(alive, dead), 3)
end})

DebugSection1:CreateButton({Name = "Show Current Targets", Callback = function()
    local targets = Game.HitboxTargets()
    print("\n🎯 CURRENT VALID TARGETS:")
    for i, target in ipairs(targets) do
        local hp, max = healthOf(target.Player)
        print(("[%d] %s | HP: %d/%d | Status: 🟢 ALIVE"):format(i, target.Player.Name, math.floor(hp), math.floor(max)))
    end
    print("Total: " .. #targets .. " targetable players\n")
    notify("Valid Targets", #targets .. " alive targets")
end})

DebugSection1:CreateButton({Name = "Test Visibility System", Callback = function()
    local targets = Game.HitboxTargets()
    local center = Ren.ScreenCenter()
    print("\n" .. string.rep("=", 60) .. "\n👁️ VISIBILITY TEST\n" .. string.rep("=", 60))
    if #targets == 0 then print("❌ No valid targets found!") end
    for i, target in ipairs(targets) do
        local visible = Ren.IsVisible(target.Root.Position, {Target = target.Model, Ignore = Game.VisibilityIgnore(), PassThrough = true})
        local screen, onScreen = Ren.WorldToScreen(target.Root.Position)
        local inFOV = (screen - center).Magnitude <= Aim:Get("FOV")
        local isAlive = Game.IsAlive(target.Player)
        local function yes(b) return b and "✅ YES" or "❌ NO" end
        print(("\n[%d] %s\n   Alive: %s\n   Visible: %s\n   On Screen: %s\n   In FOV: %s\n   Would Lock: %s"):format(
            i, target.Player.Name, yes(isAlive), yes(visible), yes(onScreen), yes(inFOV), yes(visible and onScreen and inFOV and isAlive)))
    end
    print(string.rep("=", 60) .. "\n")
    notify("Visibility Test", "Results in console (F9)", 3)
end})

local DebugSection2 = DebugTab:CreateSection({Name = "📊 Statistics", Side = "Right"})
DebugSection2:CreateButton({Name = "Show All Stats", Callback = function()
    local target = Aim:GetTarget()
    local e = PlayerESP.Options
    print(("\n📊 SYSTEM STATISTICS:\nAIMBOT:\n   Enabled: %s\n   FOV Radius: %d\n   Accuracy: %d\n   Anti-Death: ✅ ACTIVE (Always On)\n   Show FOV: %s\n   Team Check: %s\n   Visibility Check: %s\n   Current Target: %s"):format(
        tostring(Aim:IsEnabled()), Aim:Get("FOV"), Accuracy, tostring(Aim:Get("ShowFOV")), tostring(Game.Config.TeamCheck),
        tostring(Aim:Get("WallCheck")), target and target.Player.Name or "None"))
    print(("ESP:\n   Enabled: %s\n   Show Box: %s\n   Show Name: %s\n   Show Health: %s\n   Show Health Bar: %s\n   Show Distance: %s\n   Show Tracers: %s\n   Max Distance: %dm\n   Players Tracked: %d\n"):format(
        tostring(PlayerESP:IsEnabled()), tostring(e.Box), tostring(e.Name), tostring(e.Health), tostring(e.HealthBar),
        tostring(e.Distance), tostring(e.Tracer), e.MaxDistance, #Players:GetPlayers() - 1))
    notify("Statistics", "Full stats in console (F9)")
end})
DebugSection2:CreateButton({Name = "Test ESP System", Callback = function()
    print("\n🎨 ESP SYSTEM TEST:\n   Visible ESP: " .. PlayerESP:GetCount() .. "\n   ESP Enabled: " .. tostring(PlayerESP:IsEnabled()))
    notify("ESP Test", PlayerESP:GetCount() .. " ESPs visible")
end})

local DebugSection3 = DebugTab:CreateSection({Name = "🛠️ Performance", Side = "Left"})
DebugSection3:CreateButton({Name = "Refresh All Systems", Callback = function()
    if Aim:IsEnabled() then Aim:Disable() task.wait(0.1) Aim:Enable() end
    if PlayerESP:IsEnabled() then PlayerESP:Disable() task.wait(0.1) PlayerESP:Enable() end
    print("✅ All systems refreshed!")
    notify("Refreshed", "All systems restarted")
end})

Session:Give(Ren.Step(function()
    ESPCountLabel:SetText("Tracking: " .. PlayerESP:GetCount() .. " players")
end, {Rate = 0.5, Name = "WeaponaryLabels"}))

Session:Give(Ren.Input.Bind(AimbotKeybind, {
    Library = RenLib,
    Press = function()
        local value = not Aim:IsEnabled()
        setAimbot(value, true)
        pcall(AimbotToggle.Set, AimbotToggle, value)
    end,
}))

notify("Ultimate Aimbot + ESP Loaded", "Press " .. AimbotKeybind:Get() .. " to toggle | Anti-Death: Always Active", 5)
print("\n✅ Ultimate Aimbot + ESP V2.1 loaded — press " .. AimbotKeybind:Get() .. " to toggle aimbot")
print("🎯 Target: workspace.Hitboxes[UserId].HitboxHead  |  🛡️ Anti-death protection always active")
