--[[
    Universal/AntiAFK  — UNC-S v1
    Methods:
        "Actions"  every Interval seconds performs a random small action (jump / tiny walk / jump state)
        "Idled"    answers Player.Idled with a VirtualUser click (no visible movement)
        "Both"
]]
local Ren = ...

local AntiAFK = Ren.Module("AntiAFK", {
    Version = "1.0.0",
    Defaults = {
        Method = "Actions",
        Interval = 30,
        OnAction = nil,   -- function(name)
    },
})

local ACTIONS = {
    Jump = function(humanoid) humanoid.Jump = true end,
    Walk = function(humanoid, root)
        humanoid:MoveTo(root.Position + Vector3.new(math.random(-3, 3), 0, math.random(-3, 3)))
    end,
    JumpState = function(humanoid) humanoid:ChangeState(Enum.HumanoidStateType.Jumping) end,
}
local ACTION_NAMES = {"Jump", "Walk", "JumpState"}

function AntiAFK:OnEnable()
    local o = self.Options
    if o.Method == "Actions" or o.Method == "Both" then
        local last = os.clock()
        self.Active:Give(Ren.Every(5, function()
            if os.clock() - last < o.Interval then return end
            local humanoid, root = Ren.LocalHumanoid(), Ren.LocalRoot()
            if not humanoid or not root or humanoid.Health <= 0 then return end
            local name = ACTION_NAMES[math.random(1, #ACTION_NAMES)]
            ACTIONS[name](humanoid, root)
            last = os.clock()
            if o.OnAction then pcall(o.OnAction, name) end
        end, "AntiAFK"))
    end
    if o.Method == "Idled" or o.Method == "Both" then
        local virtualUser = Ren.Services.VirtualUser
        self.Active:Give(Ren.LocalPlayer.Idled:Connect(function()
            pcall(function()
                virtualUser:CaptureController()
                virtualUser:ClickButton2(Vector2.zero)
            end)
            if o.OnAction then pcall(o.OnAction, "Idled") end
        end))
    end
end

function AntiAFK:OnSet(key)
    if key == "Method" and self.Enabled then self:Disable() self:Enable() end
end

return AntiAFK
