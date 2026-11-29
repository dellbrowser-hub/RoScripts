--[[
    Special/OperationOne  — UNC-S v1 (game adapter, library module)
    Game.Config.TargetCharacters / TargetViewmodels    toggles used by Game.Targets
    Game.Targets  cached provider: workspace[PlayerName] characters + workspace.Viewmodels
                  target.Root is the aim part (head / collision3 / HRP / PrimaryPart)
]]
local Ren = ...
local Players = Ren.Services.Players
local LocalPlayer = Ren.LocalPlayer

local Game = {Name = "OperationOne", Version = "1.0.0", Api = 1}
Game.Config = {TargetCharacters = true, TargetViewmodels = true}

local PART_NAMES = {"head", "Head", "collision3", "HumanoidRootPart"}

function Game.AimPart(model)
    return Ren.FindPart(model, PART_NAMES, true) or (model:IsA("Model") and model.PrimaryPart) or nil
end

function Game.Alive(model)
    local humanoid = model:FindFirstChildOfClass("Humanoid")
    return not humanoid or humanoid.Health > 0
end

local function add(list, model, kind)
    if not model or not model:IsA("Model") or not Game.Alive(model) then return end
    if model == LocalPlayer.Character or model.Name == LocalPlayer.Name or model.Name == "LocalViewmodel" then return end
    local part = Game.AimPart(model)
    if not part then return end
    local target = Ren.Targets.Make(model, Players:FindFirstChild(model.Name), kind)
    target.Root = part
    target.Name = model.Name .. " [" .. kind .. "]"
    list[#list + 1] = target
end

Game.Targets = Ren.Targets.Cache(function()
    local list = {}
    if Game.Config.TargetCharacters then
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then add(list, workspace:FindFirstChild(player.Name), "Character") end
        end
    end
    if Game.Config.TargetViewmodels then
        local folder = workspace:FindFirstChild("Viewmodels")
        if folder then
            for _, model in ipairs(folder:GetChildren()) do add(list, model, "Viewmodel") end
        end
    end
    return list
end)

return Game
