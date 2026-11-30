--[[
    Universal/Follow  — UNC-S v1
    Attaches the local character to another player.
    Modes:
        "Follow"    walk behind the target (pathless MoveTo, pivots when far, copies jumps)
        "Backpack"  ride on the target's back (AlignPosition rig, collisions off)
        "Head"      stand on the target's head
    Usage: Follow.new():SetTarget(player):Enable()
]]
local Ren = ...

local Follow = Ren.Module("Follow", {
    Version = "1.0.0",
    Defaults = {
        Mode = "Follow",
        Distance = 5,
        TeleportDistance = 80,
        MaxVelocity = 120,
        OnStop = nil,          -- function(reason)
    },
})

function Follow:Init()
    self.Target = nil
end

function Follow:SetTarget(player)
    self.Target = player
    if self.Enabled then self:Disable() self:Enable() end
    return self
end

function Follow:Stop(reason)
    self:Disable()
    if self.Options.OnStop then pcall(self.Options.OnStop, reason) end
end

function Follow:OnEnable()
    local target = self.Target
    local character = Ren.LocalCharacter()
    local humanoid = Ren.GetHumanoid(character)
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not target or target == Ren.LocalPlayer then error("no valid target player") end
    if not humanoid or not root then error("character not ready") end

    local o = self.Options
    self.Rig = {Humanoid = humanoid, AutoRotate = humanoid.AutoRotate, Collide = {}}
    local rig = self.Rig

    if o.Mode ~= "Follow" then
        for _, d in ipairs(character:GetDescendants()) do
            if d:IsA("BasePart") then rig.Collide[d] = d.CanCollide d.CanCollide = false end
        end
        local attachment = self.Active:Give(Ren.Instance("Attachment", {Name = "RenFollowAttachment"}, root))
        rig.Position = self.Active:Give(Ren.Instance("AlignPosition", {
            Mode = Enum.PositionAlignmentMode.OneAttachment, Attachment0 = attachment, MaxForce = math.huge,
            MaxVelocity = o.MaxVelocity, Responsiveness = 55, RigidityEnabled = false,
        }, root))
        rig.Orientation = self.Active:Give(Ren.Instance("AlignOrientation", {
            Mode = Enum.OrientationAlignmentMode.OneAttachment, Attachment0 = attachment, MaxTorque = math.huge,
            MaxAngularVelocity = math.huge, Responsiveness = 40,
        }, root))
        humanoid.AutoRotate = false
        humanoid.PlatformStand = true
        humanoid.Sit = false
    end

    self.Active:Give(Ren.LocalPlayer.CharacterRemoving:Connect(function()
        task.defer(function() self:Stop("character removed") end)
    end))

    self.Active:Give(Ren.Step(function()
        if not target.Parent then task.defer(function() self:Stop("target left") end) return end
        local targetCharacter = target.Character
        local targetRoot = targetCharacter and targetCharacter:FindFirstChild("HumanoidRootPart")
        if not targetRoot or not root.Parent then return end

        if o.Mode == "Follow" then
            local goal = targetRoot.Position - targetRoot.CFrame.LookVector * o.Distance
            local separation = (goal - root.Position).Magnitude
            humanoid.PlatformStand = false
            humanoid.AutoRotate = true
            humanoid.Sit = false
            if separation > o.TeleportDistance then
                character:PivotTo(CFrame.lookAt(goal, targetRoot.Position))
            elseif separation > 1.5 then
                humanoid:MoveTo(goal)
            else
                humanoid:MoveTo(root.Position)
            end
            local targetHumanoid = targetCharacter:FindFirstChildOfClass("Humanoid")
            if targetHumanoid then
                local state = targetHumanoid:GetState()
                if state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall then
                    humanoid.Jump = true
                end
            end
            return
        end

        local goal = o.Mode == "Backpack" and targetRoot.CFrame:PointToWorldSpace(Vector3.new(0, 0.5, 1.75))
            or (targetRoot.Position + Vector3.new(0, 3.25, 0))
        rig.Position.Position = goal
        rig.Orientation.CFrame = CFrame.lookAt(goal, goal - targetRoot.CFrame.LookVector)
    end, {Event = "Heartbeat", Name = "Follow"}))
end

function Follow:OnDisable()
    local rig = self.Rig
    self.Rig = nil
    if not rig then return end
    local humanoid = rig.Humanoid
    if humanoid and humanoid.Parent then
        humanoid.PlatformStand = false
        humanoid.Sit = false
        humanoid.AutoRotate = rig.AutoRotate
        humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
    end
    for part, value in pairs(rig.Collide) do
        if part.Parent then part.CanCollide = value end
    end
end

function Follow:OnSet(key)
    if key == "Mode" and self.Enabled then self:Disable() self:Enable() end
end

return Follow
