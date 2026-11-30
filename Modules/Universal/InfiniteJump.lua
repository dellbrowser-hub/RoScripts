--[[
    Universal/InfiniteJump  — UNC-S v1
    Every jump request forces the Jumping state (mid-air jumps).
]]
local Ren = ...

local InfiniteJump = Ren.Module("InfiniteJump", {
    Version = "1.0.0",
    Defaults = {},
})

function InfiniteJump:OnEnable()
    self.Active:Give(Ren.Services.UserInputService.JumpRequest:Connect(function()
        local humanoid = Ren.LocalHumanoid()
        if humanoid and humanoid.Health > 0 then
            humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end))
end

return InfiniteJump
