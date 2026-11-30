--[[
    Universal/PathRecorder  — UNC-S v1
    Records a run from Point A to Point B (root CFrame, velocity, camera, movement keys every
    Heartbeat) and replays it with FPS-adaptive interpolation, replayed key presses and tiered
    drift correction. Optional loop mode with full physics reset between runs.

    Enable() starts character tracking (respawn / death handling). Controls:
        :SetPointA(pos) :SetPointB(pos) :ClearPoints()
        :StartRecording() :StopRecording()
        :StartReplay() :StopReplay() :SetLoop(bool)
        :EmergencyStop() :ClearRecording() :TeleportTo(pos)
        .Data  {PointA, PointB, Frames, Recording, Replaying, FrameIndex, TotalFrames, Duration,
                RecordedFPS, CurrentFPS, LoopEnabled, LoopIteration}
]]
local Ren = ...
local RunService = Ren.Services.RunService
local UserInputService = Ren.Services.UserInputService
local VirtualInputManager = Ren.Services.VirtualInputManager

local PathRecorder = Ren.Module("PathRecorder", {
    Version = "1.0.0",
    Defaults = {
        ReachDistance = 8,          -- recording stops this close to Point B
        MaxDrift = 15,              -- studs: hard reset to the recorded frame
        CorrectionInterval = 0.15,  -- seconds between drift checks
        RespawnKey = "T",           -- pressed after dying during a replay (nil = off)
        LoopDelay = 1.5,
        Debug = false,
        OnRecordingComplete = nil,  -- function(frames, fps)
    },
})

local KEYS = {W = Enum.KeyCode.W, A = Enum.KeyCode.A, S = Enum.KeyCode.S, D = Enum.KeyCode.D,
    Space = Enum.KeyCode.Space, Shift = Enum.KeyCode.LeftShift, Ctrl = Enum.KeyCode.LeftControl}
local KEY_ORDER = {"W", "A", "S", "D", "Space", "Shift", "Ctrl"}

function PathRecorder:Init()
    self.Data = {
        PointA = nil, PointB = nil, Frames = {}, Recording = false, Replaying = false, Transitioning = false,
        FrameIndex = 1, Accumulator = 0, TotalFrames = 0, Duration = 0, StartTime = 0,
        RecordedFPS = 60, CurrentFPS = 60, LoopEnabled = false, LoopIteration = 0, LastKeys = {},
    }
end

function PathRecorder:Log(message, important)
    if self.Options.Debug or important then print("[PathRecorder] " .. message) end
end

local function rootAndHumanoid()
    local character = Ren.LocalCharacter()
    return character and character:FindFirstChild("HumanoidRootPart"), Ren.GetHumanoid(character)
end

--==============================================================================
-- Keys / physics
--==============================================================================
function PathRecorder:ReleaseKeys()
    for _, code in pairs(KEYS) do pcall(VirtualInputManager.SendKeyEvent, VirtualInputManager, false, code, false, game) end
    self.Data.LastKeys = {}
end

local function pressedKeys()
    local keys = {}
    for _, name in ipairs(KEY_ORDER) do
        if UserInputService:IsKeyDown(KEYS[name]) then keys[#keys + 1] = name end
    end
    return keys
end

function PathRecorder:ApplyKeys(keys)
    local last, now = Ren.Set(self.Data.LastKeys), Ren.Set(keys)
    for name in pairs(last) do
        if not now[name] then pcall(VirtualInputManager.SendKeyEvent, VirtualInputManager, false, KEYS[name], false, game) end
    end
    for name in pairs(now) do
        if not last[name] then pcall(VirtualInputManager.SendKeyEvent, VirtualInputManager, true, KEYS[name], false, game) end
    end
    self.Data.LastKeys = keys
end

function PathRecorder:Reset(cframe)
    local root, humanoid = rootAndHumanoid()
    if not root then return false end
    root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
    root.CFrame = cframe
    RunService.Heartbeat:Wait()
    root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
    if humanoid then
        humanoid:ChangeState(Enum.HumanoidStateType.Physics)
        task.wait(0.05)
        humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
    end
    return true
end

function PathRecorder:TeleportTo(position)
    if not position then return false end
    return self:Reset(CFrame.new(position))
end

--==============================================================================
-- Point B marker
--==============================================================================
function PathRecorder:ShowMarker()
    self.Maid:Set("marker", nil)
    local point = self.Data.PointB
    if not point then return end
    local part = Ren.Instance("Part", {
        Name = "PointBMarker", Size = Vector3.new(5, 10, 5), Position = point, Anchored = true, CanCollide = false,
        Transparency = 0.5, Color = Color3.fromRGB(0, 255, 0), Material = Enum.Material.Neon,
    })
    Ren.Instance("Highlight", {FillColor = Color3.fromRGB(0, 255, 0), OutlineColor = Color3.fromRGB(255, 255, 0), FillTransparency = 0.5}, part)
    local gui = Ren.Instance("BillboardGui", {Size = UDim2.fromOffset(200, 50), StudsOffset = Vector3.new(0, 5, 0), AlwaysOnTop = true}, part)
    Ren.Instance("TextLabel", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "POINT B - GO HERE!",
        TextColor3 = Color3.fromRGB(255, 255, 0), TextScaled = true, Font = Enum.Font.GothamBold,
    }, gui)
    part.Parent = workspace
    self.Maid:Set("marker", part)
end

function PathRecorder:HideMarker()
    self.Maid:Set("marker", nil)
end

--==============================================================================
-- Points
--==============================================================================
function PathRecorder:SetPointA(position) self.Data.PointA = position end
function PathRecorder:SetPointB(position) self.Data.PointB = position end
function PathRecorder:ClearPoints()
    self.Data.PointA, self.Data.PointB = nil, nil
    self:HideMarker()
end

--==============================================================================
-- Recording
--==============================================================================
function PathRecorder:StartRecording()
    local d = self.Data
    if not d.PointA or not d.PointB then return false, "Set Point A and Point B first!" end
    if d.Recording then return false, "Already recording!" end
    d.Frames, d.FrameIndex, d.RecordedFPS = {}, 1, d.CurrentFPS
    d.Recording = true
    self:Reset(CFrame.new(d.PointA))
    task.wait(0.3)
    d.StartTime = os.clock()
    self:ShowMarker()

    local camera = workspace.CurrentCamera
    local last = os.clock()
    self.Maid:Set("record", Ren.Step(function()
        local root = rootAndHumanoid()
        if not d.Recording or not root then return end
        local now = os.clock()
        d.Frames[#d.Frames + 1] = {
            Time = now - d.StartTime, DeltaTime = now - last,
            Position = root.Position, CFrame = root.CFrame, CameraCFrame = camera.CFrame,
            Velocity = root.AssemblyLinearVelocity, KeysPressed = pressedKeys(),
        }
        last = now
        if (d.PointB - root.Position).Magnitude < self.Options.ReachDistance then
            self:StopRecording()
            self:Log(("Recording complete! %d frames @ %d FPS"):format(#d.Frames, math.floor(d.RecordedFPS)), true)
            if self.Options.OnRecordingComplete then pcall(self.Options.OnRecordingComplete, #d.Frames, d.RecordedFPS) end
        end
    end, {Event = "Heartbeat", Name = "PathRecord"}))
    self:Log("Recording started! Go to Point B!")
    return true
end

function PathRecorder:StopRecording()
    local d = self.Data
    if not d.Recording then return end
    d.Recording = false
    self.Maid:Set("record", nil)
    d.Duration = os.clock() - d.StartTime
    d.TotalFrames = #d.Frames
    self:HideMarker()
    self:ReleaseKeys()
    self:Log(("Recording stopped. %d frames in %.2fs"):format(d.TotalFrames, d.Duration))
end

function PathRecorder:ClearRecording()
    local d = self.Data
    if d.Recording or d.Replaying or d.LoopEnabled then return false end
    d.Frames, d.TotalFrames, d.Duration, d.RecordedFPS, d.LoopIteration = {}, 0, 0, 60, 0
    return true
end

--==============================================================================
-- Replay
--==============================================================================
local function lerpFrame(a, b, alpha)
    return {
        Position = a.Position:Lerp(b.Position, alpha), CFrame = a.CFrame:Lerp(b.CFrame, alpha),
        CameraCFrame = a.CameraCFrame:Lerp(b.CameraCFrame, alpha), Velocity = a.Velocity:Lerp(b.Velocity, alpha),
        KeysPressed = alpha < 0.5 and a.KeysPressed or b.KeysPressed,
    }
end

function PathRecorder:StartReplay()
    local d = self.Data
    if #d.Frames == 0 then return false, "No recording to replay!" end
    if d.Replaying then return false, "Already replaying!" end
    d.Replaying, d.Transitioning = true, true
    d.FrameIndex, d.Accumulator = 1, 0
    d.TotalFrames = #d.Frames

    self:ReleaseKeys()
    if d.PointA then
        self:Reset(CFrame.new(d.PointA))
        task.wait(0.4)
        local root = rootAndHumanoid()
        if root and (d.PointA - root.Position).Magnitude > 2 then
            self:Reset(CFrame.new(d.PointA))
            task.wait(0.2)
        end
    end
    d.Transitioning = false
    if not d.Replaying then return false, "Replay cancelled" end

    local camera = workspace.CurrentCamera
    local lastCorrection, lastSync, errors = 0, 1, 0
    self.Maid:Set("replay", Ren.Step(function(dt)
        if not d.Replaying or d.Transitioning then return end
        local root = rootAndHumanoid()
        if not root then
            errors += 1
            if errors >= 5 then self:Log("Too many errors, stopping replay", true) task.defer(self.StopReplay, self) end
            return
        end
        errors = 0

        local frames = d.Frames
        if d.FrameIndex >= #frames then
            self:Log("✓ Replay complete! Reached end", true)
            task.defer(self.StopReplay, self)
            return
        end

        d.Accumulator += dt
        local current, nextFrame = frames[d.FrameIndex], frames[d.FrameIndex + 1]
        local expected = nextFrame.Time - current.Time
        if d.Accumulator >= expected then
            d.Accumulator -= expected
            d.FrameIndex += 1
            if d.Accumulator > expected * 2 then d.Accumulator = expected end
        end
        local alpha = expected > 0 and math.clamp(d.Accumulator / expected, 0, 1) or 0
        local frame = lerpFrame(current, nextFrame, alpha)

        camera.CFrame = frame.CameraCFrame
        self:ApplyKeys(frame.KeysPressed)

        local now = os.clock()
        if now - lastCorrection >= self.Options.CorrectionInterval then
            lastCorrection = now
            local drift = (frame.Position - root.Position).Magnitude
            if drift > self.Options.MaxDrift then
                self:Log(("🚨 CRITICAL: %d studs - HARD RESET"):format(math.floor(drift)), true)
                root.CFrame, root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = frame.CFrame, frame.Velocity, Vector3.zero
            elseif drift > 8 then
                root.CFrame, root.AssemblyLinearVelocity = frame.CFrame, frame.Velocity
            elseif drift > 4 then
                root.CFrame = root.CFrame:Lerp(frame.CFrame, 0.7)
                root.AssemblyLinearVelocity = frame.Velocity * 0.8
            elseif drift > 2 then
                root.AssemblyLinearVelocity += (frame.Position - root.Position).Unit * (drift * 3)
            end
        end

        -- Periodic full sync every 30 frames to stop cumulative drift
        if d.FrameIndex % 30 == 0 and d.FrameIndex ~= lastSync then
            lastSync = d.FrameIndex
            local sync = frames[d.FrameIndex]
            if (sync.Position - root.Position).Magnitude > 5 then
                root.CFrame, root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = sync.CFrame, sync.Velocity, Vector3.zero
            end
        end
    end, {Event = "Heartbeat", Name = "PathReplay"}))
    self:Log("Replay started with drift prevention!")
    return true
end

function PathRecorder:StopReplay()
    local d = self.Data
    if not d.Replaying then return end
    d.Replaying = false
    self.Maid:Set("replay", nil)
    self:ReleaseKeys()
end

function PathRecorder:CurrentDrift()
    local d = self.Data
    local root = rootAndHumanoid()
    local frame = d.Frames[d.FrameIndex]
    return (root and frame) and (frame.Position - root.Position).Magnitude or 0
end

function PathRecorder:SetLoop(enabled)
    local d = self.Data
    d.LoopEnabled = enabled == true
    if not d.LoopEnabled then
        self:StopReplay()
        self.Maid:Set("loop", nil)
        return true
    end
    if #d.Frames == 0 then d.LoopEnabled = false return false, "No recording to replay!" end
    if d.Recording then d.LoopEnabled = false return false, "Stop recording first!" end
    d.LoopIteration = 0
    self.Maid:Set("loop", task.spawn(function()
        while d.LoopEnabled do
            d.LoopIteration += 1
            self:Log("=== Loop #" .. d.LoopIteration .. " ===", true)
            if d.Replaying then self:StopReplay() task.wait(0.5) end
            task.wait(0.2)
            if not self:StartReplay() then
                task.wait(3)
            else
                local timeout = (d.Duration > 0 and d.Duration or 30) + 15
                local started = os.clock()
                while d.Replaying and d.LoopEnabled do
                    if os.clock() - started > timeout then self:Log("⚠️ Replay timeout! Forcing stop...", true) self:StopReplay() break end
                    task.wait(0.1)
                end
                if not d.LoopEnabled then break end
                self:StopReplay()
                task.wait(self.Options.LoopDelay)
            end
        end
        self:Log("Loop system ended. Total: " .. d.LoopIteration .. " loops", true)
    end))
    return true
end

function PathRecorder:EmergencyStop()
    self.Data.LoopEnabled = false
    self.Maid:Set("loop", nil)
    self:StopRecording()
    self:StopReplay()
    self:ReleaseKeys()
    self:HideMarker()
end

--==============================================================================
-- Lifecycle: FPS tracking, death / respawn handling
--==============================================================================
function PathRecorder:WatchHumanoid(humanoid)
    if not humanoid then return end
    self.Active:Set("died", humanoid.Died:Connect(function()
        local d = self.Data
        if not d.Replaying and not d.LoopEnabled then return end
        self:Log("Died during replay!", true)
        self:StopReplay()
        task.wait(1)
        local key = self.Options.RespawnKey and Enum.KeyCode[self.Options.RespawnKey]
        if key then
            pcall(VirtualInputManager.SendKeyEvent, VirtualInputManager, true, key, false, game)
            task.wait(0.1)
            pcall(VirtualInputManager.SendKeyEvent, VirtualInputManager, false, key, false, game)
        end
    end))
end

function PathRecorder:OnEnable()
    local frames, last = 0, os.clock()
    self.Active:Give(Ren.Step(function()
        frames += 1
        local now = os.clock()
        if now - last >= 1 then
            self.Data.CurrentFPS = frames / (now - last)
            frames, last = 0, now
        end
    end, {Event = "Heartbeat", Name = "PathRecorderFPS"}))

    self:WatchHumanoid(Ren.LocalHumanoid())
    self.Active:Give(Ren.LocalPlayer.CharacterAdded:Connect(function(character)
        task.wait(0.5)
        self:WatchHumanoid(character:WaitForChild("Humanoid", 5))
        self:Log("Character respawned", true)
    end))
end

function PathRecorder:OnDisable()
    self:EmergencyStop()
end

return PathRecorder
