--[[
    Universal/Humanoid  — UNC-S v1
    Applies character / world stats and re-applies them after respawn.
    Any option left nil is never touched. Originals are restored on disable.

        WalkSpeed, JumpPower, HipHeight   (humanoid)
        Gravity                           (workspace)
        FieldOfView                       (camera)
        Enforce = true                    re-apply when the game changes a value
]]
local Ren = ...

local Humanoid = Ren.Module("Humanoid", {
    Version = "1.0.0",
    Defaults = {
        WalkSpeed = nil,
        JumpPower = nil,
        HipHeight = nil,
        Gravity = nil,
        FieldOfView = nil,
        Enforce = false,
        EnforceRate = 0.1,
    },
})

local HUMANOID_KEYS = {WalkSpeed = true, JumpPower = true, HipHeight = true}

function Humanoid:Init()
    self.Originals = {}
end

function Humanoid:Capture()
    local humanoid = Ren.LocalHumanoid()
    local camera = workspace.CurrentCamera
    local originals = self.Originals
    if humanoid then
        originals.WalkSpeed = originals.WalkSpeed or humanoid.WalkSpeed
        originals.JumpPower = originals.JumpPower or humanoid.JumpPower
        originals.HipHeight = originals.HipHeight or humanoid.HipHeight
        originals.UseJumpPower = originals.UseJumpPower == nil and humanoid.UseJumpPower or originals.UseJumpPower
    end
    originals.Gravity = originals.Gravity or workspace.Gravity
    if camera then originals.FieldOfView = originals.FieldOfView or camera.FieldOfView end
end

function Humanoid:Apply()
    local o = self.Options
    local humanoid = Ren.LocalHumanoid()
    if humanoid then
        if o.WalkSpeed and humanoid.WalkSpeed ~= o.WalkSpeed then humanoid.WalkSpeed = o.WalkSpeed end
        if o.JumpPower then
            humanoid.UseJumpPower = true
            if humanoid.JumpPower ~= o.JumpPower then humanoid.JumpPower = o.JumpPower end
        end
        if o.HipHeight and humanoid.HipHeight ~= o.HipHeight then humanoid.HipHeight = o.HipHeight end
    end
    if o.Gravity and workspace.Gravity ~= o.Gravity then workspace.Gravity = o.Gravity end
    local camera = workspace.CurrentCamera
    if o.FieldOfView and camera and camera.FieldOfView ~= o.FieldOfView then camera.FieldOfView = o.FieldOfView end
end

function Humanoid:OnEnable()
    self:Capture()
    self:Apply()
    self.Active:Give(Ren.LocalPlayer.CharacterAdded:Connect(function(character)
        character:WaitForChild("Humanoid", 5)
        task.wait(0.25)
        if self.Enabled then self:Apply() end
    end))
    if self.Options.Enforce then
        self.Active:Give(Ren.Step(function() self:Apply() end, {Event = "Heartbeat", Rate = self.Options.EnforceRate, Name = "Humanoid"}))
    end
end

function Humanoid:OnSet(key, value, old)
    if not self.Enabled then return end
    if key == "Enforce" then self:Disable() self:Enable() return end
    if value == nil and old ~= nil then
        self:RestoreKey(key)
    else
        self:Apply()
    end
end

function Humanoid:RestoreKey(key)
    local originals = self.Originals
    local humanoid = Ren.LocalHumanoid()
    if HUMANOID_KEYS[key] and humanoid and originals[key] then
        humanoid[key] = originals[key]
        if key == "JumpPower" and originals.UseJumpPower ~= nil then humanoid.UseJumpPower = originals.UseJumpPower end
    elseif key == "Gravity" and originals.Gravity then
        workspace.Gravity = originals.Gravity
    elseif key == "FieldOfView" and originals.FieldOfView and workspace.CurrentCamera then
        workspace.CurrentCamera.FieldOfView = originals.FieldOfView
    end
end

function Humanoid:OnDisable()
    for _, key in ipairs({"WalkSpeed", "JumpPower", "HipHeight", "Gravity", "FieldOfView"}) do
        if self.Options[key] ~= nil then self:RestoreKey(key) end
    end
    self.Originals = {}
end

-- Standard controls: one slider per stat.  spec = {Stats = {"WalkSpeed", "JumpPower", "Gravity", "FieldOfView", "HipHeight"}, Flag}
local RANGES = {
    WalkSpeed = {"Walk Speed", 5, 150, 1}, JumpPower = {"Jump Power", 10, 250, 5}, HipHeight = {"Hip Height", 0, 20, 1},
    Gravity = {"Gravity", 0, 300, 5}, FieldOfView = {"Field of View", 40, 120, 1},
}
function Humanoid:Controls(container, spec)
    spec = spec or {}
    local controls = {}
    for _, key in ipairs(spec.Stats or {"WalkSpeed", "JumpPower"}) do
        local info = RANGES[key]
        controls[key] = Ren.UI.Slider(container, self, key, {Name = info[1], Min = info[2], Max = info[3], Step = info[4],
            Default = math.floor(self.Options[key] or info[2]), Flag = spec.Flag})
    end
    return controls
end

return Humanoid
