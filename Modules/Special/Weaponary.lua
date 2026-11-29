--[[
    Special/Weaponary  — UNC-S v1 (game adapter, library module)
    Hitboxes live in workspace.Hitboxes[UserId] (empty folder = dead / not spawned).
        Game.Config.TargetPart   hitbox part name (default "HitboxHead")
        Game.Config.TeamCheck    skip teammates
        Game.PlayerFromFolder(folder) -> Player
        Game.IsAlive(player)
        Game.HitboxTargets       cached provider, target.Root = hitbox part, target.Folder = hitbox folder
        Game.VisibilityIgnore()  instances ignored by the wall check (hitboxes + all characters)
]]
local Ren = ...
local Players = Ren.Services.Players
local LocalPlayer = Ren.LocalPlayer

local Game = {Name = "Weaponary", Version = "1.0.0", Api = 1}
Game.Config = {TargetPart = "HitboxHead", TeamCheck = false}

function Game.Folder()
    return workspace:FindFirstChild("Hitboxes")
end

function Game.PlayerFromFolder(folder)
    local userId = tonumber(folder.Name)
    return userId and Players:GetPlayerByUserId(userId) or nil
end

function Game.IsAlive(player)
    local character = player and player.Character
    local humanoid = character and character:FindFirstChild("Humanoid")
    return humanoid ~= nil and humanoid.Health > 0 and humanoid:GetState() ~= Enum.HumanoidStateType.Dead
end

Game.HitboxTargets = Ren.Targets.Cache(function()
    local list = {}
    local hitboxes = Game.Folder()
    if not hitboxes then return list end
    for _, folder in ipairs(hitboxes:GetChildren()) do
        if folder:IsA("Folder") and #folder:GetChildren() > 0 then
            local player = Game.PlayerFromFolder(folder)
            if player and player ~= LocalPlayer and Game.IsAlive(player)
                and not (Game.Config.TeamCheck and player.Team == LocalPlayer.Team) then
                local part = folder:FindFirstChild(Game.Config.TargetPart)
                if part then
                    local target = Ren.Targets.Make(player.Character, player, "Hitbox")
                    target.Root = part
                    target.Folder = folder
                    list[#list + 1] = target
                end
            end
        end
    end
    return list
end)

function Game.VisibilityIgnore()
    local ignore = {}
    local hitboxes = Game.Folder()
    if hitboxes then ignore[#ignore + 1] = hitboxes end
    for _, player in ipairs(Players:GetPlayers()) do
        if player.Character then ignore[#ignore + 1] = player.Character end
    end
    return ignore
end

return Game
