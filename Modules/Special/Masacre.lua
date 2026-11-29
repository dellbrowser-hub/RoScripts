--[[
    Special/Masacre  — UNC-S v1 (game adapter, library module)
        Game.LoadWeaponNames()   reads ReplicatedStorage.Assets.Weapons (+ knife/gun/pistol/revolver fallbacks)
        Game.IsKiller(player)    player.Killer BoolValue, or a weapon tool in character / backpack
]]
local Ren = ...
local ReplicatedStorage = Ren.Services.ReplicatedStorage

local Game = {Name = "Masacre", Version = "1.0.0", Api = 1}
Game.WeaponNames = {"knife", "gun", "pistol", "revolver"}

function Game.LoadWeaponNames()
    local unique = {}
    for _, name in ipairs({"knife", "gun", "pistol", "revolver"}) do unique[name] = true end
    pcall(function()
        local assets = ReplicatedStorage:FindFirstChild("Assets")
        local weapons = assets and assets:FindFirstChild("Weapons")
        if not weapons then return end
        for _, weapon in ipairs(weapons:GetChildren()) do
            if weapon:IsA("Model") then
                unique[weapon.Name:lower()] = true
                local tool = weapon:FindFirstChildOfClass("Tool")
                if tool then unique[tool.Name:lower()] = true end
            end
        end
    end)
    local names = {}
    for name in pairs(unique) do names[#names + 1] = name end
    Game.WeaponNames = names
    return names
end

local function holdsWeapon(container)
    if not container then return false end
    for _, child in ipairs(container:GetChildren()) do
        if child:IsA("Tool") then
            local lower = child.Name:lower()
            for _, weapon in ipairs(Game.WeaponNames) do
                if lower:find(weapon, 1, true) then return true end
            end
        end
    end
    return false
end

function Game.IsKiller(player)
    if not player then return false end
    local flag = player:FindFirstChild("Killer")
    if flag and flag.Value == true then return true end
    return holdsWeapon(player.Character) or holdsWeapon(player:FindFirstChild("Backpack"))
end

return Game
