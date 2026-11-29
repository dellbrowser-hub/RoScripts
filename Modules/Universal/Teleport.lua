--[[
    Universal/Teleport  — UNC-S v1 (library module: plain functions, no Enable/Disable)
        Teleport.FindPlayer(query)               exact name/display name, then partial match
        Teleport.ToPlayer(player, offsetCFrame)  -> bool, reason
        Teleport.ToPosition(vector3, heightOffset)
        Teleport.ToInstance(instance, heightOffset)
        Teleport.Nearest(instances, nameFilter)  -> instance, distance
        Teleport.SavePosition() / Teleport.ReturnToSaved()
        Teleport.Rejoin()
]]
local Ren = ...
local Players = Ren.Services.Players

local Teleport = {Name = "Teleport", Version = "1.0.0", Api = 1}

function Teleport.FindPlayer(query)
    query = tostring(query or ""):match("^%s*(.-)%s*$"):lower()
    if query == "" then return nil end
    for _, player in ipairs(Players:GetPlayers()) do
        if player.Name:lower() == query or player.DisplayName:lower() == query then return player end
    end
    for _, player in ipairs(Players:GetPlayers()) do
        if player.Name:lower():find(query, 1, true) or player.DisplayName:lower():find(query, 1, true) then return player end
    end
    return nil
end

local function positionOf(instance)
    if not instance then return nil end
    if instance:IsA("BasePart") then return instance.Position end
    if instance:IsA("Model") then return instance:GetPivot().Position end
    local part = instance:FindFirstChildWhichIsA("BasePart", true)
    return part and part.Position or nil
end
Teleport.PositionOf = positionOf

function Teleport.ToCFrame(cframe)
    local character = Ren.LocalCharacter()
    if not character then return false, "character not ready" end
    character:PivotTo(cframe)
    return true
end

function Teleport.ToPosition(position, heightOffset)
    return Teleport.ToCFrame(CFrame.new(position + Vector3.new(0, heightOffset or 3, 0)))
end

function Teleport.ToInstance(instance, heightOffset)
    local position = positionOf(instance)
    if not position then return false, "no position" end
    return Teleport.ToPosition(position, heightOffset)
end

function Teleport.ToPlayer(player, offset)
    if type(player) == "string" then player = Teleport.FindPlayer(player) end
    if not player or player == Ren.LocalPlayer then return false, "player not found" end
    local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    if not root then return false, "target has no character" end
    return Teleport.ToCFrame(root.CFrame * (offset or CFrame.new(0, 0, 3)))
end

function Teleport.Nearest(instances, nameFilter)
    local root = Ren.LocalRoot()
    if not root then return nil end
    local best, bestDistance = nil, math.huge
    for _, instance in ipairs(instances or {}) do
        if not nameFilter or instance.Name == nameFilter then
            local position = positionOf(instance)
            if position then
                local distance = (position - root.Position).Magnitude
                if distance < bestDistance then best, bestDistance = instance, distance end
            end
        end
    end
    return best, bestDistance
end

local saved
function Teleport.SavePosition()
    local root = Ren.LocalRoot()
    if not root then return false end
    saved = root.CFrame
    return true
end

function Teleport.ReturnToSaved()
    if not saved then return false, "no saved position" end
    return Teleport.ToCFrame(saved)
end

function Teleport.HasSaved()
    return saved ~= nil
end

function Teleport.Rejoin()
    local TeleportService = Ren.Services.TeleportService
    if #Players:GetPlayers() <= 1 then
        TeleportService:Teleport(game.PlaceId, Ren.LocalPlayer)
    else
        TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, Ren.LocalPlayer)
    end
end

return Teleport
