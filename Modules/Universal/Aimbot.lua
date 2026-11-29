--[[
    Universal/Aimbot  — UNC-S v1
    Camera (or mouse) aim assist with a FOV circle.

    Target source: GetTargets() -> {Target}  (default: every other player)
    Hooks: Filter(target), GetAimPart(target), GetAimPosition(target, part, camera),
           Trigger() -> bool (hold-to-aim), OnTargetChanged(target|nil)

    Behaviour knobs (all optional):
        Smoothness   lerp alpha per frame (1 = instant)
        Adaptive     scale alpha by distance to FOV edge (HollowPoint style)
        SnapRadius   px zone where the aim hard-snaps every frame (fights recoil)
        Sticky       keep the current target until it leaves FOV * StickyBreakMultiplier
        SwitchThreshold  only switch sticky target if a new one is this much closer (0.7 = 30%)
        MouseBreak   large mouse movement pauses the lock for MouseBreakCooldown
]]
local Ren = ...

local Aimbot = Ren.Module("Aimbot", {
    Version = "1.0.0",
    Defaults = {
        GetTargets = nil,
        Filter = nil,
        TeamCheck = false,
        FriendCheck = false,
        MaxDistance = 1000,

        TargetPart = "Head",          -- string or list of fallback names
        GetAimPart = nil,             -- function(target) -> BasePart
        GetAimPosition = nil,         -- function(target, part, camera) -> Vector3

        FOV = 150,
        UseFOV = true,
        FOVOrigin = "Center",         -- "Center" | "Mouse"
        ShowFOV = true,
        StandbyFOV = false,           -- keep drawing the FOV circle while the aimbot is disabled
        FOVColor = Color3.fromRGB(255, 255, 255),
        FOVThickness = 1,
        FOVTransparency = 0,
        FOVFilled = false,
        FOVSides = 64,

        Method = "Camera",            -- "Camera" | "Mouse"
        Smoothness = 0.2,
        Adaptive = false,
        AdaptiveMin = 0.1,
        SnapRadius = 0,
        Prediction = 0,               -- seconds of velocity lead
        PredictionDistanceScale = false, -- lead *= distance / 1000

        WallCheck = false,
        WallCheckRays = 1,
        WallCheckPassThrough = false, -- ignore glass / non-collide parts
        WallCheckIgnore = nil,        -- function() -> {Instance}

        Sticky = false,
        StickyBreakMultiplier = 1.3,  -- math.huge = never break while valid
        StickyRequireOnScreen = true,
        SwitchThreshold = 0,

        Priority = "Crosshair",       -- "Crosshair" | "Distance" | "Health"
        Trigger = nil,                -- function() -> bool
        MouseBreak = false,
        MouseBreakThreshold = 9,
        MouseBreakCooldown = 0.28,

        OnTargetChanged = nil,
    },
})

function Aimbot:Init()
    self.Target = nil
    self.BreakUntil = 0
    if not self.Options.GetTargets then self.Options.GetTargets = Ren.Targets.Players() end
    self.Maid:Give(self.Changed:Connect(function(key)
        if key == "Enabled" or key == "StandbyFOV" then self:UpdateStandby() end
    end))
    self:UpdateStandby()
end

-- Draws the FOV circle while disabled when StandbyFOV is on.
function Aimbot:UpdateStandby()
    local wanted = self.Options.StandbyFOV and not self.Enabled and not self.Destroyed
    if wanted and not self.Standby then
        local circle = Ren.Draw("Circle", {Filled = false})
        local step = Ren.Step(function()
            local active = self.Circle
            self.Circle = circle
            self:DrawFOV(self:Origin())
            self.Circle = active
        end, {Name = "AimbotStandby"})
        self.Standby = true
        self.Maid:Set("standby", function()
            step:Disconnect()
            if circle then pcall(function() circle:Remove() end) end
        end)
    elseif not wanted and self.Standby then
        self.Standby = nil
        self.Maid:Set("standby", nil)
    end
end

function Aimbot:OnEnable()
    self.Circle = self.Active:Give(Ren.Draw("Circle", {Filled = false}))
    self.Active:Give(Ren.Step(function() self:Step() end, {Event = "Camera", Name = "Aimbot"}))
    self.Active:Give(function()
        self.Circle = nil
        self:SetTarget(nil)
    end)
end

--==============================================================================
-- Helpers
--==============================================================================
function Aimbot:Origin()
    if self.Options.FOVOrigin == "Mouse" then return Ren.MousePosition() end
    return Ren.ScreenCenter()
end

function Aimbot:AimPart(target)
    local o = self.Options
    if o.GetAimPart then
        local ok, part = pcall(o.GetAimPart, target)
        if ok then return part end
        return nil
    end
    return Ren.FindPart(target.Model, o.TargetPart) or target.Model:FindFirstChild("Head") or target.Root
end

function Aimbot:AimPosition(target, part, camera)
    local o = self.Options
    if o.GetAimPosition then
        local ok, position = pcall(o.GetAimPosition, target, part, camera)
        if ok and typeof(position) == "Vector3" then return position end
    end
    local position = part.Position
    if o.Prediction ~= 0 and target.Root then
        local lead = o.Prediction
        if o.PredictionDistanceScale then
            lead *= (position - camera.CFrame.Position).Magnitude / 1000
        end
        position += target.Root.AssemblyLinearVelocity * lead
    end
    return position
end

function Aimbot:Allowed(target)
    local o = self.Options
    if not target or not target.Model or not target.Root or not target.Root.Parent then return false end
    if not Ren.IsAlive(target.Model) then return false end
    if target.Player then
        if o.TeamCheck and Ren.SameTeam(target.Player, Ren.LocalPlayer) then return false end
        if o.FriendCheck and Ren.IsFriend(target.Player) then return false end
    end
    if o.Filter then
        local ok, result = pcall(o.Filter, target)
        if not ok or result == false then return false end
    end
    return true
end

function Aimbot:Visible(target, part)
    local o = self.Options
    if not o.WallCheck then return true end
    local ignore
    if o.WallCheckIgnore then
        local ok, list = pcall(o.WallCheckIgnore)
        ignore = ok and list or nil
    end
    return Ren.IsVisible(part.Position, {
        Target = target.Model, Ignore = ignore, Rays = o.WallCheckRays, PassThrough = o.WallCheckPassThrough,
    })
end

-- Returns screenDistance, onScreen, part for a target.
function Aimbot:Measure(target, camera, origin)
    local part = self:AimPart(target)
    if not part then return nil end
    local point = camera:WorldToViewportPoint(part.Position)
    local onScreen = point.Z > 0
    local screen = Vector2.new(point.X, point.Y)
    if onScreen then
        local viewport = camera.ViewportSize
        onScreen = screen.X >= 0 and screen.Y >= 0 and screen.X <= viewport.X and screen.Y <= viewport.Y
    end
    return (screen - origin).Magnitude, onScreen, part
end

function Aimbot:FindTarget(targets, camera, origin)
    local o = self.Options
    camera = camera or workspace.CurrentCamera
    origin = origin or self:Origin()
    if not targets then
        local ok, list = pcall(o.GetTargets)
        targets = ok and list or {}
    end
    local camPos = camera.CFrame.Position
    local best, bestScore = nil, math.huge
    for _, target in ipairs(targets) do
        if self:Allowed(target) then
            local screenDist, onScreen, part = self:Measure(target, camera, origin)
            if part and onScreen and (not o.UseFOV or screenDist <= o.FOV) then
                local worldDist = (part.Position - camPos).Magnitude
                if worldDist <= o.MaxDistance and self:Visible(target, part) then
                    local score = screenDist
                    if o.Priority == "Distance" then
                        score = worldDist
                    elseif o.Priority == "Health" and target.Humanoid then
                        score = target.Humanoid.Health
                    end
                    if score < bestScore then
                        best, bestScore = target, score
                        best.ScreenDistance = screenDist
                    end
                end
            end
        end
    end
    return best
end

function Aimbot:SetTarget(target)
    local previousKey = self.Target and (self.Target.Key or self.Target.Model)
    local newKey = target and (target.Key or target.Model)
    self.Target = target
    if previousKey ~= newKey and self.Options.OnTargetChanged then
        pcall(self.Options.OnTargetChanged, target)
    end
end

function Aimbot:GetTarget()
    return self.Target
end

function Aimbot:ClearTarget()
    self:SetTarget(nil)
end

--==============================================================================
-- Frame
--==============================================================================
function Aimbot:DrawFOV(origin)
    local circle, o = self.Circle, self.Options
    if not circle then return end
    circle.Visible = o.ShowFOV and o.UseFOV
    if not circle.Visible then return end
    circle.Position = origin
    circle.Radius = o.FOV
    circle.Color = o.FOVColor
    circle.Thickness = o.FOVThickness
    circle.Filled = o.FOVFilled
    circle.NumSides = o.FOVSides
    circle.Transparency = Ren.Opacity(o.FOVTransparency)
end

function Aimbot:Step()
    local o = self.Options
    local camera = workspace.CurrentCamera
    if not camera then return end
    local origin = self:Origin()
    self:DrawFOV(origin)

    if o.Trigger then
        local ok, active = pcall(o.Trigger)
        if not ok or not active then self:SetTarget(nil) return end
    end

    if o.MouseBreak then
        local delta = Ren.Services.UserInputService:GetMouseDelta()
        if delta.Magnitude >= o.MouseBreakThreshold then self.BreakUntil = os.clock() + o.MouseBreakCooldown end
        if os.clock() < self.BreakUntil then return end
    end

    local ok, targets = pcall(o.GetTargets)
    if not ok or type(targets) ~= "table" then targets = {} end

    local current = self.Target
    if current and o.Sticky then
        local key = current.Key or current.Model
        local fresh = nil
        for _, target in ipairs(targets) do
            if (target.Key or target.Model) == key then fresh = target break end
        end
        if fresh and self:Allowed(fresh) then
            current = fresh
            local screenDist, onScreen = self:Measure(current, camera, origin)
            if not screenDist then
                current = nil
            elseif o.StickyBreakMultiplier ~= math.huge then
                if (o.StickyRequireOnScreen and not onScreen) or (o.UseFOV and screenDist > o.FOV * o.StickyBreakMultiplier) then
                    current = nil
                end
            end
            if current and o.SwitchThreshold > 0 then
                local challenger = self:FindTarget(targets, camera, origin)
                if challenger and (challenger.Key or challenger.Model) ~= key
                    and challenger.ScreenDistance < screenDist * o.SwitchThreshold then
                    current = challenger
                end
            end
        else
            current = nil
        end
    else
        current = nil
    end

    if not current then current = self:FindTarget(targets, camera, origin) end
    self:SetTarget(current)
    if current then self:AimAt(current, camera, origin) end
end

function Aimbot:AimAt(target, camera, origin)
    local o = self.Options
    camera = camera or workspace.CurrentCamera
    origin = origin or self:Origin()
    local part = self:AimPart(target)
    if not part then return end
    local position = self:AimPosition(target, part, camera)

    local point = camera:WorldToViewportPoint(position)
    local screenDist = (Vector2.new(point.X, point.Y) - origin).Magnitude
    local alpha = math.clamp(o.Smoothness, 0.001, 1)
    if o.Adaptive and o.FOV > 0 then
        alpha = math.max(alpha * math.clamp(screenDist / o.FOV, 0.3, 1.2), o.AdaptiveMin)
    end
    if o.SnapRadius > 0 and screenDist <= o.SnapRadius then alpha = 1 end

    if o.Method == "Mouse" and type(mousemoverel) == "function" then
        if point.Z > 0 then
            local mouse = Ren.MousePosition()
            mousemoverel((point.X - mouse.X) * alpha, (point.Y - mouse.Y) * alpha)
        end
        return
    end

    local camPos = camera.CFrame.Position
    local goal = CFrame.lookAt(camPos, position)
    camera.CFrame = alpha >= 1 and goal or camera.CFrame:Lerp(goal, alpha)
end

return Aimbot
