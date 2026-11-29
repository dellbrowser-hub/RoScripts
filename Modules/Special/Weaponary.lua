--[[
    Special/Weaponary  — UNC-S v1 (game adapter)
    Damage hitboxes live in workspace.Hitboxes[UserId] (an empty folder = dead or not spawned).

        Game.Config.TargetPart   hitbox part to aim at ("HitboxHead")
        Game.HitboxProfile       aimbot profile: targets are hitbox parts, death and wall checks adapted
        Game.PlayerProfile       ESP profile: normal player characters
        Game.PlayerFromFolder(folder), Game.IsAlive(player), Game.Folder()
]]
local Ren = ...
local Players = Ren.Services.Players
local LocalPlayer = Ren.LocalPlayer

local Game = {Name = "Weaponary", Version = "1.0.0", Api = 1}
Game.Config = {TargetPart = "HitboxHead"}

function Game.Folder() return workspace:FindFirstChild("Hitboxes") end

function Game.PlayerFromFolder(folder)
    local userId = tonumber(folder.Name)
    return userId and Players:GetPlayerByUserId(userId) or nil
end

function Game.IsAlive(player)
    local humanoid = player and player.Character and player.Character:FindFirstChild("Humanoid")
    return humanoid ~= nil and humanoid.Health > 0 and humanoid:GetState() ~= Enum.HumanoidStateType.Dead
end

Game.HitboxProfile = Ren.Profile({
    GetTargets = Ren.Targets.Cache(function()
        local list = {}
        local hitboxes = Game.Folder()
        for _, folder in ipairs(hitboxes and hitboxes:GetChildren() or {}) do
            if folder:IsA("Folder") and #folder:GetChildren() > 0 then
                local player = Game.PlayerFromFolder(folder)
                local part = folder:FindFirstChild(Game.Config.TargetPart)
                if player and player ~= LocalPlayer and part and player.Character then
                    local target = Ren.Targets.Make(player.Character, player, "Hitbox")
                    target.Root, target.Data = part, folder
                    list[#list + 1] = target
                end
            end
        end
        return list
    end),
    AliveMode = "Custom",
    IsAlive = function(target) return Game.IsAlive(target.Player) end,
    AimPartMode = "Custom",
    GetAimPart = function(target) return target.Root end,
    WallMode = "PassThrough",
    WallIgnore = function()
        local ignore = {Game.Folder()}
        for _, player in ipairs(Players:GetPlayers()) do
            if player.Character then ignore[#ignore + 1] = player.Character end
        end
        return ignore
    end,
})

Game.PlayerProfile = Ren.Profile({})

return Game
