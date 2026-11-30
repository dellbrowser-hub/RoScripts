--[[
    Universal/Noclip  — UNC-S v1
    Keeps every BasePart of the local character non-collidable while enabled.
    The part list is cached per character (no GetDescendants every frame).
    Original CanCollide values are restored on disable.
]]
local Ren = ...

local Noclip = Ren.Module("Noclip", {
    Version = "1.0.0",
    Defaults = {
        Restore = true,        -- restore original CanCollide on disable
        GettingUp = true,      -- humanoid GettingUp after disable (prevents getting stuck)
    },
})

function Noclip:Track(character)
    self.Parts = {}
    self.Original = self.Original or {}
    self.Active:Set("descendants", nil)
    if not character then return end
    local parts = self.Parts
    for _, d in ipairs(character:GetDescendants()) do
        if d:IsA("BasePart") then parts[#parts + 1] = d end
    end
    self.Active:Set("descendants", character.DescendantAdded:Connect(function(d)
        if d:IsA("BasePart") then parts[#parts + 1] = d end
    end))
end

function Noclip:OnEnable()
    self.Original = {}
    self:Track(Ren.LocalCharacter())
    self.Active:Give(Ren.LocalPlayer.CharacterAdded:Connect(function(character) self:Track(character) end))
    self.Active:Give(Ren.Step(function()
        local original = self.Original
        for _, part in ipairs(self.Parts) do
            if part.CanCollide then
                if original[part] == nil then original[part] = true end
                part.CanCollide = false
            end
        end
    end, {Event = "Stepped", Name = "Noclip"}))
end

function Noclip:OnDisable()
    if self.Options.Restore then
        for part, value in pairs(self.Original or {}) do
            if part.Parent then part.CanCollide = value end
        end
    end
    self.Original = {}
    self.Parts = {}
    if self.Options.GettingUp then
        local humanoid = Ren.LocalHumanoid()
        if humanoid then pcall(humanoid.ChangeState, humanoid, Enum.HumanoidStateType.GettingUp) end
    end
end

return Noclip
