--[[
    Special/Masacre  — UNC-S v1 (game adapter)
        Game.LoadWeaponNames()   ReplicatedStorage.Assets.Weapons + knife/gun/pistol/revolver fallbacks
        Game.IsKiller(player)    player.Killer BoolValue, or a weapon tool in character / backpack
        Game.Profile             killer = red + "KILLER" info line, everyone else white
]]
local Ren = ...
local ReplicatedStorage = Ren.Services.ReplicatedStorage

local Game = {Name = "Masacre", Version = "1.0.0", Api = 1}
Game.WeaponNames = {"knife", "gun", "pistol", "revolver"}
Game.KillerColor = Color3.fromRGB(255, 0, 0)
Game.InnocentColor = Color3.fromRGB(255, 255, 255)

function Game.LoadWeaponNames()
    local unique = Ren.Set({"knife", "gun", "pistol", "revolver"})
    pcall(function()
        local assets = ReplicatedStorage:FindFirstChild("Assets")
        local weapons = assets and assets:FindFirstChild("Weapons")
        for _, weapon in ipairs(weapons and weapons:GetChildren() or {}) do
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
    for _, child in ipairs(container and container:GetChildren() or {}) do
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

Game.Profile = Ren.Profile({
    GetColor = function(target) return Game.IsKiller(target.Player) and Game.KillerColor or Game.InnocentColor end,
    GetInfo = function(target) return Game.IsKiller(target.Player) and "KILLER" or nil end,
})

return Game
