--[[
    Universal/Fly  — UNC-S v1
    Methods:
        "Velocity"  LinearVelocity + AlignOrientation, smooth acceleration (modern physics)
        "Legacy"    BodyVelocity + BodyGyro with PlatformStand (works where constraints are blocked)
    Input: W/A/S/D + UpKey/DownKey. On touch devices the thumbstick (Humanoid.MoveDirection) steers.
    Re-applies itself after respawn while enabled.
]]
local Ren = ...
local UserInputService = Ren.Services.UserInputService

local Fly = Ren.Module("Fly", {
    Version = "1.0.0",
    Defaults = {
        Method = "Velocity",     -- "Velocity" | "Legacy"
        Speed = 60,
        Acceleration = 10,       -- 0 = instant velocity changes
        UpKey = "Space",
        DownKey = "LeftControl",
        FlatForward = true,      -- W moves horizontally (camera pitch ignored, use Up/Down keys)
        FaceCamera = true,       -- body yaw follows the camera
        PlatformStand = nil,     -- nil = Method default (Legacy true, Velocity false)
        OnStop = nil,            -- function() fired when flight ends by itself (death/reset)
    },
})

local function keyDown(name)
    local code = name and Enum.KeyCode[name]
    return code ~= nil and UserInputService:IsKeyDown(code)
end

function Fly:OnEnable()
    self:Attach()
    self.Active:Give(Ren.LocalPlayer.CharacterAdded:Connect(function()
        task.wait(0.3)
        if self.Enabled then self:Attach() end
    end))
    self.Active:Give(function() self:Detach() end)
end

function Fly:OnSet(key)
    if (key == "Method" or key == "PlatformStand") and self.Enabled then self:Attach() end
end

function Fly:Detach()
    local rig = self.Rig
    self.Rig = nil
    if not rig then return end
    rig.Maid:Clean()
    local humanoid, root = rig.Humanoid, rig.Root
    if humanoid and humanoid.Parent then
        humanoid.AutoRotate = rig.AutoRotate
        humanoid.PlatformStand = false
        humanoid:ChangeState(rig.Legacy and Enum.HumanoidStateType.Freefall or Enum.HumanoidStateType.GettingUp)
    end
    if root and root.Parent then root.AssemblyLinearVelocity = Vector3.zero end
end

function Fly:Attach()
    self:Detach()
    local character = Ren.LocalCharacter()
    local humanoid = Ren.GetHumanoid(character)
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not humanoid or not root then return false end

    local o = self.Options
    local legacy = o.Method == "Legacy"
    local rig = {Maid = Ren.Maid.new(), Humanoid = humanoid, Root = root, AutoRotate = humanoid.AutoRotate,
        Legacy = legacy, Velocity = Vector3.zero}
    self.Rig = rig
    local platformStand = o.PlatformStand
    if platformStand == nil then platformStand = legacy end

    humanoid.Sit = false
    if o.FaceCamera then humanoid.AutoRotate = false end

    local mover, aligner
    if legacy then
        pcall(function() humanoid:ChangeState(Enum.HumanoidStateType.Physics) end)
        mover = rig.Maid:Give(Ren.Instance("BodyVelocity", {
            MaxForce = Vector3.new(math.huge, math.huge, math.huge), Velocity = Vector3.zero,
        }, root))
        aligner = rig.Maid:Give(Ren.Instance("BodyGyro", {
            MaxTorque = Vector3.new(math.huge, math.huge, math.huge), D = 2500, P = 50000, CFrame = root.CFrame,
        }, root))
    else
        local attachment = rig.Maid:Give(Ren.Instance("Attachment", {Name = "RenFlyAttachment"}, root))
        mover = rig.Maid:Give(Ren.Instance("LinearVelocity", {
            Name = "RenFlyVelocity", Attachment0 = attachment, RelativeTo = Enum.ActuatorRelativeTo.World,
            MaxForce = math.huge, VectorVelocity = Vector3.zero,
        }, root))
        aligner = rig.Maid:Give(Ren.Instance("AlignOrientation", {
            Name = "RenFlyOrientation", Mode = Enum.OrientationAlignmentMode.OneAttachment, Attachment0 = attachment,
            MaxTorque = math.huge, MaxAngularVelocity = math.huge, Responsiveness = 25, RigidityEnabled = false,
            Enabled = o.FaceCamera,
        }, root))
    end

    rig.Maid:Give(humanoid.Died:Connect(function()
        self:Disable()
        if o.OnStop then pcall(o.OnStop) end
    end))

    rig.Maid:Give(Ren.Step(function(dt)
        if not root.Parent or humanoid.Health <= 0 then return end
        if platformStand then humanoid.PlatformStand = true end
        local camera = workspace.CurrentCamera
        local look, right = camera.CFrame.LookVector, camera.CFrame.RightVector
        local forward = look
        if o.FlatForward then
            forward = Vector3.new(look.X, 0, look.Z)
            if forward.Magnitude < 0.01 then forward = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z) end
            forward = forward.Unit
            right = Vector3.new(right.X, 0, right.Z).Unit
        end

        local direction = Vector3.zero
        if not UserInputService:GetFocusedTextBox() then
            if keyDown("W") then direction += forward end
            if keyDown("S") then direction -= forward end
            if keyDown("D") then direction += right end
            if keyDown("A") then direction -= right end
            if keyDown(o.UpKey) then direction += Vector3.yAxis end
            if keyDown(o.DownKey) then direction -= Vector3.yAxis end
        end
        if direction.Magnitude < 0.01 and humanoid.MoveDirection.Magnitude > 0.01 then
            direction = humanoid.MoveDirection -- touch thumbstick / gamepad
        end

        local desired = direction.Magnitude > 0 and direction.Unit * o.Speed or Vector3.zero
        if o.Acceleration > 0 then
            rig.Velocity = rig.Velocity:Lerp(desired, 1 - math.exp(-o.Acceleration * dt))
        else
            rig.Velocity = desired
        end

        if legacy then
            mover.Velocity = rig.Velocity
            aligner.CFrame = camera.CFrame
        else
            mover.VectorVelocity = rig.Velocity
            if o.FaceCamera then aligner.CFrame = CFrame.lookAt(root.Position, root.Position + forward) end
        end
    end, {Event = "Heartbeat", Name = "Fly"}))
    return true
end

function Fly:IsFlying()
    return self.Rig ~= nil
end

-- Standard controls: toggle (+keybind) and speed.  spec = {Name, Keybind, Flag, Speed = {Min, Max}}
function Fly:Controls(container, spec)
    spec = spec or {}
    local UI = Ren.UI
    local controls = {Toggle = UI.FeatureToggle(container, self, {Name = spec.Name or "Fly", Keybind = spec.Keybind, Flag = spec.Flag,
        Description = spec.Description or "WASD to move, " .. self.Options.UpKey .. " / " .. self.Options.DownKey .. " up and down"})}
    local range = spec.Speed or {}
    controls.Speed = UI.Slider(container, self, "Speed", {Name = "Fly Speed", Min = range.Min or 10, Max = range.Max or 300, Step = 5,
        Default = self.Options.Speed, Flag = spec.Flag})
    return controls
end

return Fly
