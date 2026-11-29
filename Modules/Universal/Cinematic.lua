--[[
    Universal/Cinematic  — UNC-S v1 (controller; Enable() makes the runtime folder)
    Camera keyframes with smooth (Catmull-Rom) or eased stop-at-each playback, a physics
    "ghost camera" you can drop, weld to a part or let fall, and a recording mode that hides
    every ghost / label from the shot.

        :AddKeyframe() :ClearKeyframes() :JumpTo(index) :Play() :StopPlayback() :IsPlaying()
        :SpawnGhost() :LockGhostToMouse() :SetGhostAnchored(bool) :FollowGhost(bool) :DeleteGhost()
        :SetRecordingMode(bool) :SetGhostsVisible(bool)
    Hooks: BeforeTakeover() (pause freecam), AfterPlayback(), Notify(text)
]]
local Ren = ...
local RunService = Ren.Services.RunService

local Cinematic = Ren.Module("Cinematic", {
    Version = "1.0.0",
    Defaults = {
        SegmentTime = 2.5,
        SmoothPath = true,
        Loop = false,
        StopAtEachKeyframe = false,
        PauseTime = 0.45,
        BeforeTakeover = nil,
        AfterPlayback = nil,
        Notify = nil,
    },
})

local function catmullRom(p0, p1, p2, p3, t)
    local t2, t3 = t * t, t * t * t
    return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
end

local function ease(t) return t * t * (3 - 2 * t) end

function Cinematic:Init()
    self.Keyframes, self.Markers = {}, {}
    self.RecordingMode = false
end

function Cinematic:Say(text)
    if self.Options.Notify then pcall(self.Options.Notify, text) end
end

function Cinematic:OnEnable()
    self.Folder = self.Active:Give(Ren.Instance("Folder", {Name = "Recorder_Runtime"}, workspace))
end

function Cinematic:OnDisable()
    self:StopPlayback()
    self:FollowGhost(false)
    self.Ghost, self.GhostWeld = nil, nil
    self.Keyframes, self.Markers = {}, {}
    self.RecordingMode = false
end

--==============================================================================
-- Ghost visibility / recording mode
--==============================================================================
function Cinematic:SetGhostsVisible(visible)
    if not self.Folder then return end
    for _, object in ipairs(self.Folder:GetDescendants()) do
        if object:IsA("BasePart") then object.LocalTransparencyModifier = visible and 0 or 1
        elseif object:IsA("BillboardGui") then object.Enabled = visible end
    end
end

function Cinematic:SetRecordingMode(on)
    if self.RecordingMode == on then return false end
    self.RecordingMode = on
    self:SetGhostsVisible(not on)
    return true
end

--==============================================================================
-- Camera models
--==============================================================================
function Cinematic:CameraModel(cframe, color, name, label)
    local model = Ren.Instance("Model", {Name = name})
    local body = Ren.Instance("Part", {
        Name = "CameraBody", Size = Vector3.new(1.2, 0.75, 0.75), CFrame = cframe, Color = color,
        Material = Enum.Material.Neon, Transparency = 0.5, Anchored = true, CanCollide = false,
    }, model)
    local lens = Ren.Instance("Part", {
        Name = "CameraLens", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.45, 0.45, 0.45),
        CFrame = cframe * CFrame.new(0, 0, -0.58) * CFrame.Angles(0, math.rad(90), 0), Color = color,
        Material = Enum.Material.Neon, Transparency = 0.25, Anchored = true, CanCollide = false, Massless = true,
    }, model)
    Ren.Instance("WeldConstraint", {Part0 = body, Part1 = lens}, body)
    if label then
        local gui = Ren.Instance("BillboardGui", {
            Name = "RecorderLabel", Size = UDim2.fromOffset(100, 28), StudsOffset = Vector3.new(0, 1.15, 0),
            AlwaysOnTop = true, Enabled = not self.RecordingMode,
        }, body)
        Ren.Instance("TextLabel", {
            Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.25, BackgroundColor3 = Color3.new(0, 0, 0),
            TextColor3 = Color3.new(1, 1, 1), TextScaled = true, Font = Enum.Font.GothamBold, Text = label,
        }, gui)
    end
    model.PrimaryPart = body
    model.Parent = self.Folder
    if self.RecordingMode then task.defer(self.SetGhostsVisible, self, false) end
    return model
end

local function setParts(model, property, value)
    for _, object in ipairs(model:GetDescendants()) do
        if object:IsA("BasePart") then object[property] = value end
    end
end

--==============================================================================
-- Physics ghost
--==============================================================================
function Cinematic:DeleteGhost()
    self:FollowGhost(false)
    if self.GhostWeld then self.GhostWeld:Destroy() self.GhostWeld = nil end
    if self.Ghost then self.Ghost:Destroy() self.Ghost = nil end
end

function Cinematic:SpawnGhost()
    self:DeleteGhost()
    self.Ghost = self:CameraModel(workspace.CurrentCamera.CFrame, Color3.fromRGB(0, 170, 255), "Recorder_PhysicsGhostCamera", "PHYS CAM")
    setParts(self.Ghost, "Anchored", true)
    setParts(self.Ghost, "CanCollide", true)
    self:Say("Physics ghost camera spawned.")
end

function Cinematic:LockGhostToMouse()
    if not self.Ghost or not self.Ghost.PrimaryPart then self:Say("Spawn the physics ghost first.") return end
    local target = Ren.LocalPlayer:GetMouse().Target
    if not target or not target:IsA("BasePart") then self:Say("Aim at a block/part first.") return end
    if target:IsDescendantOf(self.Ghost) then self:Say("You cannot lock the ghost to itself.") return end
    if self.GhostWeld then self.GhostWeld:Destroy() end
    setParts(self.Ghost, "Anchored", false)
    setParts(self.Ghost, "CanCollide", false)
    self.GhostWeld = Ren.Instance("WeldConstraint", {Name = "Recorder_GhostLockWeld", Part0 = self.Ghost.PrimaryPart, Part1 = target}, self.Ghost.PrimaryPart)
    self:Say("Ghost locked to: " .. target.Name)
end

function Cinematic:SetGhostAnchored(anchored)
    if not self.Ghost then self:Say("No physics ghost exists.") return end
    if anchored and self.GhostWeld then self.GhostWeld:Destroy() self.GhostWeld = nil end
    setParts(self.Ghost, "Anchored", anchored)
    setParts(self.Ghost, "CanCollide", not anchored)
    self:Say(anchored and "Ghost camera anchored." or "Ghost camera unanchored. It can fall now.")
end

function Cinematic:FollowGhost(on)
    if on then
        if not self.Ghost or not self.Ghost.PrimaryPart then self:Say("Spawn the physics ghost first.") return false end
        if self.Options.BeforeTakeover then pcall(self.Options.BeforeTakeover) end
        workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
        local name = "RenCinematicGhost"
        RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 11, function()
            if self.Ghost and self.Ghost.PrimaryPart then workspace.CurrentCamera.CFrame = self.Ghost.PrimaryPart.CFrame end
        end)
        self.Maid:Set("follow", function() pcall(RunService.UnbindFromRenderStep, RunService, name) end)
        self.Following = true
        return true
    end
    if self.Following then self.Maid:Set("follow", nil) self.Following = false end
    return true
end

--==============================================================================
-- Keyframes
--==============================================================================
function Cinematic:AddKeyframe()
    local camera = workspace.CurrentCamera
    local index = #self.Keyframes + 1
    self.Keyframes[index] = {CFrame = camera.CFrame, FOV = camera.FieldOfView}
    local marker = self:CameraModel(camera.CFrame, Color3.fromRGB(190, 70, 255), "Recorder_Keyframe_" .. index, "KF " .. index)
    setParts(marker, "Anchored", true)
    for _, object in ipairs(marker:GetDescendants()) do
        if object:IsA("BasePart") then object.Size *= 0.7 object.Transparency = 0.35 end
    end
    self.Markers[index] = marker
    return index
end

function Cinematic:ClearKeyframes()
    for _, marker in ipairs(self.Markers) do pcall(marker.Destroy, marker) end
    self.Keyframes, self.Markers = {}, {}
end

function Cinematic:JumpTo(index)
    local keyframe = self.Keyframes[index]
    if not keyframe then return false end
    local camera = workspace.CurrentCamera
    camera.CameraType = Enum.CameraType.Scriptable
    camera.CFrame, camera.FieldOfView = keyframe.CFrame, keyframe.FOV
    return true
end

function Cinematic:PathCFrame(segment, alpha)
    local o, keys = self.Options, self.Keyframes
    local from, to = keys[segment], keys[segment + 1]
    if o.StopAtEachKeyframe or not o.SmoothPath then
        return from.CFrame:Lerp(to.CFrame, o.StopAtEachKeyframe and ease(alpha) or alpha)
    end
    local position = catmullRom(keys[math.max(segment - 1, 1)].CFrame.Position, from.CFrame.Position,
        to.CFrame.Position, keys[math.min(segment + 2, #keys)].CFrame.Position, alpha)
    local rotation = from.CFrame:Lerp(to.CFrame, alpha)
    return CFrame.new(position) * (rotation - rotation.Position)
end

function Cinematic:IsPlaying()
    return self.Playing == true
end

function Cinematic:StopPlayback()
    if not self.Playing then return end
    self.Playing = false
    self.Maid:Set("playback", nil)
    if self.Options.AfterPlayback then pcall(self.Options.AfterPlayback) end
end

function Cinematic:Play()
    local keys = self.Keyframes
    if #keys < 2 then return false, "You need at least 2 keyframes." end
    self:StopPlayback()
    if self.Options.BeforeTakeover then pcall(self.Options.BeforeTakeover) end
    self:FollowGhost(false)
    local camera = workspace.CurrentCamera
    camera.CameraType = Enum.CameraType.Scriptable
    camera.CFrame, camera.FieldOfView = keys[1].CFrame, keys[1].FOV
    self.Playing = true

    local segment, timer, pause = 1, 0, 0
    local name = "RenCinematicPlayback"
    RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 12, function(dt)
        local o = self.Options
        local segmentTime = math.max(o.SegmentTime, 0.05)
        if pause > 0 then
            pause -= dt
            local current = keys[segment]
            if current then camera.CFrame, camera.FieldOfView = current.CFrame, current.FOV end
            return
        end
        timer += dt
        while timer >= segmentTime do
            timer -= segmentTime
            segment += 1
            if segment >= #keys then
                if o.Loop then
                    segment, timer = 1, 0
                else
                    local last = keys[#keys]
                    camera.CFrame, camera.FieldOfView = last.CFrame, last.FOV
                    self:Say("Playback finished.")
                    task.defer(self.StopPlayback, self)
                    return
                end
            end
            if o.StopAtEachKeyframe then pause, timer = o.PauseTime, 0 return end
        end
        local from, to = keys[segment], keys[segment + 1]
        if not from or not to then return end
        local alpha = math.clamp(timer / segmentTime, 0, 1)
        camera.CFrame = self:PathCFrame(segment, alpha)
        camera.FieldOfView = from.FOV + (to.FOV - from.FOV) * alpha
    end)
    self.Maid:Set("playback", function() pcall(RunService.UnbindFromRenderStep, RunService, name) end)
    return true
end

return Cinematic
