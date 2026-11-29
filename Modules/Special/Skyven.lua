--[[
    Special/Skyven  — UNC-S v1 (game adapter)
        Game.ItemProfile / Game.WaterProfile / Game.PlayerProfile   ESP profiles
        Game.Items(), Game.ItemNames()
        Game.AutoCompleteTasks(ignoreRollCheck) -> ok, message
]]
local Ren = ...
local LocalPlayer = Ren.LocalPlayer

local Game = {Name = "Skyven", Version = "1.0.0", Api = 1}

function Game.Items()
    local folder = workspace:FindFirstChild("Items")
    local items = {}
    for _, item in ipairs(folder and folder:GetChildren() or {}) do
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
        if target.Root then list[#list + 1] = target end
    end
    return list
end

local function findWater(parent, out)
    for _, child in ipairs(parent:GetChildren()) do
        if child.Name == "Water" and child.Parent.Name == "Water" then out[#out + 1] = child
        elseif child:IsA("Folder") or child:IsA("Model") then findWater(child, out) end
    end
    return out
end

local always = function() return true end
Game.ItemProfile = Ren.Profile({
    GetTargets = Ren.Targets.Cache(function() return toTargets(Game.Items(), "Item") end, 0.25),
    AliveMode = "Custom", IsAlive = always, DistanceFrom = "Camera",
})
Game.WaterProfile = Ren.Profile({
    GetTargets = Ren.Targets.Cache(function()
        local islands = workspace:FindFirstChild("Islands")
        return islands and toTargets(findWater(islands, {}), "Water") or {}
    end, 5),
    AliveMode = "Custom", IsAlive = always, DistanceFrom = "Camera",
})
Game.PlayerProfile = Ren.Profile({})

function Game.AutoCompleteTasks(ignoreRollCheck)
    local data = LocalPlayer:FindFirstChild("Data")
    local daily = data and data:FindFirstChild("DailyTasks")
    if not daily then return false, "DailyTasks folder not found" end
    if not ignoreRollCheck then
        local changes = daily:GetAttribute("ChangesLeft")
        if not changes or changes <= 0 then return false, "No task rolls left" end
    end
    local page = LocalPlayer:FindFirstChild("PlayerGui")
    for _, name in ipairs({"MainGUI", "Menu", "Pages", "Tasks", "Background", "Page"}) do page = page and page:FindFirstChild(name) end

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
            local button = page and page:FindFirstChild(taskName)
            local reroll = button and button:FindFirstChild("RerollTaskButton")
            if taskFolder:GetAttribute("Completed") == true and reroll then
                pcall(function()
                    for _, connection in ipairs(getconnections(reroll.MouseButton1Click)) do connection:Fire() end
                end)
                claimed += 1
                task.wait(0.2)
            end
        end
    end
    return true, ("%d completed, %d claimed"):format(completed, claimed)
end

return Game
