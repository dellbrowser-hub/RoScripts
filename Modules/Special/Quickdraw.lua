--[[
    Special/Quickdraw  — UNC-S v1 (game adapter, library module)
    FastCast ballistics taken from the game's decompiled weapon code:
        Acceleration = Vector3.new(0, -workspace.Gravity / 5, 0), bullet speed 1000.
        Game.Config.BulletSpeed / Prediction
        Game.Drop(distance)                       vertical drop in studs at that range
        Game.AimPoint(part, camera)               velocity lead + drop compensation
        Game.ImpactPoint(camera)                  where a crosshair shot actually lands (for the crosshair dot)
]]
local Ren = ...

local Game = {Name = "Quickdraw", Version = "1.0.0", Api = 1}
Game.Config = {BulletSpeed = 1000, Prediction = 0.13}

function Game.Gravity()
    return workspace.Gravity / 5
end

function Game.Drop(distance)
    local t = distance / Game.Config.BulletSpeed
    return 0.5 * Game.Gravity() * t * t
end

function Game.AimPoint(part, camera)
    camera = camera or workspace.CurrentCamera
    local predicted = part.Position + part.AssemblyLinearVelocity * Game.Config.Prediction
    local distance = (predicted - camera.CFrame.Position).Magnitude
    return predicted + Vector3.new(0, Game.Drop(distance), 0)
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

function Game.ImpactPoint(camera)
    camera = camera or workspace.CurrentCamera
    params.FilterDescendantsInstances = {Ren.LocalCharacter(), camera}
    local origin = camera.CFrame.Position
    local hit = workspace:Raycast(origin, camera.CFrame.LookVector * 500, params)
    if not hit then return nil end
    local distance = (hit.Position - origin).Magnitude
    return hit.Position - Vector3.new(0, Game.Drop(distance), 0)
end

-- Complementary color used for blacklisted players.
function Game.Opposite(color)
    local h, s, v = color:ToHSV()
    return Color3.fromHSV((h + 0.5) % 1, s, v)
end

return Game
