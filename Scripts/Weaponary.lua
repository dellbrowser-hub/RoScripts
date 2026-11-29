-- Weaponary — made by xsakyx for RenCore — UNC-S v1
-- Hitbox aimbot (dead players are never targeted) and player ESP.

local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("Weaponary")
Ren.UI.Warmup()
local ESP, Aimbot, Game = Ren.ImportAll("Universal/ESP", "Universal/Aimbot", "Special/Weaponary")
local RenLib = Ren.UI.Start(Session)

local Aim = Session:Give(Aimbot.new({
    Profile = Game.HitboxProfile,
    FOV = 150, FOVThickness = 2, StandbyFOV = true,
    Smoothness = 0.5, MaxDistance = math.huge,
}))

local PlayerESP = Session:Give(ESP.new({
    Profile = Game.PlayerProfile,
    Modes = {"Box", "Name", "Health", "HealthBar", "Distance", "Tracer"},
    Off = {"Tracer"},
}))

local Window = RenLib:CreateWindow({Name = "Weaponary", Subtitle = "Aimbot + ESP"})

local Combat = Window:CreateTab({Name = "Combat", Icon = "Dashboard"})
Aim:Controls(Combat:CreateSection({Name = "Aimbot", Side = "Left"}), {Keybind = "X", Checks = {"Wall", "Team"}, Sticky = false})

local Visuals = Window:CreateTab({Name = "Visuals", Icon = "Glass"})
PlayerESP:Controls(Visuals:CreateSection({Name = "ESP", Side = "Left"}), {Keybind = "F2", Checks = {"Team"}})

-- Debug tools (results go to the console below instead of F9)
local Debug = Window:CreateTab({Name = "Debug", Icon = "Search"})
local Tools = Debug:CreateSection({Name = "Tests", Side = "Left"})
local Console = Debug:CreateSection({Name = "Output", Side = "Right"}):CreateLogConsole({MaxLines = 200})

Tools:CreateButton({Name = "Scan Hitboxes", Callback = function()
    local hitboxes = Game.Folder()
    if not hitboxes then Console:Error("workspace.Hitboxes not found") return end
    local alive, dead, empty = 0, 0, 0
    for _, folder in ipairs(hitboxes:GetChildren()) do
        if folder:IsA("Folder") then
            if #folder:GetChildren() == 0 then
                empty += 1
            else
                local player = Game.PlayerFromFolder(folder)
                local ok = player and Game.IsAlive(player)
                if ok then alive += 1 else dead += 1 end
                Console:Log(("%s  %s  head: %s"):format(player and player.Name or folder.Name, ok and "alive" or "dead",
                    folder:FindFirstChild(Game.Config.TargetPart) and "yes" or "no"))
            end
        end
    end
    Console:Success(("%d alive · %d dead · %d empty"):format(alive, dead, empty))
end})

Tools:CreateButton({Name = "Check Visibility", Callback = function()
    local profile = Game.HitboxProfile
    local targets = profile:Targets()
    if #targets == 0 then Console:Warn("No targets") return end
    for _, target in ipairs(targets) do
        local _, onScreen = Ren.WorldToScreen(target.Root.Position)
        Console:Log(("%s  alive: %s  visible: %s  on screen: %s"):format(target.Name, tostring(profile:Alive(target)),
            tostring(profile:Visible(target, target.Root)), tostring(onScreen)))
    end
end})

Tools:CreateButton({Name = "Clear Output", Callback = function() Console:Clear() end})

local Live = Window:CreateDashboard({}):AddCard({Name = "Weaponary"})
local TargetMetric = Live:CreateMetric({Name = "Target", Value = "None"})
local TrackedMetric = Live:CreateMetric({Name = "ESP Tracking", Value = "0"})
Aim:Set("OnTargetChanged", function(target) TargetMetric:SetValue(target and target.Name or "None") end)
Session:Give(Ren.Every(1, function() TrackedMetric:SetValue(PlayerESP:GetCount() .. " players") end, "WeaponaryStats"))
