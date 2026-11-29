--[[
    Universal/Aimbot  — UNC-S v1
    Everything game-specific comes from the Profile: targets, aim part, alive/team/friend
    checks, wall check method. The module only decides WHO to aim at and HOW to move.

        local Aim = Aimbot.new({Profile = Game.Profile, Sticky = true, Prediction = 0.12})
        Aim:Controls(section, {Keybind = "X", Parts = {"Head", "Torso"}, Checks = {"Wall", "Team"}, Prediction = true})

    Movement knobs: Smoothness (0-1, 1 = instant), Adaptive (scale by distance to FOV edge),
    SnapRadius (px hard-snap zone vs recoil), Sticky + StickyBreakMultiplier, SwitchThreshold,
    MouseBreak. Activation: "Always" | "Hold" (HoldKey) — Trigger() can also activate it (mobile).
]]
local Ren = ...

local Aimbot = Ren.Module("Aimbot", {
    Version = "1.0.0",
    Defaults = {
        Profile = false,
        AliveCheck = true,
        TeamCheck = false,
        FriendCheck = false,
        WallCheck = false,
        Ignore = nil,
        Filter = nil,
        MaxDistance = 1000,

        AimParts = nil,               -- nil = profile AimParts
        GetAimPosition = nil,         -- function(target, part, camera) -> Vector3 (ballistics)

        FOV = 150,
        UseFOV = true,
        FOVOrigin = "Center",         -- "Center" | "Mouse"
        ShowFOV = true,
        StandbyFOV = false,           -- draw the circle while disabled too
        FOVColor = Color3.fromRGB(255, 255, 255),
        FOVThickness = 1,
        FOVTransparency = 0.15,

        Method = "Camera",            -- "Camera" | "Mouse"
        Smoothness = 0.25,
        Adaptive = false,
        AdaptiveMin = 0.1,
        SnapRadius = 0,
        Prediction = 0,
        PredictionDistanceScale = false,

        Sticky = false,
        StickyBreakMultiplier = 1.3,  -- math.huge = keep while valid
        StickyRequireOnScreen = true,
        SwitchThreshold = 0,

        Priority = "Crosshair",       -- "Crosshair" | "Distance" | "Health"
        Activation = "Always",        -- "Always" | "Hold"
        HoldKey = "MouseButton2",
        Trigger = nil,                -- function() -> bool (extra activation, e.g. mobile button)
        MouseBreak = false,
        MouseBreakThreshold = 9,
        MouseBreakCooldown = 0.28,

        OnTargetChanged = nil,
    },
})

function Aimbot:Init()
    self.Target, self.BreakUntil = nil, 0
    self.Maid:Give(self.Changed:Connect(function(key)
        if key == "Enabled" or key == "StandbyFOV" then self:UpdateStandby() end
    end))
    self:UpdateStandby()
end

function Aimbot:OnEnable()
    self.Circle = self.Active:Give(Ren.Draw("Circle", {Filled = false, NumSides = 64}))
    self.Active:Give(Ren.Step(function() self:Step() end, {Event = "Camera", Name = "Aimbot"}))
    self.Active:Give(function() self.Circle = nil self:SetTarget(nil) end)
end

function Aimbot:UpdateStandby()
    local wanted = self.Options.StandbyFOV and not self.Enabled and not self.Destroyed
    if wanted and not self.Standby then
        local circle = Ren.Draw("Circle", {Filled = false, NumSides = 64})
        local step = Ren.Step(function() self:DrawFOV(self:Origin(), circle) end, {Name = "AimbotStandby"})
        self.Standby = true
        self.Maid:Set("standby", function() step:Disconnect() if circle then pcall(function() circle:Remove() end) end end)
    elseif not wanted and self.Standby then
        self.Standby = nil
        self.Maid:Set("standby", nil)
    end
end

--==============================================================================
-- Targeting
--==============================================================================
function Aimbot:Origin()
    return self.Options.FOVOrigin == "Mouse" and Ren.MousePosition() or Ren.ScreenCenter()
end

function Aimbot:Checks()
    local o = self.Options
    local checks = self._checks or {}
    checks.AliveCheck, checks.TeamCheck, checks.FriendCheck, checks.Ignore, checks.Filter =
        o.AliveCheck, o.TeamCheck, o.FriendCheck, o.Ignore, o.Filter
    self._checks = checks
    return checks
end

function Aimbot:AimPart(target)
    return self.Options.Profile:AimPart(target, self.Options.AimParts)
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
        if o.PredictionDistanceScale then lead *= (position - camera.CFrame.Position).Magnitude / 1000 end
        position += target.Root.AssemblyLinearVelocity * lead
    end
    return position
end

function Aimbot:Measure(target, camera, origin)
    local part = self:AimPart(target)
    if not part then return nil end
    local point = camera:WorldToViewportPoint(part.Position)
    local screen = Vector2.new(point.X, point.Y)
    local viewport = camera.ViewportSize
    local onScreen = point.Z > 0 and screen.X >= 0 and screen.Y >= 0 and screen.X <= viewport.X and screen.Y <= viewport.Y
    return (screen - origin).Magnitude, onScreen, part
end

function Aimbot:FindTarget(targets, camera, origin)
    local o = self.Options
    local profile = o.Profile
    camera = camera or workspace.CurrentCamera
    origin = origin or self:Origin()
    targets = targets or profile:Targets()
    local checks = self:Checks()
    local camPos = camera.CFrame.Position
    local best, bestScore = nil, math.huge
    for _, target in ipairs(targets) do
        if profile:Allows(target, checks) then
            local screenDist, onScreen, part = self:Measure(target, camera, origin)
            if part and onScreen and (not o.UseFOV or screenDist <= o.FOV) then
                local worldDist = (part.Position - camPos).Magnitude
                if worldDist <= o.MaxDistance and (not o.WallCheck or profile:Visible(target, part)) then
                    local score = screenDist
                    if o.Priority == "Distance" then score = worldDist
                    elseif o.Priority == "Health" then score = (profile:Health(target)) or screenDist end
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
    local before = self.Target and (self.Target.Key or self.Target.Model)
    local after = target and (target.Key or target.Model)
    self.Target = target
    if before ~= after and self.Options.OnTargetChanged then pcall(self.Options.OnTargetChanged, target) end
end
function Aimbot:GetTarget() return self.Target end
function Aimbot:ClearTarget() self:SetTarget(nil) end

function Aimbot:IsActive()
    local o = self.Options
    local triggered = false
    if o.Trigger then
        local ok, value = pcall(o.Trigger)
        triggered = ok and value == true
    end
    if o.Activation == "Hold" then return triggered or Ren.Input.IsDown(o.HoldKey) end
    return o.Trigger == nil or triggered
end

--==============================================================================
-- Frame
--==============================================================================
function Aimbot:DrawFOV(origin, circle)
    local o = self.Options
    circle = circle or self.Circle
    if not circle then return end
    circle.Visible = o.ShowFOV and o.UseFOV
    if not circle.Visible then return end
    circle.Position, circle.Radius, circle.Color = origin, o.FOV, o.FOVColor
    circle.Thickness, circle.Transparency = o.FOVThickness, Ren.Opacity(o.FOVTransparency)
end

function Aimbot:Step()
    local o = self.Options
    local camera = workspace.CurrentCamera
    if not camera then return end
    local origin = self:Origin()
    self:DrawFOV(origin)
    if not self:IsActive() then self:SetTarget(nil) return end

    if o.MouseBreak then
        if Ren.Services.UserInputService:GetMouseDelta().Magnitude >= o.MouseBreakThreshold then
            self.BreakUntil = os.clock() + o.MouseBreakCooldown
        end
        if os.clock() < self.BreakUntil then return end
    end

    local profile = o.Profile
    local targets = profile:Targets()
    local current = self.Target
    if current and o.Sticky then
        local key = current.Key or current.Model
        local fresh
        for _, target in ipairs(targets) do
            if (target.Key or target.Model) == key then fresh = target break end
        end
        current = nil
        if fresh and profile:Allows(fresh, self:Checks()) then
            local screenDist, onScreen = self:Measure(fresh, camera, origin)
            if screenDist then
                current = fresh
                if o.StickyBreakMultiplier ~= math.huge and ((o.StickyRequireOnScreen and not onScreen)
                    or (o.UseFOV and screenDist > o.FOV * o.StickyBreakMultiplier)) then
                    current = nil
                end
                if current and o.SwitchThreshold > 0 then
                    local challenger = self:FindTarget(targets, camera, origin)
                    if challenger and (challenger.Key or challenger.Model) ~= key and challenger.ScreenDistance < screenDist * o.SwitchThreshold then
                        current = challenger
                    end
                end
            end
        end
    else
        current = nil
    end

    current = current or self:FindTarget(targets, camera, origin)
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
    if o.Adaptive and o.FOV > 0 then alpha = math.max(alpha * math.clamp(screenDist / o.FOV, 0.3, 1.2), o.AdaptiveMin) end
    if o.SnapRadius > 0 and screenDist <= o.SnapRadius then alpha = 1 end

    if o.Method == "Mouse" and type(mousemoverel) == "function" then
        if point.Z > 0 then
            local mouse = Ren.MousePosition()
            mousemoverel((point.X - mouse.X) * alpha, (point.Y - mouse.Y) * alpha)
        end
        return
    end
    local goal = CFrame.lookAt(camera.CFrame.Position, position)
    camera.CFrame = alpha >= 1 and goal or camera.CFrame:Lerp(goal, alpha)
end

--==============================================================================
-- Standard controls
--   spec = {Name = "Aimbot", Keybind, Flag, Parts = {"Head", ...}, Checks = {"Wall", "Team", "Friend"},
--           Prediction = true | {Max}, Sticky = true, Activation = true, FOV = {Min, Max}, MaxDistance = {Min, Max}}
--==============================================================================
function Aimbot:Controls(container, spec)
    spec = spec or {}
    local UI = Ren.UI
    local o = self.Options
    local base = {Flag = spec.Flag}
    local function with(t) t.Flag = spec.Flag return t end
    local controls = {}
    controls.Toggle = UI.FeatureToggle(container, self, {Name = spec.Name or "Aimbot", Description = spec.Description,
        Keybind = spec.Keybind, Flag = base.Flag})
    local group = UI.Group(container, controls.Toggle)
    controls.Group = group

    if spec.Parts then
        controls.Part = UI.Choice(group, self, "AimParts", with({Name = "Aim Part", Values = spec.Parts, Default = spec.Parts[1],
            Map = function(v) return {v, "HumanoidRootPart"} end}))
    end
    local fov = spec.FOV or {}
    controls.FOV = UI.Slider(group, self, "FOV", with({Name = "FOV Radius", Min = fov.Min or 30, Max = fov.Max or 500, Step = 5,
        Suffix = " px", Default = o.FOV}))
    controls.Smoothness = UI.Slider(group, self, "Smoothness", with({Name = "Speed", Description = "100 = instant lock",
        Min = 1, Max = 100, Suffix = "%", Default = math.floor(o.Smoothness * 100 + 0.5), Map = function(v) return v / 100 end}))
    if spec.Prediction then
        local max = type(spec.Prediction) == "table" and spec.Prediction.Max or 0.5
        controls.Prediction = UI.Slider(group, self, "Prediction", with({Name = "Prediction", Min = 0, Max = math.floor(max * 1000),
            Step = 1, Suffix = " ms", Default = math.floor(o.Prediction * 1000 + 0.5), Map = function(v) return v / 1000 end}))
    end
    for _, check in ipairs(spec.Checks or {"Wall", "Team"}) do
        local key = check .. "Check"
        controls[key] = UI.Check(group, self, key, with({Name = check .. " Check", Default = o[key]}))
    end
    if spec.Sticky ~= false then
        controls.Sticky = UI.Check(group, self, "Sticky", with({Name = "Sticky Lock", Description = "Keep the current target", Default = o.Sticky}))
    end
    if spec.Activation ~= false then
        controls.Activation = UI.Choice(group, self, "Activation", with({Name = "Activation", Values = {"Always", "Hold Right Click"},
            Default = o.Activation == "Hold" and "Hold Right Click" or "Always", Segmented = true,
            Map = function(v) return v == "Always" and "Always" or "Hold" end}))
    end
    controls.ShowFOV = UI.Check(group, self, "ShowFOV", with({Name = "Show FOV", Default = o.ShowFOV}))
    controls.FOVColor = UI.Color(group, self, "FOVColor", with({Name = "FOV Color"}))
    if spec.MaxDistance then
        controls.MaxDistance = UI.Slider(group, self, "MaxDistance", with({Name = "Max Distance", Min = spec.MaxDistance.Min or 50,
            Max = spec.MaxDistance.Max or 5000, Step = 50, Suffix = " studs", Default = math.min(o.MaxDistance, spec.MaxDistance.Max or 5000)}))
    end
    return controls
end

return Aimbot
