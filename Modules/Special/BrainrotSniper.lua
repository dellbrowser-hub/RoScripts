--[[
    Special/BrainrotSniper  — UNC-S v1 (game adapter, library module)
    Steal a Brainrot sniper engine.
        Game.State             Selected (names), TargetCount, CurrentCount, AutoSnipe, Snipping, AutoLock
        Game.Start(maid)       spawn tracking, purchase-signal monitoring, path points, plot lookup
        Game.Names()           every brainrot name from ReplicatedStorage.Models.Animals
        Game.SnipeOnce()       -> ok, name     intercept, follow + hold E, triple-layer verification
        Game.RunAutoSnipe(onProgress, onDone)  loop until TargetCount reached or AutoSnipe off
        Game.StopSnipe()
        Game.RunAutoLock()     loop locking the base when the timer is <= 7 s
        Game.Log(msg, level)
]]
local Ren = ...
local ReplicatedStorage = Ren.Services.ReplicatedStorage
local VirtualInputManager = Ren.Services.VirtualInputManager
local Player = Ren.LocalPlayer

local Game = {Name = "BrainrotSniper", Version = "1.0.0", Api = 1}
local State = {
    Selected = {}, TargetCount = 0, CurrentCount = 0, AutoSnipe = false, Snipping = false,
    AutoLock = false, LastLockAttempt = 0, LockCooldown = 2,
    Plot = nil, PlotFoundAt = 0, BrainrotSpeed = 8.5, SpawnPoint = nil, EndPoint = nil,
    Spawned = {}, Bought = {}, LastCoinTime = 0, LastNameTime = 0, HoldingE = false, Alive = true,
}
Game.State = State

-- Replace Game.Log to route engine messages elsewhere (the script sends them to a RenLib console).
function Game.Log(message, level)
    print(("[%s][Sniper] %s"):format(level or "INFO", message))
end
local function Log(message, level) return Game.Log(message, level) end

local function parts()
    local character = Player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not humanoid or humanoid.Health <= 0 or not root then return nil end
    return character, humanoid, root
end

--==============================================================================
-- Brainrots
--==============================================================================
local function isBrainrot(object)
    return object:IsA("Model") and object.Parent == workspace and object:FindFirstChild("Part") ~= nil
end

function Game.DisplayName(model)
    local label = model and model:FindFirstChild("Part")
    for _, name in ipairs({"Info", "AnimalOverhead", "DisplayName"}) do label = label and label:FindFirstChild(name) end
    return (label and label:IsA("TextLabel")) and label.Text or nil
end

local function isSelected(name)
    return table.find(State.Selected, name) ~= nil
end

function Game.Names()
    local names = {}
    local models = ReplicatedStorage:FindFirstChild("Models")
    local animals = models and models:FindFirstChild("Animals")
    if animals then
        for _, model in ipairs(animals:GetChildren()) do
            if model:IsA("Model") then names[#names + 1] = model.Name end
        end
    end
    table.sort(names)
    return names
end

--==============================================================================
-- Conveyor prediction
--==============================================================================
local function direction()
    if not State.SpawnPoint or not State.EndPoint then return nil end
    return (State.EndPoint - State.SpawnPoint).Unit
end

local function predict(position, ahead)
    local dir = direction()
    return dir and (position + dir * State.BrainrotSpeed * ahead) or position
end

local function intercept(position)
    local _, _, root = parts()
    if not root then return nil end
    local dir = direction()
    if not dir then return position end
    local timeToReach = (position - root.Position).Magnitude / 16
    return position + dir * State.BrainrotSpeed * timeToReach * 0.8
end

local function findPathPoints()
    local map = workspace:FindFirstChild("Map")
    if not map then return end
    local cave = map:FindFirstChild("Cave")
    local collisions = cave and cave:FindFirstChild("Collisions")
    local second = collisions and collisions:GetChildren()[2]
    if second then State.SpawnPoint = second.Position Log("Spawn point found: " .. tostring(State.SpawnPoint)) end
    local model = map:FindFirstChild("Model")
    local part = model and model:FindFirstChild("Part")
    if part then State.EndPoint = part.Position Log("End point found: " .. tostring(State.EndPoint)) end
end

--==============================================================================
-- Plot
--==============================================================================
function Game.Plot()
    if State.Plot and State.Plot.Parent and os.clock() - State.PlotFoundAt < 30 then return State.Plot end
    local plots = workspace:FindFirstChild("Plots")
    if not plots then return nil end
    for _, plot in ipairs(plots:GetChildren()) do
        local label = plot:FindFirstChild("PlotSign")
        for _, name in ipairs({"SurfaceGui", "Frame", "TextLabel"}) do label = label and label:FindFirstChild(name) end
        if label and label:IsA("TextLabel") and label.Text:find(Player.Name .. "'s Base", 1, true) then
            State.Plot, State.PlotFoundAt = plot, os.clock()
            Log("Found player plot")
            return plot
        end
    end
    return nil
end

local function attachmentCount(plot)
    local podiums = plot and plot:FindFirstChild("AnimalPodiums")
    if not podiums then return 0 end
    local count = 0
    for _, podium in ipairs(podiums:GetChildren()) do
        local base = podium:FindFirstChild("Base")
        local spawn = base and base:FindFirstChild("Spawn")
        if spawn and spawn:FindFirstChild("Attachment") then count += 1 end
    end
    return count
end

local function lockTimer(plot)
    local label = plot and plot:FindFirstChild("Purchases")
    for _, name in ipairs({"PlotBlock", "Main", "BillboardGui", "RemainingTime"}) do label = label and label:FindFirstChild(name) end
    if not label or not label:IsA("TextLabel") then return nil end
    return tonumber(label.Text:match("%d+"))
end

local function lockHitbox(plot)
    local purchases = plot and plot:FindFirstChild("Purchases")
    local block = purchases and purchases:FindFirstChild("PlotBlock")
    return block and block:FindFirstChild("Hitbox")
end

--==============================================================================
-- Navigation (short raycast obstacle avoidance)
--==============================================================================
local avoidObstacles = true
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function clear(dir, plot, character, root)
    if not avoidObstacles then return true end
    local filter = {character}
    if plot then
        for _, name in ipairs({"StealHitbox", "DeliveryHitbox"}) do
            local hitbox = plot:FindFirstChild(name)
            if hitbox then filter[#filter + 1] = hitbox end
        end
    end
    rayParams.FilterDescendantsInstances = filter
    return workspace:Raycast(root.Position, dir * 5, rayParams) == nil
end

local function clearDirection(goal, plot)
    local character, _, root = parts()
    if not root then return nil end
    local forward = (goal - root.Position).Unit
    if not avoidObstacles then return forward end
    local right = Vector3.new(-forward.Z, 0, forward.X).Unit
    local left = Vector3.new(forward.Z, 0, -forward.X).Unit
    if clear(forward, plot, character, root) then return forward end
    local rightClear, leftClear = clear(right, plot, character, root), clear(left, plot, character, root)
    if rightClear and leftClear then return (right.X > left.X) and right or left end
    if rightClear then return right end
    if leftClear then return left end
    return -forward
end

local function walkTo(goal, maxTime, plot)
    local started = os.clock()
    while os.clock() - started < maxTime do
        local _, humanoid, root = parts()
        if not State.Alive or not root then return false end
        if (root.Position - goal).Magnitude < 5 then return true end
        local dir = clearDirection(goal, plot)
        humanoid:MoveTo(dir and (root.Position + dir * 10) or goal)
        task.wait(0.2)
    end
    Log("Failed to reach position in time", "WARN")
    return false
end

local function waypoint(plot)
    local decorations = plot and plot:FindFirstChild("Decorations")
    local child = decorations and decorations:GetChildren()[12]
    return child and child.Position or nil
end

local function walkToHitbox(hitbox, plot)
    local point = waypoint(plot)
    if not point then
        Log("No waypoint found, using direct path with avoidance")
        return walkTo(hitbox.Position, 20, plot)
    end
    avoidObstacles = true
    if not walkTo(point, 15, plot) then Log("Failed to reach waypoint", "WARN") return false end
    avoidObstacles = false
    local reached = walkTo(hitbox.Position, 10, plot)
    avoidObstacles = true
    return reached
end

--==============================================================================
-- Base lock
--==============================================================================
function Game.LockBase()
    local plot = Game.Plot()
    if not plot then Log("No plot found for locking", "WARN") return false end
    local timer = lockTimer(plot)
    if not timer then Log("Cannot read lock timer", "WARN") return false end
    if timer > 7 then return false end
    Log("Timer at " .. timer .. "s, heading to base...")
    local hitbox = lockHitbox(plot)
    if not hitbox then Log("No hitbox found", "ERROR") return false end
    if not walkToHitbox(hitbox, plot) then Log("Failed to walk to hitbox", "ERROR") return false end

    local waitStart = os.clock()
    while os.clock() - waitStart < 15 do
        local current = lockTimer(plot)
        if not current then Log("Lost timer reading", "WARN") break end
        if current <= 0 then break end
        task.wait(0.2)
    end
    for _ = 1, 8 do
        local _, humanoid = parts()
        if not humanoid then break end
        humanoid.Jump = true
        task.wait(0.4)
    end
    task.wait(1)
    local after = lockTimer(plot)
    if after and after > 7 then
        Log("✓ Base locked successfully!", "SUCCESS")
        task.wait(0.5)
        local point = waypoint(plot)
        if point then avoidObstacles = true walkTo(point, 15, plot) end
        return true
    end
    Log("✗ Base lock failed", "ERROR")
    return false
end

function Game.RunAutoLock()
    Log("Auto lock base started")
    while State.Alive and State.AutoLock do
        if os.clock() - State.LastLockAttempt >= State.LockCooldown then
            pcall(function()
                local timer = lockTimer(Game.Plot())
                if timer and timer <= 7 then
                    State.LastLockAttempt = os.clock()
                    Game.LockBase()
                end
            end)
        end
        task.wait(0.5)
    end
    Log("Auto lock base stopped")
end

--==============================================================================
-- Sniping
--==============================================================================
local followStep
local function stopFollow()
    if followStep then followStep:Disconnect() followStep = nil end
    if State.HoldingE then
        pcall(VirtualInputManager.SendKeyEvent, VirtualInputManager, false, Enum.KeyCode.E, false, game)
        State.HoldingE = false
    end
end
Game.StopFollow = stopFollow

local function followAndHoldE(model)
    stopFollow()
    if not model:FindFirstChild("Part") then return false end
    if pcall(VirtualInputManager.SendKeyEvent, VirtualInputManager, true, Enum.KeyCode.E, false, game) then State.HoldingE = true end
    local started = os.clock()
    followStep = Ren.Step(function()
        local _, humanoid = parts()
        local part = model.Parent and model:FindFirstChild("Part")
        if not State.Alive or not humanoid or not part or os.clock() - started > 5 then stopFollow() return end
        humanoid:MoveTo(predict(part.Position, 0.3))
    end, {Event = "Heartbeat", Name = "BrainrotFollow"})
    task.wait(3.5)
    stopFollow()
    return true
end

local function closestSelected()
    local _, _, root = parts()
    if not root then return nil end
    local best, bestName, bestDistance = nil, nil, math.huge
    for model in pairs(State.Spawned) do
        if model.Parent and not State.Bought[model] then
            local name = Game.DisplayName(model)
            local part = model:FindFirstChild("Part")
            if name and part and isSelected(name) then
                local distance = (part.Position - root.Position).Magnitude
                if distance < bestDistance then best, bestName, bestDistance = model, name, distance end
            end
        end
    end
    return best, bestName
end

local function walkToIntercept(model)
    local started = os.clock()
    while os.clock() - started < 15 do
        local _, humanoid, root = parts()
        local part = model.Parent and model:FindFirstChild("Part")
        if not State.Alive or not root then return false end
        if not part then Log("Target disappeared", "WARN") return false end
        if (part.Position - root.Position).Magnitude < 10 then return true end
        humanoid:MoveTo(intercept(part.Position) or part.Position)
        task.wait(0.1)
    end
    Log("Walk timeout", "WARN")
    return false
end

local function verify(beforeCount)
    State.LastCoinTime, State.LastNameTime = 0, 0
    local started = os.clock()
    local plot = Game.Plot()
    if not plot then Log("No plot for verification", "WARN") return false end
    local coins, names = false, false
    while os.clock() - started < 8 do
        if State.LastCoinTime > started then coins = true end
        if State.LastNameTime > started then names = true end
        if attachmentCount(plot) > beforeCount then return true end
        if coins and names then
            task.wait(1.5)
            return true
        end
        task.wait(0.2)
    end
    return coins and names
end

function Game.SnipeOnce()
    if State.Snipping then Log("Already snipping", "WARN") return false end
    if #State.Selected == 0 then Log("No brainrots selected", "ERROR") return false end
    State.Snipping = true
    local function fail(message)
        if message then Log(message, "ERROR") end
        State.Snipping = false
        return false
    end

    local target, name = closestSelected()
    if not target then
        Log("No selected brainrot found, waiting...")
        local started = os.clock()
        while not target and State.Alive and os.clock() - started < 30 do
            task.wait(0.3)
            target, name = closestSelected()
        end
    end
    if not target then return fail("Timeout waiting for spawn") end
    Log("Target acquired: " .. name)
    if not walkToIntercept(target) then return fail("Failed to reach intercept point") end
    if not target.Parent or Game.DisplayName(target) ~= name then return fail("Target changed during walk") end

    State.Bought[target] = true
    local beforeCount = attachmentCount(Game.Plot())
    if not followAndHoldE(target) then State.Bought[target] = nil return fail("Failed to follow brainrot") end
    if verify(beforeCount) then
        Log("✓✓✓ SUCCESSFULLY SNIPED: " .. name .. " ✓✓✓", "SUCCESS")
        State.Snipping = false
        return true, name
    end
    State.Bought[target] = nil
    return fail("✗ Verification failed")
end

function Game.RunAutoSnipe(onProgress, onDone)
    State.CurrentCount = 0
    State.AutoSnipe = true
    Log(("AUTO-SNIPE STARTED — %d brainrots selected, count %d"):format(#State.Selected, State.TargetCount))
    while State.Alive and State.AutoSnipe and State.CurrentCount < State.TargetCount do
        local ok, name = Game.SnipeOnce()
        if ok then
            State.CurrentCount += 1
            Log("Progress: " .. State.CurrentCount .. "/" .. State.TargetCount, "SUCCESS")
            if onProgress then pcall(onProgress, name) end
            task.wait(0.5)
        else
            Log("Snipe failed, retrying...", "WARN")
            task.wait(2)
        end
    end
    if State.CurrentCount >= State.TargetCount then Log("AUTO-SNIPE COMPLETE! Sniped " .. State.CurrentCount .. " brainrots") end
    State.AutoSnipe = false
    if onDone then pcall(onDone) end
end

function Game.StopSnipe()
    State.AutoSnipe, State.Snipping = false, false
    stopFollow()
end

--==============================================================================
-- Startup: spawn tracking + purchase signal monitoring
--==============================================================================
local function matchesSelection(text)
    local lower = text:lower()
    for _, selected in ipairs(State.Selected) do
        if lower:find(selected:lower(), 1, true) then return true end
    end
    return false
end

function Game.Start(maid)
    State.Alive = true
    maid:Give(function() State.Alive = false Game.StopSnipe() State.AutoLock = false end)
    pcall(findPathPoints)

    for _, object in ipairs(workspace:GetChildren()) do
        if isBrainrot(object) then State.Spawned[object] = true end
    end
    maid:Give(workspace.ChildAdded:Connect(function(object)
        if isBrainrot(object) then State.Spawned[object] = true end
    end))
    maid:Give(workspace.ChildRemoved:Connect(function(object)
        State.Spawned[object], State.Bought[object] = nil, nil
    end))
    maid:Give(Player.CharacterAdded:Connect(function() task.wait(0.5) stopFollow() end))

    pcall(function()
        local node = ReplicatedStorage:FindFirstChild("Packages")
        for _, name in ipairs({"Synchronizer", "Channel", Player.Name}) do node = node and node:FindFirstChild(name) end
        if not node then return end
        local remote = node:IsA("RemoteEvent") and node or node:FindFirstChildWhichIsA("RemoteEvent")
        if not remote then return end
        maid:Give(remote.OnClientEvent:Connect(function(data)
            pcall(function()
                if type(data) == "string" then
                    if matchesSelection(data) then State.LastNameTime = os.clock() end
                    return
                end
                if type(data) ~= "table" then return end
                for _, entry in ipairs(data) do
                    if type(entry) == "table" and entry[1] == "Coins" and entry[2] == "Changed"
                        and type(entry[3]) == "number" and type(entry[4]) == "number" and entry[4] < entry[3] then
                        State.LastCoinTime = os.clock()
                    elseif type(entry) == "string" and matchesSelection(entry) then
                        State.LastNameTime = os.clock()
                    end
                end
            end)
        end))
        Log("Remote monitoring active")
    end)
    Game.Plot()
end

return Game
