--[[
    Universal/Freecam  — UNC-S v1
    Smooth free camera: WASD/arrows, E/Space up, Q/Shift down, LeftControl = fast, hold RMB to look.
    SinkMovement blocks character movement keys while flying the camera.

    Curve stabilizer (cinematic slider / crane shots):
        Curve = true, LockAngle, SliderMode (A/D sideways + vertical only), LockX/LockY/LockZ
        :CaptureCurvePosition() :CaptureCurveAngle() :CaptureCurve()
    :ReturnToPlayer() restores the normal follow camera.
]]
local Ren = ...
local UserInputService = Ren.Services.UserInputService
local ContextActionService = Ren.Services.ContextActionService

local Freecam = Ren.Module("Freecam", {
    Version = "1.0.0",
    Defaults = {
        Speed = 35,
        FastMultiplier = 3,
        Smoothness = 12,
        Sensitivity = 0.003,
        SinkMovement = true,
        Priority = Enum.RenderPriority.Camera.Value + 10,

        Curve = false,
        LockAngle = true,
        SliderMode = true,
        LockX = false, LockY = true, LockZ = false,
        X = 0, Y = 0, Z = 0, Yaw = 0, Pitch = 0,
    },
})

local SINK_ACTION = "RenFreecamSink"
local SINK_KEYS = {Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Space,
    Enum.KeyCode.LeftShift, Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right}

local function yawPitch(cframe)
    local look = cframe.LookVector
    return math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
end
Freecam.YawPitch = yawPitch

local function down(...)
    for _, code in ipairs({...}) do
        if UserInputService:IsKeyDown(code) then return true end
    end
    return false
end

function Freecam:CaptureCurvePosition()
    local position = workspace.CurrentCamera.CFrame.Position
    self.Options.X, self.Options.Y, self.Options.Z = position.X, position.Y, position.Z
end

function Freecam:CaptureCurveAngle()
    self.Options.Yaw, self.Options.Pitch = yawPitch(workspace.CurrentCamera.CFrame)
end

function Freecam:CaptureCurve()
    self:CaptureCurvePosition()
    self:CaptureCurveAngle()
end

function Freecam:SetSink(on)
    ContextActionService:UnbindAction(SINK_ACTION)
    if on then
        ContextActionService:BindActionAtPriority(SINK_ACTION, function() return Enum.ContextActionResult.Sink end,
            false, 9999, table.unpack(SINK_KEYS))
    end
end

function Freecam:OnSet(key, value)
    if key == "SinkMovement" and self.Enabled then self:SetSink(value) end
end

function Freecam:OnEnable()
    local o = self.Options
    local camera = workspace.CurrentCamera
    camera.CameraType = Enum.CameraType.Scriptable
    local cframe = camera.CFrame
    local yaw, pitch = yawPitch(cframe)
    local velocity = Vector3.zero
    local looking = false
    self:SetSink(o.SinkMovement)

    local bindName = "RenFreecam_" .. Ren.Services.HttpService:GenerateGUID(false)
    Ren.Services.RunService:BindToRenderStep(bindName, o.Priority, function(dt)
        local typing = UserInputService:GetFocusedTextBox() ~= nil
        local wantLook = not typing and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
        if wantLook ~= looking then
            looking = wantLook
            UserInputService.MouseBehavior = looking and Enum.MouseBehavior.LockCurrentPosition or Enum.MouseBehavior.Default
        end

        if o.Curve and o.LockAngle then
            yaw, pitch = o.Yaw, o.Pitch
        elseif looking then
            local delta = UserInputService:GetMouseDelta()
            yaw -= delta.X * o.Sensitivity
            pitch = math.clamp(pitch - delta.Y * o.Sensitivity, math.rad(-85), math.rad(85))
        end

        local rotation = CFrame.Angles(0, yaw, 0) * CFrame.Angles(-pitch, 0, 0)
        local direction = Vector3.zero
        if not typing then
            local slider = o.Curve and o.SliderMode
            if not slider then
                if down(Enum.KeyCode.W, Enum.KeyCode.Up) then direction += rotation.LookVector end
                if down(Enum.KeyCode.S, Enum.KeyCode.Down) then direction -= rotation.LookVector end
            end
            if down(Enum.KeyCode.D, Enum.KeyCode.Right) then direction += rotation.RightVector end
            if down(Enum.KeyCode.A, Enum.KeyCode.Left) then direction -= rotation.RightVector end
            if down(Enum.KeyCode.Space, Enum.KeyCode.E) then direction += Vector3.yAxis end
            if down(Enum.KeyCode.LeftShift, Enum.KeyCode.Q) then direction -= Vector3.yAxis end
        end
        if direction.Magnitude > 0 then direction = direction.Unit end

        local speed = o.Speed * (down(Enum.KeyCode.LeftControl) and o.FastMultiplier or 1)
        velocity = velocity:Lerp(direction * speed, 1 - math.exp(-dt * o.Smoothness))
        local position = cframe.Position + velocity * dt
        if o.Curve then
            position = Vector3.new(o.LockX and o.X or position.X, o.LockY and o.Y or position.Y, o.LockZ and o.Z or position.Z)
        end
        cframe = CFrame.new(position) * rotation
        workspace.CurrentCamera.CFrame = cframe
    end)

    self.Active:Give(function()
        pcall(Ren.Services.RunService.UnbindFromRenderStep, Ren.Services.RunService, bindName)
        self:SetSink(false)
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
    end)
end

-- Disables the freecam and gives the camera back to the character.
function Freecam:ReturnToPlayer()
    self:Disable()
    local camera = workspace.CurrentCamera
    camera.CameraType = Enum.CameraType.Custom
    local humanoid = Ren.LocalHumanoid()
    if humanoid then camera.CameraSubject = humanoid end
    UserInputService.MouseBehavior = Enum.MouseBehavior.Default
end

-- Standard controls.  spec = {Name, Keybind, Flag}
function Freecam:Controls(container, spec)
    spec = spec or {}
    local UI = Ren.UI
    local controls = {Toggle = UI.FeatureToggle(container, self, {Name = spec.Name or "Freecam", Keybind = spec.Keybind, Flag = spec.Flag,
        Description = "WASD, E/Q up/down, Ctrl fast, hold right click to look"})}
    controls.Speed = UI.Slider(container, self, "Speed", {Name = "Speed", Min = 5, Max = 250, Default = self.Options.Speed, Flag = spec.Flag})
    controls.Smoothness = UI.Slider(container, self, "Smoothness", {Name = "Smoothness", Min = 1, Max = 40, Default = self.Options.Smoothness, Flag = spec.Flag})
    controls.Sensitivity = UI.Slider(container, self, "Sensitivity", {Name = "Mouse Sensitivity", Min = 1, Max = 10,
        Default = math.floor(self.Options.Sensitivity * 1000 + 0.5), Map = function(v) return v / 1000 end, Flag = spec.Flag})
    controls.Sink = UI.Check(container, self, "SinkMovement", {Name = "Freeze Character", Description = "Movement keys only move the camera",
        Default = self.Options.SinkMovement, Flag = spec.Flag})
    return controls
end

return Freecam
