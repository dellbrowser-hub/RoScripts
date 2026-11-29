-- Skyven — by xsakyx — RenCore UNC-S v1
-- Resource ESP (items + island water), player ESP, flight, auto daily tasks, teleports.

local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("Skyven")
Ren.UI.Warmup()
local ESP, Fly, Teleport, Game = Ren.ImportAll("Universal/ESP", "Universal/Fly", "Universal/Teleport", "Special/Skyven")
local RenLib = Ren.UI.Start(Session)
local Players = Ren.Services.Players

local MODES = {"Highlight", "Billboard", "Distance"}
local ItemESP = Session:Give(ESP.new({Profile = Game.ItemProfile, Modes = MODES, Color = Color3.fromRGB(255, 220, 0), MaxDistance = 5000, RefreshRate = 0.2}))
local WaterESP = Session:Give(ESP.new({Profile = Game.WaterProfile, Modes = MODES, Color = Color3.fromRGB(0, 200, 255), MaxDistance = 5000, RefreshRate = 0.2}))
local PlayerESP = Session:Give(ESP.new({Profile = Game.PlayerProfile, Modes = MODES, Color = Color3.fromRGB(255, 60, 60), MaxDistance = 5000, RefreshRate = 0.1}))
local Flight = Session:Give(Fly.new({Method = "Legacy", Speed = 200, Acceleration = 0, DownKey = "LeftShift", FlatForward = false}))

local State = {RollChecks = true, Player = nil, Item = nil}

local Window = RenLib:CreateWindow({Name = "Skyven", Subtitle = "by xsakyx"})
local function notify(content) RenLib:Notify({Title = "Skyven", Content = content, Duration = 3}) end

local Main = Window:CreateTab({Name = "Main", Icon = "Home"})
ItemESP:Controls(Main:CreateSection({Name = "Items", Side = "Left"}), {Name = "Item ESP", Flag = "Skyven_Item", Distance = {Min = 100, Max = 10000}})
WaterESP:Controls(Main:CreateSection({Name = "Water", Side = "Left"}), {Name = "Water ESP", Flag = "Skyven_Water", Distance = {Min = 100, Max = 10000}})
PlayerESP:Controls(Main:CreateSection({Name = "Players", Side = "Right"}), {Name = "Player ESP", Flag = "Skyven_Player", Keybind = "F2"})
Flight:Controls(Main:CreateSection({Name = "Flight", Side = "Right"}), {Keybind = "F", Speed = {Min = 50, Max = 1000}})

local TasksTab = Window:CreateTab({Name = "Tasks", Icon = "Check"})
local Tasks = TasksTab:CreateSection({Name = "Daily Tasks", Side = "Left"})
local Log = TasksTab:CreateSection({Name = "Log", Side = "Right"}):CreateLogConsole({MaxLines = 100})
local AutoTasks = Tasks:CreateToggle({Name = "Auto Complete Tasks", Description = "Runs every 5 seconds", Default = false, Flag = "Skyven_AutoTasks",
    Callback = function(on)
        if not on then Session:Set("tasks", nil) return end
        Session:Set("tasks", Ren.Every(5, function()
            local ok, message = Game.AutoCompleteTasks(not State.RollChecks)
            if ok then Log:Success(message) else Log:Warn(message) end
        end, "SkyvenTasks"))
    end})
Ren.UI.Group(Tasks, AutoTasks):CreateToggle({Name = "Require Task Rolls", Default = true, Flag = "Skyven_RollChecks",
    Callback = function(v) State.RollChecks = v end})

local TeleportTab = Window:CreateTab({Name = "Teleport", Icon = "Layers"})
local PlayerTP = TeleportTab:CreateSection({Name = "Player", Side = "Left"})
local PlayerDropdown = PlayerTP:CreateDropdown({Name = "Player", Values = Ren.PlayerNames(), AllowNone = true, Default = nil,
    Callback = function(name) State.Player = name end})
PlayerTP:CreateButton({Name = "Teleport", Primary = true, Callback = function()
    if not State.Player then notify("Pick a player first") return end
    notify(Teleport.ToPlayer(State.Player, CFrame.new(0, 3, 0)) and ("Teleported to " .. State.Player) or "Player has no character")
end})
local function refreshPlayers() pcall(PlayerDropdown.Refresh, PlayerDropdown, Ren.PlayerNames()) end
Session:Give(Players.PlayerAdded:Connect(refreshPlayers))
Session:Give(Players.PlayerRemoving:Connect(function() task.defer(refreshPlayers) end))

local ItemTP = TeleportTab:CreateSection({Name = "Item", Side = "Right"})
local ItemDropdown = ItemTP:CreateDropdown({Name = "Item", Values = {"Any", table.unpack(Game.ItemNames())}, Default = "Any",
    Callback = function(name) State.Item = name ~= "Any" and name or nil end})
ItemTP:CreateButton({Name = "Teleport To Nearest", Primary = true, Callback = function()
    local item = Teleport.Nearest(Game.Items(), State.Item)
    if not item then notify("No items found") return end
    Teleport.ToInstance(item, 3)
    notify("Teleported to " .. item.Name)
end})
ItemTP:CreateButton({Name = "Refresh Items", Callback = function()
    pcall(ItemDropdown.Refresh, ItemDropdown, {"Any", table.unpack(Game.ItemNames())})
end})
