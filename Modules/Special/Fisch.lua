--[[
    Special/Fisch  — UNC-S v1 (game adapter, library module)
    Fishing methods (kept as designed): held primary input with the live power bar, live shake
    button, live reel-controller state patching, and a sell-all-only remote lookup.

        Game.Config                  AutoEquip, CastPower (1-100), CastInterval, ShakeInterval
        Game.Track(maid, isActive)   event-aware shake/reel discovery (connections go in maid)
        Game.EquippedRod(), Game.EquipRod(), Game.HasBobber(rod)
        Game.Cast(shouldContinue)    -> ok, err
        Game.ShakeButton(now), Game.ClickButton(button)
        Game.Reel(reelGui)           -> reeling (bool); patches the reel controller while a reel GUI exists
        Game.ReelPatched()           -> bool
        Game.RestoreReel()
        Game.SellAll()               -> ok, err
        Game.SetPrimaryInput(down)
        Game.Log(message)
]]
local Ren = ...
local ReplicatedStorage = Ren.Services.ReplicatedStorage
local GuiService = Ren.Services.GuiService
local VirtualInputManager = Ren.Services.VirtualInputManager
local RunService = Ren.Services.RunService

local player = Ren.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Game = {Name = "Fisch", Version = "1.0.0", Api = 1}
Game.Config = {AutoEquip = true, CastPower = 100, CastInterval = 2, ShakeInterval = 0.12}

local function normalize(value)
    return (string.lower(tostring(value)):gsub("[^%w]", ""))
end

function Game.Log(message)
    warn("[RenHub Fisch] " .. tostring(message))
end
local function log(message) return Game.Log(message) end

--==============================================================================
-- Remotes
--==============================================================================
local remoteCache = {}
local function findRemote(names, allowContains)
    local cacheKey = table.concat(names, "|") .. tostring(allowContains)
    local cached = remoteCache[cacheKey]
    if cached and cached.Parent then return cached end

    local wanted = {}
    for _, name in ipairs(names) do wanted[normalize(name)] = true end

    local partial
    for _, item in ipairs(ReplicatedStorage:GetDescendants()) do
        if item:IsA("RemoteEvent") or item:IsA("RemoteFunction") then
            local itemName = normalize(item.Name)
            if wanted[itemName] then
                remoteCache[cacheKey] = item
                log("resolved remote: " .. item:GetFullName())
                return item
            end
            if allowContains and not partial then
                for candidate in pairs(wanted) do
                    if itemName:find(candidate, 1, true) then partial = item break end
                end
            end
        end
    end
    if partial then
        remoteCache[cacheKey] = partial
        log("resolved partial remote: " .. partial:GetFullName())
    end
    return partial
end

local function callRemote(remote, ...)
    if not remote then return false, "remote not found" end
    local args = table.pack(...)
    return pcall(function()
        if remote:IsA("RemoteEvent") then
            remote:FireServer(table.unpack(args, 1, args.n))
        else
            remote:InvokeServer(table.unpack(args, 1, args.n))
        end
        return true
    end)
end

-- Requires a sell-all name so an arbitrary sell remote can never sell only the held item.
function Game.SellAll()
    local remote = findRemote({"sellall", "SellAll", "sellallfish", "SellAllFish", "sellallitems", "SellAllItems"}, true)
    if not remote then return false, "sell-all remote not found" end
    return callRemote(remote)
end

--==============================================================================
-- Rod / cast
--==============================================================================
local rodCache = setmetatable({}, {__mode = "k"})
local function isRod(tool)
    if not tool or not tool:IsA("Tool") then return false end
    if rodCache[tool] ~= nil then return rodCache[tool] end
    for _, item in ipairs(tool:GetDescendants()) do
        if (item:IsA("RemoteEvent") or item:IsA("RemoteFunction")) and normalize(item.Name) == "cast" then
            rodCache[tool] = true
            return true
        end
    end
    -- Only positive results are cached so a tool populated later is re-checked.
    local result = normalize(tool.Name):find("rod", 1, true) ~= nil
    if result then rodCache[tool] = true end
    return result
end

function Game.EquippedRod()
    local character = player.Character
    if not character then return nil end
    for _, child in ipairs(character:GetChildren()) do
        if isRod(child) then return child end
    end
    return nil
end

local function backpackRod()
    local backpack = player:FindFirstChildOfClass("Backpack")
    if not backpack then return nil end
    local fallback
    for _, child in ipairs(backpack:GetChildren()) do
        if child:IsA("Tool") then
            if isRod(child) then return child end
            fallback = fallback or child
        end
    end
    return fallback
end

function Game.EquipRod()
    local rod = Game.EquippedRod()
    if rod then return rod end
    rod = backpackRod()
    local humanoid = Ren.LocalHumanoid()
    if rod and humanoid and pcall(humanoid.EquipTool, humanoid, rod) then
        log("equipped: " .. rod.Name)
        task.wait(0.2)
        return Game.EquippedRod() or rod
    end
    return nil
end

local primaryDown = false
function Game.SetPrimaryInput(down)
    if primaryDown == down then return true end
    local viewport = Ren.ViewportSize()
    local ok = pcall(VirtualInputManager.SendMouseButtonEvent, VirtualInputManager, viewport.X / 2, viewport.Y / 2, 0, down, game, 0)
    if ok then primaryDown = down end
    return ok
end

function Game.HasBobber(rod)
    if not rod then return false end
    for _, item in ipairs(rod:GetDescendants()) do
        local name = normalize(item.Name)
        if name == "bobber" or name == "float" then return true end
    end
    local character = player.Character
    if character then
        for _, item in ipairs(character:GetDescendants()) do
            if normalize(item.Name) == "bobber" then return true end
        end
    end
    return false
end

local function castPowerBar()
    local character = player.Character
    if not character then return nil end
    for _, item in ipairs(character:GetDescendants()) do
        if item:IsA("GuiObject") and normalize(item.Name) == "bar" then
            local parent = item.Parent
            local grandparent = parent and parent.Parent
            if (parent and normalize(parent.Name) == "powerbar") or (grandparent and normalize(grandparent.Name) == "powerbar") then
                return item
            end
        end
    end
    return nil
end

-- Holds primary input, follows the live power bar to CastPower, with the timed fallback.
function Game.Cast(shouldContinue)
    local rod = Game.EquippedRod() or (Game.Config.AutoEquip and Game.EquipRod())
    if not rod then return false, "no rod found" end
    if not Game.SetPrimaryInput(true) then return false, "primary input unavailable" end

    local started = os.clock()
    local targetPower = math.clamp(Game.Config.CastPower / 100, 0.01, 1)
    local fallbackHold = 0.25 + 1.25 * targetPower
    local sawBar = false
    repeat
        task.wait(0.025)
        local bar = castPowerBar()
        if bar then
            sawBar = true
            if bar.Size.X.Scale >= targetPower - 0.01 then break end
        elseif not sawBar and os.clock() - started >= fallbackHold then
            break
        end
    until os.clock() - started >= 2.25 or (shouldContinue and not shouldContinue())

    Game.SetPrimaryInput(false)
    return true
end

--==============================================================================
-- Shake
--==============================================================================
local cachedShake, nextShakeScan = nil, 0

local function visible(object)
    if not object or not object.Parent then return false end
    if object:IsA("GuiObject") then return object.Visible end
    if object:IsA("LayerCollector") then return object.Enabled end
    return true
end

local function hierarchyVisible(object)
    local current = object
    while current and current ~= playerGui do
        if not visible(current) then return false end
        current = current.Parent
    end
    return current == playerGui
end

local function isShakeButton(button)
    if not button or not button:IsA("GuiButton") or not hierarchyVisible(button) then return false end
    local current = button
    while current and current ~= playerGui do
        if normalize(current.Name):find("shake", 1, true) then return true end
        current = current.Parent
    end
    return false
end

function Game.ShakeButton(now)
    if cachedShake and cachedShake.Parent and hierarchyVisible(cachedShake) then return cachedShake end
    cachedShake = nil
    now = now or os.clock()
    if now < nextShakeScan then return nil end
    nextShakeScan = now + 0.2
    for _, item in ipairs(playerGui:GetDescendants()) do
        if isShakeButton(item) then cachedShake = item return item end
    end
    return nil
end

function Game.ResetShake()
    cachedShake, nextShakeScan = nil, 0
end

function Game.ClickButton(button)
    if not button then return false end
    if type(firesignal) == "function" then
        local ok = pcall(function()
            firesignal(button.Activated)
            firesignal(button.MouseButton1Click)
        end)
        if ok then return true end
    end
    local ok = pcall(function()
        GuiService.SelectedObject = button
        VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Return, false, game)
        VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Return, false, game)
        GuiService.SelectedObject = nil
    end)
    if ok then return true end
    local center = button.AbsolutePosition + button.AbsoluteSize / 2
    return pcall(function()
        VirtualInputManager:SendMouseButtonEvent(center.X, center.Y, 0, true, game, 0)
        VirtualInputManager:SendMouseButtonEvent(center.X, center.Y, 0, false, game, 0)
    end)
end

--==============================================================================
-- Reel: the reel LocalScript keeps the effective player-bar width in Lua state, so
-- resizing the GuiObject is cosmetic. Patch the live controller values and let the
-- game's own reel loop do progress and completion.
--==============================================================================
local reelPatch = {reel = nil, changes = {}, tableSlots = {}, functionSlots = {}, applied = 0, attempts = 0, lastScan = 0, reported = false}

local getUpvalues = (debug and debug.getupvalues) or getupvalues
local setUpvalue = (debug and debug.setupvalue) or setupvalue
local getConstants = (debug and debug.getconstants) or getconstants

local INTERNAL_SIZE_KEYS = Ren.Set({
    "control", "barsize", "barwidth", "playerbarsize", "playerbarwidth", "reelbarsize", "reelbarwidth",
    "controlbarsize", "controlbarwidth", "hitboxsize", "hitboxwidth", "reelhitboxsize", "reelhitboxwidth",
})

local function clearReel()
    reelPatch.reel = nil
    table.clear(reelPatch.changes)
    reelPatch.tableSlots = setmetatable({}, {__mode = "k"})
    reelPatch.functionSlots = setmetatable({}, {__mode = "k"})
    reelPatch.applied, reelPatch.attempts, reelPatch.lastScan, reelPatch.reported = 0, 0, 0, false
end
clearReel()

function Game.RestoreReel()
    for index = #reelPatch.changes, 1, -1 do
        local change = reelPatch.changes[index]
        if change.kind == "table" then
            pcall(function() change.target[change.key] = change.original end)
        elseif type(setUpvalue) == "function" then
            pcall(setUpvalue, change.target, change.key, change.original)
        end
    end
    clearReel()
end

function Game.ReelPatched()
    return reelPatch.applied > 0
end

local function remember(kind, target, key, original, desired)
    if kind == "upvalue" and (type(setUpvalue) ~= "function" or type(key) ~= "number") then return end
    local bucket = kind == "table" and reelPatch.tableSlots or reelPatch.functionSlots
    local slots = bucket[target]
    if not slots then slots = {} bucket[target] = slots end
    local change = slots[key]
    if change then
        change.desired = desired
    else
        change = {kind = kind, target = target, key = key, original = original, desired = desired}
        slots[key] = change
        reelPatch.changes[#reelPatch.changes + 1] = change
        reelPatch.applied += 1
    end
    if kind == "table" then
        pcall(function() target[key] = desired end)
    else
        pcall(setUpvalue, target, key, desired)
    end
end

local function enforceReel()
    for _, change in ipairs(reelPatch.changes) do
        if change.kind == "table" then
            pcall(function()
                if change.target[change.key] ~= change.desired then change.target[change.key] = change.desired end
            end)
        elseif type(setUpvalue) == "function" then
            pcall(setUpvalue, change.target, change.key, change.desired)
        end
    end
end

local function containsTarget(value, targets, depth, seen)
    if targets[value] then return true end
    if depth <= 0 or type(value) ~= "table" then return false end
    seen = seen or {}
    if seen[value] then return false end
    seen[value] = true
    local inspected = 0
    for key, child in pairs(value) do
        inspected += 1
        if inspected > 100 then break end
        if targets[key] or targets[child] then return true end
        if containsTarget(child, targets, depth - 1, seen) then return true end
    end
    return false
end

local function matchesWidth(value, metrics)
    if type(value) ~= "number" or value <= 0 or value >= 0.99 then return false end
    return (metrics.widthScale > 0.01 and math.abs(value - metrics.widthScale) <= metrics.tolerance)
        or math.abs(value - metrics.widthRatio) <= metrics.tolerance
end

local function maxValue(value, metrics)
    local kind = typeof(value)
    if kind == "number" then
        if value >= 0 and value < 1.01 then return 1 end
    elseif kind == "UDim" then
        return UDim.new(1, 0)
    elseif kind == "UDim2" then
        return UDim2.new(1, 0, value.Y.Scale, value.Y.Offset)
    elseif kind == "Vector2" and metrics.barWidth > 0 then
        return Vector2.new(metrics.barWidth, value.Y)
    end
    return nil
end

local function patchTable(target, metrics, depth, seen)
    if type(target) ~= "table" or depth < 0 then return end
    seen = seen or {}
    if seen[target] then return end
    seen[target] = true
    local inspected = 0
    for key, value in pairs(target) do
        inspected += 1
        if inspected > 250 then break end
        if type(key) == "string" and INTERNAL_SIZE_KEYS[normalize(key)] then
            local desired = maxValue(value, metrics)
            if desired ~= nil and desired ~= value then remember("table", target, key, value, desired) end
        elseif matchesWidth(value, metrics) then
            remember("table", target, key, value, 1)
        elseif typeof(value) == "UDim" and value == metrics.playerSize.X then
            remember("table", target, key, value, UDim.new(1, 0))
        elseif typeof(value) == "UDim2" and value == metrics.playerSize then
            remember("table", target, key, value, UDim2.new(1, 0, value.Y.Scale, value.Y.Offset))
        end
        if type(value) == "table" and depth > 0 then patchTable(value, metrics, depth - 1, seen) end
    end
end

local function reelOwned(owner, reel)
    if typeof(owner) ~= "Instance" or not owner:IsA("LuaSourceContainer") then return false end
    if owner:IsDescendantOf(reel) then return true end
    if not owner:IsDescendantOf(playerGui) then return false end
    local name = normalize(owner.Name)
    return name:find("reel", 1, true) ~= nil or name:find("fish", 1, true) ~= nil
end

local function mentionsReel(callback)
    if type(getConstants) ~= "function" then return false end
    local ok, constants = pcall(getConstants, callback)
    if not ok or type(constants) ~= "table" then return false end
    for _, constant in pairs(constants) do
        if type(constant) == "string" then
            local name = normalize(constant)
            if name == "playerbar" or name == "reel" or name == "reelbar" then return true end
        end
    end
    return false
end

local function patchFunction(callback, reel, bar, playerBar, metrics, allowProbe)
    local relevant = mentionsReel(callback)
    if not relevant and type(getfenv) == "function" then
        local ok, environment = pcall(getfenv, callback)
        relevant = reelOwned(ok and type(environment) == "table" and rawget(environment, "script") or nil, reel)
    end
    if not relevant and not allowProbe then return end
    if type(getUpvalues) ~= "function" then return end
    local ok, values = pcall(getUpvalues, callback)
    if not ok or type(values) ~= "table" then return end
    if not relevant then
        local targets = {[reel] = true, [bar] = true, [playerBar] = true}
        for _, value in pairs(values) do
            if containsTarget(value, targets, 2) then relevant = true break end
        end
    end
    if not relevant then return end

    for key, value in pairs(values) do
        if type(value) == "table" then
            patchTable(value, metrics, 3)
        elseif type(key) == "number" then
            local kind = typeof(value)
            if matchesWidth(value, metrics) then
                remember("upvalue", callback, key, value, 1)
            elseif kind == "UDim" and value == metrics.playerSize.X then
                remember("upvalue", callback, key, value, UDim.new(1, 0))
            elseif kind == "UDim2" and value == metrics.playerSize then
                remember("upvalue", callback, key, value, UDim2.new(1, 0, value.Y.Scale, value.Y.Offset))
            elseif kind == "Vector2" and metrics.playerWidth > 0 and math.abs(value.X - metrics.playerWidth) <= 2 then
                remember("upvalue", callback, key, value, Vector2.new(metrics.barWidth, value.Y))
            end
        end
    end
end

local function collectSignal(candidates, signal)
    if type(getconnections) ~= "function" then return end
    local ok, connections = pcall(getconnections, signal)
    if not ok or type(connections) ~= "table" then return end
    for _, connection in ipairs(connections) do
        local callback
        pcall(function() callback = connection.Function or connection.Callback end)
        if type(callback) == "function" then candidates[callback] = true end
    end
end

local function patchController(reel, bar, playerBar)
    if reelPatch.reel ~= reel then
        Game.RestoreReel()
        reelPatch.reel = reel
    end
    if reelPatch.applied > 0 then enforceReel() return true end
    local now = os.clock()
    if reelPatch.attempts >= 6 or now - reelPatch.lastScan < 0.25 then return false end
    reelPatch.lastScan = now
    reelPatch.attempts += 1

    local barWidth, playerWidth = bar.AbsoluteSize.X, playerBar.AbsoluteSize.X
    local widthScale = playerBar.Size.X.Scale
    local widthRatio = barWidth > 0 and playerWidth / barWidth or widthScale
    local metrics = {
        barWidth = barWidth, playerWidth = playerWidth, widthScale = widthScale, widthRatio = widthRatio,
        tolerance = math.max(0.002, math.abs(widthRatio) * 0.025), playerSize = playerBar.Size,
    }

    local candidates = {}
    collectSignal(candidates, RunService.RenderStepped)
    collectSignal(candidates, RunService.Heartbeat)
    pcall(collectSignal, candidates, RunService.PreRender)

    if type(getsenv) == "function" then
        for _, owner in ipairs(playerGui:GetDescendants()) do
            if owner:IsA("LocalScript") and reelOwned(owner, reel) then
                local ok, environment = pcall(getsenv, owner)
                if ok and type(environment) == "table" then
                    for _, value in pairs(environment) do
                        if type(value) == "function" then candidates[value] = true end
                    end
                end
            end
        end
    end

    if type(getgc) == "function" and (reelPatch.attempts == 1 or reelPatch.attempts == 4) then
        local ok, objects = pcall(getgc, true)
        if ok and type(objects) == "table" then
            local targets = {[reel] = true, [bar] = true, [playerBar] = true}
            for index = 1, math.min(#objects, 12000) do
                local object = objects[index]
                if type(object) == "function" then
                    if candidates[object] == nil then candidates[object] = false end
                elseif type(object) == "table" and containsTarget(object, targets, 2) then
                    patchTable(object, metrics, 3)
                end
            end
        end
    end

    for callback, allowProbe in pairs(candidates) do
        patchFunction(callback, reel, bar, playerBar, metrics, allowProbe)
    end
    if reelPatch.applied > 0 and not reelPatch.reported then
        reelPatch.reported = true
        log("internal reel controller patched: " .. reelPatch.applied .. " captured gameplay value(s)")
    end
    return reelPatch.applied > 0
end

function Game.Reel(reelGui)
    local reel = reelGui or playerGui:FindFirstChild("reel")
    if not reel then
        if reelPatch.reel then Game.RestoreReel() end
        return false
    end
    if normalize(reel.Name) ~= "reel" or not reel:IsA("ScreenGui") then return false end
    local bar = reel:FindFirstChild("bar")
    local playerBar = bar and bar:FindFirstChild("playerbar")
    if playerBar and playerBar:IsA("GuiObject") then patchController(reel, bar, playerBar) end
    return true
end

--==============================================================================
-- Event-aware discovery (two PlayerGui listeners, only while the script runs)
--==============================================================================
function Game.Track(maid, isActive)
    maid:Give(playerGui.DescendantAdded:Connect(function(descendant)
        if isActive("Shake") and isShakeButton(descendant) then
            cachedShake, nextShakeScan = descendant, 0
        end
    end))
    maid:Give(playerGui.DescendantRemoving:Connect(function(descendant)
        if descendant == cachedShake then cachedShake, nextShakeScan = nil, 0 end
    end))
    maid:Give(playerGui.ChildAdded:Connect(function(child)
        if isActive("Reel") then Game.Reel(child) end
    end))
end

return Game
