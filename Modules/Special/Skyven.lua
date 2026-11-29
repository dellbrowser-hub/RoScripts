--[[
    Special/Skyven  — UNC-S v1 (game adapter, library module)
        Game.ItemTargets      cached provider: workspace.Items children (parts / models)
        Game.WaterTargets     cached provider: Islands water parts (Water inside a "Water" container)
        Game.ItemNames()      sorted unique item names
        Game.Items()          current item instances
        Game.AutoCompleteTasks(ignoreRollCheck) -> ok, message
]]
local Ren = ...
local LocalPlayer = Ren.LocalPlayer

local Game = {Name = "Skyven", Version = "1.0.0", Api = 1}

function Game.Items()
    local folder = workspace:FindFirstChild("Items")
    if not folder then return {} end
    local items = {}
    for _, item in ipairs(folder:GetChildren()) do
        if item:IsA("BasePart") or item:IsA("Model") then items[#items + 1] = item end
    end
    return items
end

function Game.ItemNames()
    local seen, names = {}, {}
    for _, item in ipairs(Game.Items()) do
        if not seen[item.Name] then seen[item.Name] = true names[#names + 1] = item.Name end
    end
    table.sort(names)
    return names
end

local function toTargets(instances, kind)
    local list = {}
    for _, instance in ipairs(instances) do
        local target = Ren.Targets.Make(instance, nil, kind)
        target.Root = target.Root or (instance:IsA("BasePart") and instance) or nil
        if target.Root then list[#list + 1] = target end
    end
    return list
end

Game.ItemTargets = Ren.Targets.Cache(function() return toTargets(Game.Items(), "Item") end, 0.25)

local function findWater(parent, out)
    for _, child in ipairs(parent:GetChildren()) do
        if child.Name == "Water" and child.Parent.Name == "Water" then
            out[#out + 1] = child
        elseif child:IsA("Folder") or child:IsA("Model") then
            findWater(child, out)
        end
    end
    return out
end

Game.WaterTargets = Ren.Targets.Cache(function()
    local islands = workspace:FindFirstChild("Islands")
    return islands and toTargets(findWater(islands, {}), "Water") or {}
end, 5)

-- Completes daily tasks through their attributes and claims them via the reroll buttons.
function Game.AutoCompleteTasks(ignoreRollCheck)
    local data = LocalPlayer:FindFirstChild("Data")
    if not data then return false, "Data folder not found!" end
    local daily = data:FindFirstChild("DailyTasks")
    if not daily then return false, "DailyTasks folder not found!" end
    if not ignoreRollCheck then
        local changes = daily:GetAttribute("ChangesLeft")
        if not changes or changes <= 0 then return false, "Not enough task rolls available!" end
    end

    local page
    local gui = LocalPlayer:FindFirstChild("PlayerGui") and LocalPlayer.PlayerGui:FindFirstChild("MainGUI")
    if gui then
        page = gui:FindFirstChild("Menu")
        for _, name in ipairs({"Pages", "Tasks", "Background", "Page"}) do page = page and page:FindFirstChild(name) end
    end

    local completed, claimed = 0, 0
    for i = 1, 16 do
        local taskName = "Task" .. i
        local taskFolder = daily:FindFirstChild(taskName)
        if taskFolder then
            if taskFolder:GetAttribute("Completed") == false then
                taskFolder:SetAttribute("Completed", true)
                completed += 1
                task.wait(0.1)
            end
            if taskFolder:GetAttribute("Completed") == true and page then
                local button = page:FindFirstChild(taskName)
                local reroll = button and button:FindFirstChild("RerollTaskButton")
                if reroll then
                    pcall(function()
                        for _, connection in ipairs(getconnections(reroll.MouseButton1Click)) do connection:Fire() end
                    end)
                    claimed += 1
                    task.wait(0.2)
                end
            end
        end
    end
    return true, ("Tasks: %d completed, %d claimed!"):format(completed, claimed)
end

return Game
