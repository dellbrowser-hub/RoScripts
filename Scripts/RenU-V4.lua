-- RenD Hub V4 — universal script — RenCore UNC-S v1
-- Aimbot, highlight + name tag ESP, flight, noclip, follow modes, teleports, invisibility, stats, fullbright.

local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local MODULES = {"Universal/ESP", "Universal/Aimbot", "Universal/Fly", "Universal/Noclip", "Universal/Invisible",
    "Universal/ClickTeleport", "Universal/Follow", "Universal/Humanoid", "Universal/InfiniteJump", "Universal/Lighting", "Universal/Teleport"}

local function start()
    local Session = Ren.Session("RenDHub")
    Ren.UI.Warmup()
    local ESP, Aimbot, Fly, Noclip, Invisible, ClickTeleport, Follow, Humanoid, InfiniteJump, Lighting, Teleport = Ren.ImportAll(table.unpack(MODULES))
    local RenLib = Ren.UI.Start(Session)
    local Players = Ren.Services.Players
    local Profile = Ren.Profile({AimParts = {"Head", "HumanoidRootPart"}, WallRays = 4})

    --==========================================================================
    -- Features
    --==========================================================================
    local Aim = Session:Give(Aimbot.new({
        Profile = Profile, TeamCheck = true, WallCheck = true,
        FOV = 100, FOVColor = Color3.fromRGB(255, 0, 0),
        Smoothness = 0.15, Adaptive = true, AdaptiveMin = 0, SnapRadius = 5,
        Sticky = true, StickyBreakMultiplier = 1.1, SwitchThreshold = 0.7,
        Prediction = 0.12, PredictionDistanceScale = true, MaxDistance = math.huge,
    }))
    local PlayerESP = Session:Give(ESP.new({
        Profile = Profile, TeamCheck = true,
        Modes = {"Highlight", "Billboard", "HealthBar", "Distance"},
        Color = Color3.fromRGB(255, 50, 50), MaxDistance = 5000, RefreshRate = 0.05,
    }))
    local Flight = Session:Give(Fly.new({Speed = 60, Acceleration = 10, DownKey = "LeftControl"}))
    local NoclipFeature = Session:Give(Noclip.new())
    local Invisibility = Session:Give(Invisible.new())
    local ClickTP = Session:Give(ClickTeleport.new())
    local Interaction = Session:Give(Follow.new({Mode = "Follow", Distance = 5}))
    local Fullbright = Session:Give(Lighting.new({Preset = "Fullbright"}))
    local InfJump = Session:Give(InfiniteJump.new())
    local humanoid, camera = Ren.LocalHumanoid(), workspace.CurrentCamera
    local Stats = Session:Give(Humanoid.new({
        WalkSpeed = humanoid and humanoid.WalkSpeed or 16, JumpPower = humanoid and humanoid.JumpPower or 50,
        Gravity = workspace.Gravity, FieldOfView = camera and camera.FieldOfView or 70, Enabled = true,
    }))

    --==========================================================================
    -- UI
    --==========================================================================
    local Window = RenLib:CreateWindow({Name = "RenD Hub", Subtitle = "Universal · V4"})
    local function notify(title, content) RenLib:Notify({Title = title, Content = content, Duration = 2}) end

    -- Combat
    local Combat = Window:CreateTab({Name = "Combat", Icon = "Dashboard"})
    Aim:Controls(Combat:CreateSection({Name = "Aimbot", Side = "Left"}), {
        Keybind = "X", Parts = {"Head", "HumanoidRootPart", "UpperTorso"}, Checks = {"Wall", "Team", "Friend"}, Prediction = {Max = 0.3},
        FOV = {Min = 50, Max = 300},
    })
    PlayerESP:Controls(Combat:CreateSection({Name = "ESP", Side = "Right"}), {Keybind = "F2", Checks = {"Team", "Friend"}})

    -- Movement
    local Movement = Window:CreateTab({Name = "Movement", Icon = "Play"})
    local Character = Movement:CreateSection({Name = "Character", Side = "Left"})
    Stats:Controls(Character, {Stats = {"WalkSpeed", "JumpPower", "Gravity", "FieldOfView"}})
    InfJump:Controls(Character, {Name = "Infinite Jump"})

    local Advanced = Movement:CreateSection({Name = "Movement", Side = "Right"})
    Flight:Controls(Advanced, {Keybind = "F", Speed = {Min = 10, Max = 200}})
    NoclipFeature:Controls(Advanced, {Name = "Noclip", Keybind = "N"})
    ClickTP:Controls(Advanced, {Name = "Click Teleport", Description = "Click anywhere to teleport"})
    Advanced:CreateButton({Name = "Save Position", Callback = function()
        if Teleport.SavePosition() then notify("Position", "Saved") end
    end})
    Advanced:CreateButton({Name = "Return To Saved Position", Callback = function()
        if not Teleport.ReturnToSaved() then notify("Position", "Save a position first") end
    end})

    -- Players
    local PlayersTab = Window:CreateTab({Name = "Players", Icon = "Profile"})
    local Selected = nil
    local Target = PlayersTab:CreateSection({Name = "Player", Side = "Left"})
    local PlayerDropdown = Target:CreateDropdown({Name = "Player", Values = Ren.PlayerNames(), AllowNone = true, Default = nil,
        Callback = function(name) Selected = name end})
    local function refreshPlayers() pcall(PlayerDropdown.Refresh, PlayerDropdown, Ren.PlayerNames()) end
    Session:Give(Players.PlayerAdded:Connect(refreshPlayers))
    Session:Give(Players.PlayerRemoving:Connect(function() task.defer(refreshPlayers) end))
    Target:CreateButton({Name = "Teleport To Player", Primary = true, Callback = function()
        if not Selected or not Teleport.ToPlayer(Selected) then notify("Teleport", "Pick a player with a character") end
    end})

    local InteractionSection = PlayersTab:CreateSection({Name = "Interaction", Side = "Right"})
    Ren.UI.Choice(InteractionSection, Interaction, "Mode", {Name = "Mode", Values = {"Follow", "Backpack", "Head"}, Default = "Follow", Segmented = true})
    Ren.UI.Slider(InteractionSection, Interaction, "Distance", {Name = "Follow Distance", Min = 1, Max = 20, Default = 5})
    InteractionSection:CreateButton({Name = "Start", Primary = true, Callback = function()
        local player = Selected and Ren.FindPlayer(Selected)
        if not player then notify("Interaction", "Pick a player first") return end
        Flight:Disable()
        Interaction:Disable()
        Interaction.Target = player
        Interaction:Enable()
        notify("Interaction", Interaction:IsEnabled() and (Interaction:Get("Mode") .. " with " .. player.Name) or "Your character is not ready")
    end})
    InteractionSection:CreateButton({Name = "Stop", Callback = function() Interaction:Disable() end})

    -- Visuals
    local Visuals = Window:CreateTab({Name = "Visuals", Icon = "Glass"})
    local Self = Visuals:CreateSection({Name = "World", Side = "Left"})
    Fullbright:Controls(Self, {Name = "Fullbright"})
    Invisibility:Controls(Self, {Name = "Local Invisibility", Description = "Hides your character on your screen"})

    -- Home
    local Dash = Window:CreateDashboard({})
    local Live = Dash:AddCard({Name = "Session"})
    local TargetMetric = Live:CreateMetric({Name = "Aimbot Target", Value = "None"})
    Aim:Set("OnTargetChanged", function(target) TargetMetric:SetValue(target and target.Name or "None") end)
    local Actions = Dash:AddCard({Name = "Quick Actions"})
    Actions:CreateButton({Name = "Stop Everything", Callback = function()
        for _, feature in ipairs({Aim, PlayerESP, Flight, ClickTP, Interaction, NoclipFeature, Invisibility, Fullbright, InfJump}) do feature:Disable() end
        notify("Session", "All features stopped")
    end})
    Actions:CreateButton({Name = "Reset Character", Callback = function()
        local current = Ren.LocalHumanoid()
        if current then current.Health = 0 end
    end})
    Actions:CreateButton({Name = "Restart Hub", Callback = function()
        task.defer(function()
            Session:Destroy()
            task.wait()
            start()
        end)
    end})
end

start()
