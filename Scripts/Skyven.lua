-- Skyven Script v3.0 — by xsakyx — RenCore UNC-S v1
-- Resource ESP (items + island water), player ESP, flight, auto daily tasks, teleports.

local Ren = loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("Skyven")
local RenLib = Ren.UI.Start(Session)
local ESP, Fly, Teleport, Game = Ren.ImportAll("Universal/ESP", "Universal/Fly", "Universal/Teleport", "Special/Skyven")

local VERSION = "3.0.0"
local State = {AutoTasks = false, DisableRollChecks = false, SelectedPlayer = nil, SelectedItem = nil}

--==============================================================================
-- Features
--==============================================================================
local function highlightESP(provider, fill, outline, fillTransparency, textColor)
    return Session:Give(ESP.new({
        GetTargets = provider,
        Modes = {"Highlight", "Billboard"},
        HighlightFillColor = fill,
        HighlightOutlineColor = outline,
        HighlightFillTransparency = fillTransparency,
        Color = textColor,
        BillboardShowDistance = false,
        BillboardOffset = Vector3.new(0, 3, 0),
        MaxDistance = math.huge,
        RefreshRate = 0.2,
    }))
end

local ItemESP = highlightESP(Game.ItemTargets, Color3.new(1, 1, 0), Color3.new(1, 0, 0), 0.3, Color3.new(1, 1, 1))
local WaterESP = highlightESP(Game.WaterTargets, Color3.new(0, 0.8, 1), Color3.new(0, 0.4, 1), 0.4, Color3.new(1, 1, 1))
local PlayerESP = highlightESP(Ren.Targets.Players({IncludeDead = true}), Color3.new(1, 0, 0), Color3.new(0.5, 0, 0), 0.5, Color3.new(1, 0, 0))

local Flight = Session:Give(Fly.new({
    Method = "Legacy", Speed = 200, Acceleration = 0, DownKey = "LeftShift", FlatForward = false,
}))

--==============================================================================
-- UI
--==============================================================================
local Window = RenLib:CreateWindow({Name = "Skyven Script", Subtitle = "v" .. VERSION .. " • by xsakyx"})
local function notify(content, duration) RenLib:Notify({Title = "Skyven", Content = content, Duration = duration or 3}) end

local MainTab = Window:CreateTab({Name = "Main", Icon = 6034316009})
local FeatureSection = MainTab:CreateSection({Name = "Main", Side = "Left"})
FeatureSection:CreateToggle({
    Name = "Resource ESP", Default = false, Flag = "SkyvenResourceESP",
    Callback = function(v) ItemESP:SetEnabled(v) WaterESP:SetEnabled(v) end,
})
FeatureSection:CreateToggle({Name = "Player ESP", Default = false, Flag = "SkyvenPlayerESP", Callback = function(v) PlayerESP:SetEnabled(v) end})

local FlightSection = MainTab:CreateSection({Name = "Flight", Side = "Right"})
FlightSection:CreateToggle({
    Name = "Fly", Default = false, Flag = "SkyvenFly",
    Callback = function(v)
        Flight:SetEnabled(v)
        if v then
            notify(Flight:IsFlying() and ("Flying enabled! Speed: " .. Flight:Get("Speed")) or "Failed to start flying!")
        end
    end,
})
FlightSection:CreateSlider({
    Name = "Fly Speed", Min = 50, Max = 1000, Default = 200, Flag = "SkyvenFlySpeed",
    Callback = function(v)
        Flight:Set("Speed", v)
        if Flight:IsFlying() then notify("Fly speed updated: " .. v, 1) end
    end,
})
FlightSection:CreateLabel("WASD to move, Space up, Left Shift down")

local TasksSection = MainTab:CreateSection({Name = "Tasks", Side = "Left"})
TasksSection:CreateToggle({
    Name = "Auto Do Tasks", Default = false, Flag = "SkyvenAutoTasks",
    Callback = function(v)
        State.AutoTasks = v
        if v then
            notify("Auto Tasks Enabled!", 2)
            Session:Set("tasks", Ren.Every(5, function()
                if not State.AutoTasks then return end
                local _, message = Game.AutoCompleteTasks(State.DisableRollChecks)
                notify(message, 5)
            end, "SkyvenTasks"))
        else
            Session:Set("tasks", nil)
            notify("Auto Tasks Disabled!", 2)
        end
    end,
})
TasksSection:CreateToggle({
    Name = "Disable Roll Checks", Default = false, Flag = "SkyvenRollChecks",
    Callback = function(v)
        State.DisableRollChecks = v
        notify("Roll checks " .. (v and "disabled" or "enabled"), 2)
    end,
})

local TeleportTab = Window:CreateTab({Name = "Teleport", Icon = 6031260800})
local PlayerTeleport = TeleportTab:CreateSection({Name = "Teleport to Player", Side = "Left"})
local PlayerDropdown = PlayerTeleport:CreateDropdown({
    Name = "Select Player", Values = Ren.PlayerNames(), Default = nil, Multi = false,
    Callback = function(name) State.SelectedPlayer = name end,
})
PlayerTeleport:CreateButton({Name = "Teleport", Callback = function()
    if not State.SelectedPlayer then notify("Please select a player first!") return end
    local ok = Teleport.ToPlayer(State.SelectedPlayer, CFrame.new(0, 3, 0))
    notify(ok and ("Teleported to " .. State.SelectedPlayer) or "Player not found or has no character!", ok and 2 or 3)
end})
PlayerTeleport:CreateButton({Name = "Refresh Players", Callback = function()
    pcall(PlayerDropdown.Refresh, PlayerDropdown, Ren.PlayerNames())
end})

local ItemTeleport = TeleportTab:CreateSection({Name = "Teleport to Item", Side = "Right"})
local ItemDropdown = ItemTeleport:CreateDropdown({
    Name = "Item Filter", Values = {"Any", table.unpack(Game.ItemNames())}, Default = "Any", Multi = false,
    Callback = function(name) State.SelectedItem = name ~= "Any" and name or nil end,
})
ItemTeleport:CreateButton({Name = "Teleport to Nearest Item", Callback = function()
    if not workspace:FindFirstChild("Items") then notify("Items folder not found!") return end
    local item = Teleport.Nearest(Game.Items(), State.SelectedItem)
    if item then
        Teleport.ToInstance(item, 3)
        notify("Teleported to " .. item.Name, 2)
    else
        notify("No items found!")
    end
end})
ItemTeleport:CreateButton({Name = "Refresh Item List", Callback = function()
    pcall(ItemDropdown.Refresh, ItemDropdown, {"Any", table.unpack(Game.ItemNames())})
end})

local CreditsTab = Window:CreateTab({Name = "Credits", Icon = 6022668898})
local CreditsSection = CreditsTab:CreateSection({Name = "Skyven Script", Side = "Left"})
CreditsSection:CreateParagraph({Title = "Skyven Script v" .. VERSION, Content = "Created by xsakyx for RenCore.\nThemes, transparency and the toggle key live in RenLib Settings."})

Session:Give(Ren.Services.Players.PlayerAdded:Connect(function() pcall(PlayerDropdown.Refresh, PlayerDropdown, Ren.PlayerNames()) end))
Session:Give(Ren.Services.Players.PlayerRemoving:Connect(function()
    task.defer(function() pcall(PlayerDropdown.Refresh, PlayerDropdown, Ren.PlayerNames()) end)
end))

task.delay(1, function() notify("RenD: Skyven v" .. VERSION .. " Loaded!", 4) end)
print("Skyven Script v" .. VERSION .. " — by xsakyx — toggle the UI with the RenLib toggle key")
