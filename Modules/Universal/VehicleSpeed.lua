--[[
    Universal/VehicleSpeed  — UNC-S v1
    Drives the assembly the local character is part of (seated vehicle) along its look vector.
    Hold actions (set with :SetHolding(action, bool)):
        SpeedUp       +Step studs/s per Heartbeat, clamped to MaxSpeed
        SpeedDown     -Step studs/s per Heartbeat
        Brake         moves forward speed toward 0 by Step
        InstantBrake  removes all forward speed
        Unreal        sets forward speed to MaxSpeed
    Side velocity is always preserved. :GetSpeed() returns signed forward speed (studs/s).
]]
local Ren = ...

local VehicleSpeed = Ren.Module("VehicleSpeed", {
    Version = "1.0.0",
    Defaults = {
        Step = 10,
        MaxSpeed = 500,
        GetRoot = nil,   -- function() -> BasePart (default: local HumanoidRootPart)
    },
})

local ACTIONS = {"SpeedUp", "SpeedDown", "Brake", "InstantBrake", "Unreal"}
VehicleSpeed.Actions = ACTIONS

function VehicleSpeed:Init()
    self.Holding = {}
end

function VehicleSpeed:Root()
    if self.Options.GetRoot then return self.Options.GetRoot() end
    local character = Ren.LocalCharacter()
    return character and character:FindFirstChild("HumanoidRootPart")
end

function VehicleSpeed:GetSpeed()
    local root = self:Root()
    if not root then return nil end
    return root.AssemblyLinearVelocity:Dot(root.CFrame.LookVector)
end

function VehicleSpeed:SetHolding(action, state)
    self.Holding[action] = state == true
end

function VehicleSpeed:ReleaseAll()
    table.clear(self.Holding)
end

function VehicleSpeed:Apply(action)
    local root = self:Root()
    if not root then return end
    local o = self.Options
    local velocity = root.AssemblyLinearVelocity
    local forward = root.CFrame.LookVector
    local speed = velocity:Dot(forward)
    local side = velocity - forward * speed
    if action == "SpeedUp" then
        speed = math.clamp(speed + o.Step, -o.MaxSpeed, o.MaxSpeed)
    elseif action == "SpeedDown" then
        speed = math.clamp(speed - o.Step, -o.MaxSpeed, o.MaxSpeed)
    elseif action == "Brake" then
        speed = math.abs(speed) <= o.Step and 0 or (speed - math.sign(speed) * o.Step)
    elseif action == "InstantBrake" then
        speed = 0
    elseif action == "Unreal" then
        speed = o.MaxSpeed
    end
    root.AssemblyLinearVelocity = forward * speed + side
end

function VehicleSpeed:OnEnable()
    self.Active:Give(Ren.Step(function()
        for _, action in ipairs(ACTIONS) do
            if self.Holding[action] then self:Apply(action) end
        end
    end, {Event = "Heartbeat", Name = "VehicleSpeed"}))
end

function VehicleSpeed:OnDisable()
    self:ReleaseAll()
end

return VehicleSpeed
