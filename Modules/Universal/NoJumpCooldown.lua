--[[
    Universal/NoJumpCooldown  — UNC-S v1
    Keeps the humanoid "JumpCooldown" attribute (and legacy property when present) at 0.
]]
local Ren = ...

local NoJumpCooldown = Ren.Module("NoJumpCooldown", {
    Version = "1.0.0",
    Defaults = {
        Attribute = "JumpCooldown",
    },
})

function NoJumpCooldown:OnEnable()
    local propertyWorks = true
    self.Active:Give(Ren.Step(function()
        local humanoid = Ren.LocalHumanoid()
        if not humanoid then return end
        local attribute = self.Options.Attribute
        if humanoid:GetAttribute(attribute) ~= 0 then humanoid:SetAttribute(attribute, 0) end
        if propertyWorks then
            propertyWorks = pcall(function() humanoid.JumpCooldown = 0 end)
        end
    end, {Event = "Heartbeat", Name = "NoJumpCooldown"}))
end

return NoJumpCooldown
