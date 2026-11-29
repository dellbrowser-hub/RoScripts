--[[
    Special/OperationOne  — UNC-S v1 (game adapter)
    Targets are character models at workspace[PlayerName] and models in workspace.Viewmodels.
    Each target's Root is already the aim part (head / collision3 / HumanoidRootPart / PrimaryPart).

        Game.Config.TargetCharacters / TargetViewmodels
        Game.Profile      Ren.Profile for ESP + Aimbot
]]
local Ren = ...
local Players = Ren.Services.Players
local LocalPlayer = Ren.LocalPlayer

local Game = {Name = "OperationOne", Version = "1.0.0", Api = 1}
Game.Config = {TargetCharacters = true, TargetViewmodels = true}

local PART_NAMES = {"head", "Head", "collision3", "HumanoidRootPart"}

local function alive(model)
    local humanoid = model:FindFirstChildOfClass("Humanoid")
    return not humanoid or humanoid.Health > 0
end

local function add(list, model, kind)
    if not model or not model:IsA("Model") or not alive(model) then return end
    if model == LocalPlayer.Character or model.Name == LocalPlayer.Name or model.Name == "LocalViewmodel" then return end
    local part = Ren.FindPart(model, PART_NAMES, true) or model.PrimaryPart
    if not part then return end
    local target = Ren.Targets.Make(model, Players:FindFirstChild(model.Name), kind)
    target.Root = part
    list[#list + 1] = target
end

Game.Profile = Ren.Profile({
    GetTargets = Ren.Targets.Cache(function()
        local list = {}
        if Game.Config.TargetCharacters then
            for _, player in ipairs(Players:GetPlayers()) do
                if player ~= LocalPlayer then add(list, workspace:FindFirstChild(player.Name), "Character") end
            end
        end
        local folder = Game.Config.TargetViewmodels and workspace:FindFirstChild("Viewmodels")
        if folder then
            for _, model in ipairs(folder:GetChildren()) do add(list, model, "Viewmodel") end
        end
        return list
    end),
    AliveMode = "Custom",
    IsAlive = function(target) return alive(target.Model) end,
    AimPartMode = "Custom",
    GetAimPart = function(target) return target.Root end,
    GetName = function(target) return target.Model.Name .. " [" .. target.Kind .. "]" end,
    DistanceFrom = "Camera",
})

return Game
