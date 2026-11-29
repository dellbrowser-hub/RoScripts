---------------------------------------------------------
-- RenD Hub V4 — RenCore UNC-S v1
-- Universal hub: aimbot, highlight + card ESP, flight, noclip, follow modes,
-- click teleport, invisibility, character stats, fullbright.
---------------------------------------------------------
local Ren = loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()

local function startRenDHub()
    print("Starting RenD Hub...")

    local Session = Ren.Session("RenDHub")
    local RenLib = Ren.UI.Start(Session)
    local ESP, Aimbot, Fly, Noclip, Invisible, ClickTeleport, Follow, Humanoid, InfiniteJump, Lighting, Teleport = Ren.ImportAll(
        "Universal/ESP", "Universal/Aimbot", "Universal/Fly", "Universal/Noclip", "Universal/Invisible",
        "Universal/ClickTeleport", "Universal/Follow", "Universal/Humanoid", "Universal/InfiniteJump",
        "Universal/Lighting", "Universal/Teleport")

    local LocalPlayer = Ren.LocalPlayer
    local Filter = {TeamCheck = true}
    local function eligible(target)
        return not (Filter.TeamCheck and target.Player and Ren.SameTeam(target.Player, LocalPlayer))
    end
    local Targets = Ren.Targets.Cache(Ren.Targets.Players())

    --==========================================================================
    -- Features
    --==========================================================================
    local AutoLock = true
    local Aim = Session:Give(Aimbot.new({
        GetTargets = Targets,
        Filter = eligible,
        TargetPart = {"Head"},
        FOV = 100,
        FOVColor = Color3.fromRGB(255, 0, 0),
        FOVTransparency = 0.2,
        Smoothness = 0.15,
        Adaptive = true,
        AdaptiveMin = 0,
        SnapRadius = 5,
        Sticky = true,
        StickyBreakMultiplier = 1.1,
        SwitchThreshold = 0.7,
        Prediction = 0.12,
        PredictionDistanceScale = true,
        WallCheck = true,
        WallCheckRays = 4,
        MaxDistance = math.huge,
        Trigger = function() return AutoLock end,
    }))

    local PlayerESP = Session:Give(ESP.new({
        GetTargets = Targets,
        Filter = eligible,
        Modes = {"Highlight", "Billboard"},
        HighlightFillColor = Color3.fromRGB(255, 50, 50),
        HighlightOutlineColor = Color3.fromRGB(255, 255, 255),
        HighlightFillTransparency = 0.7,
        BillboardStyle = "Card",
        BillboardOffset = Vector3.new(0, 4, 0),
        DistanceFormat = "%dm",
        DistanceFrom = "Character",
        MaxDistance = math.huge,
        RefreshRate = 0.1,
    }))

    local Flight = Session:Give(Fly.new({Method = "Velocity", Speed = 60, Acceleration = 10, DownKey = "LeftControl"}))
    local NoclipFeature = Session:Give(Noclip.new())
    local Invisibility = Session:Give(Invisible.new())
    local ClickTP = Session:Give(ClickTeleport.new())
    local Interaction = Session:Give(Follow.new({Mode = "Follow", Distance = 5}))
    local Fullbright = Session:Give(Lighting.new({Preset = "Fullbright", Lock = true}))
    local InfJump = Session:Give(InfiniteJump.new())

    local startHumanoid = Ren.LocalHumanoid()
    local camera = workspace.CurrentCamera
    local Stats = Session:Give(Humanoid.new({
        WalkSpeed = startHumanoid and startHumanoid.WalkSpeed or 16,
        JumpPower = startHumanoid and startHumanoid.JumpPower or 50,
        Gravity = workspace.Gravity,
        FieldOfView = camera and camera.FieldOfView or 70,
        Enabled = true,
    }))

    --==========================================================================
    -- UI
    --==========================================================================
    local AutoLockToggleKeybind = RenLib:RegisterKeybind({Name = "Auto-lock Toggle", Default = "X", Flag = "AutoLockKey", Mode = "Press"})
    RenLib.ToggleKey = Enum.KeyCode.K

    local Window = RenLib:CreateWindow({
        Name = "RenD Hub", Icon = 6034316009, SidebarMode = "Dynamic", ShowUserProfile = true, EnableGlobalSearch = true,
    })
    local function notify(title, content, duration) RenLib:Notify({Title = title, Content = content, Duration = duration or 2}) end

    local HomeTab = Window:CreateTab({Name = "Home", Icon = 9080449299})
    local MovementTab = Window:CreateTab({Name = "Movement", Icon = 6031260800})
    local PlayersTab = Window:CreateTab({Name = "Players", Icon = 6022668898})
    local VisualsTab = Window:CreateTab({Name = "Visuals", Icon = 6034316009})
    local TargetingTab = Window:CreateTab({Name = "Targeting", Icon = 6031154871})
    local SettingsTab = Window:CreateTab({Name = "Settings", Icon = 6031280882})
    local UIControls = {}

    notify("RenD Hub", "Script executed successfully", 6.5)

    local function setFeature(feature, value, title, onText, offText)
        feature:SetEnabled(value)
        if title then notify(title, feature:IsEnabled() and onText or (offText or "Disabled")) end
    end

    -- Home
    local HomeSection = HomeTab:CreateSection({Name = "Session", Side = "Left"})
    HomeSection:CreateParagraph({Title = "RenD Hub V4", Content = "One active session, restartable UI, modern flight, follow modes, and persistent movement settings."})
    HomeSection:CreateButton({Name = "Stop Active Features", Callback = function()
        for _, feature in ipairs({Aim, PlayerESP, Flight, ClickTP, Interaction, NoclipFeature}) do feature:Disable() end
        for _, name in ipairs({"Aimbot", "ESP", "Flight", "ClickTeleport", "Noclip"}) do
            if UIControls[name] then pcall(UIControls[name].Set, UIControls[name], false) end
        end
        notify("Session", "Active movement and targeting stopped")
    end})
    HomeSection:CreateButton({Name = "Reset Character", Callback = function()
        local humanoid = Ren.LocalHumanoid()
        if humanoid then humanoid.Health = 0 end
    end})
    HomeSection:CreateButton({Name = "Restart UI", Callback = function()
        task.defer(function()
            Session:Destroy()
            task.wait()
            startRenDHub()
        end)
    end})

    -- Players
    local NavigationSection = PlayersTab:CreateSection({Name = "Player Navigation", Side = "Left"})
    local PlayerTeleportInput = NavigationSection:CreateInput({Name = "Player Name", Default = "", Placeholder = "Username or display name", Flag = "PlayerTeleportInput", Callback = function() end})
    NavigationSection:CreateButton({Name = "Teleport To Player", Callback = function()
        local ok = Teleport.ToPlayer(PlayerTeleportInput:Get() or "")
        if not ok then notify("Teleport", "Player or character not found") end
    end})

    local InteractionSection = PlayersTab:CreateSection({Name = "Player Interaction", Side = "Right"})
    local TargetPlayerInput = InteractionSection:CreateInput({Name = "Target Player", Default = "", Placeholder = "Enter player username", Flag = "TargetPlayerInput", Callback = function() end})
    InteractionSection:CreateDropdown({
        Name = "Interaction Mode", Values = {"Follow", "Backpack", "Head"}, Default = "Follow", Multi = false, Flag = "InteractionMode",
        Callback = function(mode) Interaction:Set("Mode", mode) end,
    })
    InteractionSection:CreateSlider({Name = "Follow Distance", Min = 1, Max = 20, Step = 1, Default = 5, Flag = "FollowDistance", Callback = function(v) Interaction:Set("Distance", v) end})
    InteractionSection:CreateButton({Name = "Start Interaction", Callback = function()
        local query = TargetPlayerInput:Get() or ""
        if query == "" then notify("No Target", "Please enter a player username first") return end
        local player = Teleport.FindPlayer(query)
        if not player then notify("Player Not Found", "Could not find: " .. query, 3) return end
        if player == LocalPlayer then notify("Invalid Target", "Choose another player") return end
        if Flight:IsEnabled() then Flight:Disable() pcall(UIControls.Flight.Set, UIControls.Flight, false) end
        Interaction:Disable()
        Interaction.Target = player
        Interaction:Enable()
        if Interaction:IsEnabled() then
            notify("Player Interaction", Interaction:Get("Mode") .. " started with " .. player.Name, 3)
        else
            notify("Character Error", "Your character is not ready")
        end
    end})
    InteractionSection:CreateButton({Name = "Stop Interaction", Callback = function()
        if Interaction:IsEnabled() then Interaction:Disable() notify("Player Interaction", "Stopped") end
    end})

    -- Movement
    local BasicMovement = MovementTab:CreateSection({Name = "Character Movement", Side = "Left"})
    BasicMovement:CreateSlider({Name = "Movement Speed", Min = 5, Max = 100, Step = 1, Default = Stats:Get("WalkSpeed"), Flag = "MovementSpeedSlider", Callback = function(v) Stats:Set("WalkSpeed", v) end})
    BasicMovement:CreateSlider({Name = "Jump Power", Min = 10, Max = 200, Step = 5, Default = Stats:Get("JumpPower"), Flag = "JumpPowerSlider", Callback = function(v) Stats:Set("JumpPower", v) end})
    BasicMovement:CreateSlider({Name = "World Gravity", Min = 0, Max = 300, Step = 5, Default = math.floor(Stats:Get("Gravity")), Flag = "GravitySlider", Callback = function(v) Stats:Set("Gravity", v) end})
    BasicMovement:CreateSlider({Name = "Camera Field of View", Min = 40, Max = 120, Step = 1, Default = math.floor(Stats:Get("FieldOfView")), Flag = "FieldOfViewSlider", Callback = function(v) Stats:Set("FieldOfView", v) end})
    BasicMovement:CreateToggle({Name = "Infinite Jump", Default = false, Flag = "InfiniteJump", Callback = function(v) InfJump:SetEnabled(v) end})

    local AdvancedMovement = MovementTab:CreateSection({Name = "Advanced Movement", Side = "Right"})
    UIControls.Noclip = AdvancedMovement:CreateToggle({Name = "Noclip", Default = false, Flag = "Noclip", Callback = function(v) setFeature(NoclipFeature, v, "Noclip", "Enabled") end})
    UIControls.ClickTeleport = AdvancedMovement:CreateToggle({Name = "Click Teleport", Default = false, Flag = "ClickTeleport", Callback = function(v) setFeature(ClickTP, v, "Click Teleport", "Enabled - Click anywhere to teleport") end})
    AdvancedMovement:CreateButton({Name = "Save Current Position", Callback = function()
        if Teleport.SavePosition() then notify("Position", "Current position saved") end
    end})
    AdvancedMovement:CreateButton({Name = "Return To Saved Position", Callback = function()
        if not Teleport.ReturnToSaved() then notify("Position", "Save a position first") end
    end})

    local FlightSection = MovementTab:CreateSection({Name = "Flight", Side = "Left"})
    FlightSection:CreateSlider({Name = "Fly Speed", Min = 10, Max = 200, Step = 5, Default = 60, Flag = "FlySpeedSlider", Callback = function(v) Flight:Set("Speed", v) end})
    UIControls.Flight = FlightSection:CreateToggle({
        Name = "Flight", Default = false, Flag = "Flight",
        Callback = function(v)
            if v and Interaction:IsEnabled() then Interaction:Disable() end
            Flight:SetEnabled(v)
            if v and not Flight:IsFlying() then notify("Flight", "Character is not ready") return end
            notify("Flight", v and "Enabled - WASD, Space, Left Ctrl" or "Disabled")
        end,
    })
    Flight:Set("OnStop", function() pcall(UIControls.Flight.Set, UIControls.Flight, false) end)

    -- Visuals
    local VisualPlayer = VisualsTab:CreateSection({Name = "Player Visuals", Side = "Left"})
    UIControls.ESP = VisualPlayer:CreateToggle({
        Name = "ESP", Default = false, Flag = "ESPEnabled",
        Callback = function(v)
            PlayerESP:SetEnabled(v)
            notify("Improved ESP", v and ("Enabled" .. (Filter.TeamCheck and " - teammates hidden" or " - all players shown")) or "Disabled", v and 3 or 2)
        end,
    })
    VisualPlayer:CreateToggle({
        Name = "Local Invisibility", Default = false, Flag = "Invisibility",
        Callback = function(v) setFeature(Invisibility, v, "Invisibility", "Enabled - You are now invisible to all players", "Disabled - You are now visible") end,
    })
    local Environment = VisualsTab:CreateSection({Name = "Environment", Side = "Right"})
    Environment:CreateToggle({Name = "Fullbright", Default = false, Flag = "Fullbright", Callback = function(v) Fullbright:SetEnabled(v) end})

    -- Targeting
    local TargetFilter = TargetingTab:CreateSection({Name = "Player Filters", Side = "Left"})
    TargetFilter:CreateToggle({
        Name = "Team Check", Default = true, Flag = "TeamCheck",
        Callback = function(v)
            Filter.TeamCheck = v
            Aim:ClearTarget()
            notify("Team Check", v and "Enabled - teammates are ignored" or "Disabled - all other players are eligible")
        end,
    })

    local AimbotControls = TargetingTab:CreateSection({Name = "Aimbot Controls", Side = "Right"})
    AimbotControls:CreateSlider({Name = "FOV Radius", Min = 50, Max = 300, Step = 10, Default = 100, Flag = "FOVSlider", Callback = function(v) Aim:Set("FOV", v) end})
    AimbotControls:CreateSlider({Name = "Aimbot Smoothness", Min = 1, Max = 100, Step = 1, Default = 15, Flag = "AimbotSmoothness", Callback = function(v) Aim:Set("Smoothness", v / 100) end})
    AimbotControls:CreateDropdown({
        Name = "Aim Target", Values = {"Head", "HumanoidRootPart", "UpperTorso"}, Default = "Head", Multi = false, Flag = "AimPart",
        Callback = function(part) Aim:Set("TargetPart", {part}) notify("Aimbot", "Aim target set to " .. part) end,
    })
    UIControls.Aimbot = AimbotControls:CreateToggle({
        Name = "Aimbot", Default = false, Flag = "AimbotEnabled",
        Callback = function(v)
            AutoLock = true
            Aim:SetEnabled(v)
            notify("Aimbot", v and ("Enabled - " .. AutoLockToggleKeybind:Get() .. " toggles auto-lock") or "Disabled", v and 3 or 2)
        end,
    })

    local ESPOptions = VisualsTab:CreateSection({Name = "ESP Details", Side = "Left"})
    ESPOptions:CreateToggle({Name = "Show Health Bar", Default = true, Flag = "ESPHealthBar", Callback = function(v) PlayerESP:Set("BillboardShowHealth", v) end})
    ESPOptions:CreateToggle({Name = "Show Distance", Default = true, Flag = "ESPDistance", Callback = function(v) PlayerESP:Set("BillboardShowDistance", v) end})
    AimbotControls:CreateParagraph({Title = "Aimbot Instructions", Content = "1. Use Team Check to ignore teammates\n2. Enable aimbot with the toggle button\n3. Adjust FOV radius and smoothness\n4. Choose aim target (Head/Body/Torso)\n5. Press '" .. AutoLockToggleKeybind:Get() .. "' to toggle auto-lock on or off"})
    ESPOptions:CreateParagraph({Title = "ESP Instructions", Content = "1. Toggle ESP to highlight eligible players\n2. Team Check hides teammates when enabled\n3. Health bars show current/max HP with color coding\n4. Distance shows how far players are from you\n5. Team changes refresh automatically"})

    -- Settings
    local StatusSection = SettingsTab:CreateSection({Name = "Feature Status", Side = "Left"})
    local StatusParagraph = StatusSection:CreateParagraph({Title = "Current Status", Content = "Loading status..."})
    local function onOff(b) return b and "Enabled" or "Disabled" end
    Session:Give(Ren.Every(2, function()
        local target = Aim:GetTarget()
        StatusParagraph:SetContent("Team Check: " .. onOff(Filter.TeamCheck)
            .. "\nAimbot: " .. onOff(Aim:IsEnabled()) .. ((Aim:IsEnabled() and target) and ("\nTarget: " .. target.Name) or "")
            .. "\nESP: " .. onOff(PlayerESP:IsEnabled())
            .. "\nFlight: " .. onOff(Flight:IsFlying())
            .. "\nInteraction: " .. (Interaction:IsEnabled() and Interaction:Get("Mode") or "Disabled")
            .. "\nInvisibility: " .. onOff(Invisibility:IsEnabled())
            .. "\nNoclip: " .. onOff(NoclipFeature:IsEnabled())
            .. "\nFullbright: " .. onOff(Fullbright:IsEnabled()))
    end, "RenDStatus"))

    local CreditsSection = SettingsTab:CreateSection({Name = "Credits & Info", Side = "Right"})
    CreditsSection:CreateParagraph({Title = "RenD Hub V4", Content = "Created by SoLoIsTe_Cry\nSession-safe UI, modern flight, repaired follow modes, team filtering, and organized feature tabs."})
    CreditsSection:CreateParagraph({Title = "Keybinds", Content = "UI and auto-lock shortcuts are editable in the Keybind Manager\nWASD - Flight movement\nSpace / Left Ctrl - Fly up / down\nMouse click - Click Teleport when enabled"})

    -- Auto-lock shortcut: persistent on/off while the aimbot is enabled
    Session:Give(Ren.Input.Bind(AutoLockToggleKeybind, {Library = RenLib, Press = function()
        if not Aim:IsEnabled() then return end
        AutoLock = not AutoLock
        if not AutoLock then
            Aim:ClearTarget()
            notify("Aimbot", "Auto-lock disabled")
        else
            local target = Aim:FindTarget()
            if target then Aim:SetTarget(target) end
            notify("Aimbot", "Auto-lock enabled" .. (target and (" - locked onto " .. target.Name) or ""))
        end
    end}))
end

startRenDHub()
