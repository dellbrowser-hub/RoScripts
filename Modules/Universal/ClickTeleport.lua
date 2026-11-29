--[[
    Universal/ClickTeleport  — UNC-S v1
    Teleports the character to the mouse hit position on left click.
    RequireKey: optional KeyCode name that must be held while clicking (e.g. "LeftControl").
]]
local Ren = ...

local ClickTeleport = Ren.Module("ClickTeleport", {
    Version = "1.0.0",
    Defaults = {
        HeightOffset = 5,
        RequireKey = nil,
    },
})

function ClickTeleport:OnEnable()
    local mouse = Ren.LocalPlayer:GetMouse()
    self.Active:Give(mouse.Button1Down:Connect(function()
        local o = self.Options
        if o.RequireKey and not Ren.Input.IsDown(o.RequireKey) then return end
        local root = Ren.LocalRoot()
        local hit = mouse.Hit
        if root and hit then
            root.CFrame = CFrame.new(hit.Position + Vector3.new(0, o.HeightOffset, 0))
        end
    end))
end

return ClickTeleport
