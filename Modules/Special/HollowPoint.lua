--[[
    Special/HollowPoint  — UNC-S v1 (game adapter, library module)
    Teams come only from Players[name].HiddenTeam (BrickColorValue). Characters are workspace[PlayerName].
        Game.TeamOf(player) -> BrickColor name | nil
        Game.SameTeam(player), Game.TeamColor(player)
        Game.Targets             cached provider for every alive player (local excluded)
]]
local Ren = ...
local Players = Ren.Services.Players
local LocalPlayer = Ren.LocalPlayer

local Game = {Name = "HollowPoint", Version = "1.0.0", Api = 1}

local PALETTE = {
    ["Bright red"] = Color3.fromRGB(255, 70, 70),
    ["Bright blue"] = Color3.fromRGB(70, 140, 255),
    ["Bright green"] = Color3.fromRGB(60, 210, 80),
    ["Bright yellow"] = Color3.fromRGB(245, 215, 40),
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
    local mine, theirs = Game.TeamOf(LocalPlayer), Game.TeamOf(player)
    return mine ~= nil and mine == theirs
end

function Game.TeamColor(player)
    local team = Game.TeamOf(player)
    if not team then return NEUTRAL end
    if PALETTE[team] then return PALETTE[team] end
    local ok, color = pcall(function() return BrickColor.new(team).Color end)
    return ok and color or NEUTRAL
end

function Game.Character(player)
    return workspace:FindFirstChild(player.Name)
end

Game.Targets = Ren.Targets.Cache(Ren.Targets.Players({GetCharacter = Game.Character}))

return Game
