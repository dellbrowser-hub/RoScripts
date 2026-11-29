--[[
    Special/Quickdraw  — UNC-S v1 (game adapter)
    FastCast ballistics from the game's weapon code: gravity = workspace.Gravity / 5, bullet speed 1000.
        Game.Config            BulletSpeed, Prediction, BaseColor, Blacklist {names}, BlacklistEnabled
        Game.AimPoint(part, camera)   velocity lead + drop compensation
        Game.ImpactPoint(camera)      where a crosshair shot lands (crosshair dot)
        Game.Profile                  blacklisted players: complementary color, emphasis frame, tag
]]
local Ren = ...

local Game = {Name = "Quickdraw", Version = "1.0.0", Api = 1}
Game.Config = {BulletSpeed = 1000, Prediction = 0.13, BaseColor = Color3.fromRGB(255, 0, 0), Blacklist = {}, BlacklistEnabled = false}

function Game.Drop(distance)
    local t = distance / Game.Config.BulletSpeed
    return 0.5 * (workspace.Gravity / 5) * t * t
end

function Game.AimPoint(part, camera)
    camera = camera or workspace.CurrentCamera
    local predicted = part.Position + part.AssemblyLinearVelocity * Game.Config.Prediction
    return predicted + Vector3.new(0, Game.Drop((predicted - camera.CFrame.Position).Magnitude), 0)
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
function Game.ImpactPoint(camera)
    camera = camera or workspace.CurrentCamera
    params.FilterDescendantsInstances = {Ren.LocalCharacter(), camera}
    local origin = camera.CFrame.Position
    local hit = workspace:Raycast(origin, camera.CFrame.LookVector * 500, params)
    if not hit then return nil end
    return hit.Position - Vector3.new(0, Game.Drop((hit.Position - origin).Magnitude), 0)
end

function Game.BlacklistColor()
    local h, s, v = Game.Config.BaseColor:ToHSV()
    return Color3.fromHSV((h + 0.5) % 1, s, v)
end

function Game.IsBlacklisted(player)
    return Game.Config.BlacklistEnabled and player ~= nil and table.find(Game.Config.Blacklist, player.Name) ~= nil
end

Game.Profile = Ren.Profile({
    GetColor = function(target) return Game.IsBlacklisted(target.Player) and Game.BlacklistColor() or Game.Config.BaseColor end,
    GetEmphasis = function(target) return Game.IsBlacklisted(target.Player) and Game.BlacklistColor() or nil end,
    GetInfo = function(target) return Game.IsBlacklisted(target.Player) and "BLACKLISTED" or nil end,
})

return Game
