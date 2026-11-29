--[[
    Special/HollowPoint  — UNC-S v1 (game adapter)
    Teams come only from Players[name].HiddenTeam (BrickColorValue); characters are workspace[PlayerName].
        Game.TeamOf(player), Game.SameTeam(player), Game.TeamColor(player)
        Game.Profile    custom team check + team colors, 4-ray wall check
]]
local Ren = ...
local Players = Ren.Services.Players
local LocalPlayer = Ren.LocalPlayer

local Game = {Name = "HollowPoint", Version = "1.0.0", Api = 1}

local PALETTE = {
    ["Bright red"] = Color3.fromRGB(255, 70, 70), ["Bright blue"] = Color3.fromRGB(70, 140, 255),
    ["Bright green"] = Color3.fromRGB(60, 210, 80), ["Bright yellow"] = Color3.fromRGB(245, 215, 40),
}
local NEUTRAL = Color3.fromRGB(200, 200, 200)

function Game.TeamOf(player)
    local node = player and Players:FindFirstChild(player.Name)
    local value = node and node:FindFirstChild("HiddenTeam")
    if value and value:IsA("BrickColorValue") then
        local name = tostring(value.Value)
        if name ~= "" and name ~= "nil" then return name end
    end
    return nil
end

function Game.SameTeam(player)
    local mine = Game.TeamOf(LocalPlayer)
    return mine ~= nil and mine == Game.TeamOf(player)
end

function Game.TeamColor(player)
    local team = Game.TeamOf(player)
    if not team then return NEUTRAL end
    if PALETTE[team] then return PALETTE[team] end
    local ok, color = pcall(function() return BrickColor.new(team).Color end)
    return ok and color or NEUTRAL
end

Game.Profile = Ren.Profile({
    GetCharacter = function(player) return workspace:FindFirstChild(player.Name) end,
    TeamMode = "Custom", IsTeammate = Game.SameTeam,
    GetColor = function(target) return Game.TeamColor(target.Player) end,
    WallRays = 4,
})

return Game
