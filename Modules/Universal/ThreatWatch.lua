--[[
    Universal/ThreatWatch  — UNC-S v1
    "Someone is aiming at me" detector.
        Gate 1 (cheap): enemy root faces me within the ThreatDot cone
        Gate 2 (LoS):   one raycast enemy -> me, both characters excluded
    Visuals per threat (Drawing API): edge vignette toward the threat (stacks per side),
    an arrow on the FOV ring while not looking at them, a head arrow once looked at.
    Each threat has a stable color from its UserId.
]]
local Ren = ...

local ThreatWatch = Ren.Module("ThreatWatch", {
    Version = "1.0.0",
    Defaults = {
        Profile = false,          -- game profile (targets, teams)
        TeamCheck = true,         -- teammates never count as threats
        Filter = nil,             -- function(target) -> bool
        ThreatDot = 0.85,
        LookRadius = 100,         -- px from screen center that counts as "looking at"
        ExpireTime = 2.5,
        MaxNewPerFrame = 2,
        Arrows = true,
        RingRadius = 120,         -- px, radius used for the direction arrow
        GetRingRadius = nil,      -- function() -> number (e.g. follow the aimbot FOV)
        Colors = {
            Color3.fromRGB(255, 50, 50), Color3.fromRGB(255, 160, 0), Color3.fromRGB(220, 50, 255),
            Color3.fromRGB(50, 220, 255), Color3.fromRGB(255, 230, 50),
        },
    },
})

local PI = math.pi
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

function ThreatWatch:Init()
    self.Threats = {}
end

local function quadrant(angle)
    local a = math.abs(angle)
    if a > PI * 0.75 then return "left" end
    if a < PI * 0.25 then return "right" end
    return angle < 0 and "top" or "bottom"
end

local function newThreat(target, color)
    local threat = {Target = target, Color = color, Timer = 0, Aiming = false, LookTimer = 0, Vignette = {}, Ring = {}, Head = {}}
    for i = 1, 3 do
        threat.Vignette[i] = Ren.Draw("Square", {Filled = true, Color = color})
        threat.Ring[i] = Ren.Draw("Line", {Thickness = 2, Color = color})
        threat.Head[i] = Ren.Draw("Line", {Thickness = 2, Color = color})
    end
    return threat
end

local function each(list, fn) for _, o in ipairs(list) do if o then fn(o) end end end
local function hideList(list) each(list, function(o) o.Visible = false end) end
local function destroyThreat(t)
    for _, list in ipairs({t.Vignette, t.Ring, t.Head}) do each(list, function(o) pcall(function() o:Remove() end) end) end
end

local function triangle(lines, tip, left, right, color)
    if not lines[1] then return end
    lines[1].From, lines[1].To = tip, left
    lines[2].From, lines[2].To = tip, right
    lines[3].From, lines[3].To = left, right
    each(lines, function(l) l.Color = color l.Visible = true end)
end

function ThreatWatch:AimingAtMe(target, myCharacter, myRoot)
    local root = target.Root
    if not root or not myRoot then return false end
    local toMe = myRoot.Position - root.Position
    if toMe.Magnitude < 0.1 then return false end
    if root.CFrame.LookVector:Dot(toMe.Unit) < self.Options.ThreatDot then return false end
    rayParams.FilterDescendantsInstances = {target.Model, myCharacter}
    return workspace:Raycast(root.Position, toMe, rayParams) == nil
end

function ThreatWatch:OnEnable()
    self.Active:Give(Ren.Step(function(dt) self:Step(dt) end, {Event = "Heartbeat", Name = "ThreatWatch"}))
    self.Active:Give(function()
        for key, threat in pairs(self.Threats) do destroyThreat(threat) self.Threats[key] = nil end
    end)
end

function ThreatWatch:Step(dt)
    local o = self.Options
    local camera = workspace.CurrentCamera
    local myCharacter = Ren.LocalCharacter()
    local myRoot = Ren.LocalRoot()
    if not camera or not myCharacter or not myRoot then return end

    local profile = o.Profile
    local targets = profile:Targets()
    local checks = {AliveCheck = true, TeamCheck = o.TeamCheck, Filter = o.Filter}
    local perSide = {left = 0, right = 0, top = 0, bottom = 0}
    local created = 0

    local function angleTo(target)
        local dir = target.Root.Position - myRoot.Position
        return math.atan2(-dir:Dot(camera.CFrame.UpVector), dir:Dot(camera.CFrame.RightVector))
    end

    for _, target in ipairs(targets) do
        if profile:Allows(target, checks) and self:AimingAtMe(target, myCharacter, myRoot) then
            local key = target.Key or target.Model
            local threat = self.Threats[key]
            if not threat and created < o.MaxNewPerFrame then
                local id = target.Player and target.Player.UserId or #o.Colors
                threat = newThreat(target, o.Colors[(id % #o.Colors) + 1])
                self.Threats[key] = threat
                created += 1
            end
            if threat then
                threat.Target = target
                threat.Aiming = true
                threat.Timer = o.ExpireTime
                local side = quadrant(angleTo(target))
                perSide[side] += 1
            end
        end
    end

    local viewport = camera.ViewportSize
    local center = Vector2.new(viewport.X * 0.5, viewport.Y * 0.5)
    local ring = o.GetRingRadius and o.GetRingRadius() or o.RingRadius

    for key, t in pairs(self.Threats) do
        if not t.Aiming then t.Timer -= dt end
        t.Aiming = false
        local target = t.Target
        if t.Timer <= 0 or not target.Root or not target.Root.Parent then
            destroyThreat(t)
            self.Threats[key] = nil
        else
            local head = target.Model:FindFirstChild("Head") or target.Root
            local screen, onScreen = Ren.WorldToScreen(head.Position)
            local looking = onScreen and (screen - center).Magnitude < o.LookRadius
            if looking then
                t.LookTimer += dt
                hideList(t.Vignette) hideList(t.Ring)
                if o.Arrows then
                    local tipScreen, tipOn = Ren.WorldToScreen(head.Position + Vector3.new(0, 2.2, 0))
                    if tipOn then
                        triangle(t.Head, Vector2.new(tipScreen.X, tipScreen.Y - 3),
                            Vector2.new(tipScreen.X - 10, tipScreen.Y - 19), Vector2.new(tipScreen.X + 10, tipScreen.Y - 19), t.Color)
                    else hideList(t.Head) end
                else hideList(t.Head) end
                if t.LookTimer >= 2 then t.Timer = math.min(t.Timer, 0.4) end
            else
                t.LookTimer = 0
                hideList(t.Head)
                local angle = angleTo(target)
                local side = quadrant(angle)
                local intensity = math.clamp(math.max(perSide[side], 1), 1, 4)
                local transparency = {0.22, 0.48, 0.74}
                for i, square in ipairs(t.Vignette) do
                    if square then
                        local thickness = 80 * (4 - i) / 3
                        if side == "left" then square.Size, square.Position = Vector2.new(thickness, viewport.Y), Vector2.zero
                        elseif side == "right" then square.Size, square.Position = Vector2.new(thickness, viewport.Y), Vector2.new(viewport.X - thickness, 0)
                        elseif side == "top" then square.Size, square.Position = Vector2.new(viewport.X, thickness), Vector2.zero
                        else square.Size, square.Position = Vector2.new(viewport.X, thickness), Vector2.new(0, viewport.Y - thickness) end
                        square.Transparency = math.clamp(transparency[i] / intensity, 0.05, 0.9)
                        square.Color = t.Color
                        square.Visible = true
                    end
                end
                if o.Arrows then
                    local tip = center + Vector2.new(math.cos(angle), math.sin(angle)) * ring
                    local inward = math.atan2(center.Y - tip.Y, center.X - tip.X)
                    local spread = math.rad(36)
                    triangle(t.Ring, tip,
                        tip + Vector2.new(math.cos(inward + spread), math.sin(inward + spread)) * 11,
                        tip + Vector2.new(math.cos(inward - spread), math.sin(inward - spread)) * 11, t.Color)
                else hideList(t.Ring) end
            end
        end
    end
end

-- Standard controls.  spec = {Name, Keybind, Flag}
function ThreatWatch:Controls(container, spec)
    spec = spec or {}
    local UI = Ren.UI
    local controls = {Toggle = UI.FeatureToggle(container, self, {Name = spec.Name or "Threat Watch", Keybind = spec.Keybind, Flag = spec.Flag,
        Description = "Warns you when an enemy is aiming at you"})}
    local group = UI.Group(container, controls.Toggle)
    controls.Angle = UI.Slider(group, self, "ThreatDot", {Name = "Detection Cone", Description = "Higher = only direct aim counts",
        Min = 50, Max = 99, Default = math.floor(self.Options.ThreatDot * 100), Suffix = "%", Map = function(v) return v / 100 end, Flag = spec.Flag})
    controls.Duration = UI.Slider(group, self, "ExpireTime", {Name = "Warning Time", Min = 1, Max = 6, Default = self.Options.ExpireTime,
        Suffix = " s", Flag = spec.Flag})
    controls.Arrows = UI.Check(group, self, "Arrows", {Name = "Arrows", Default = self.Options.Arrows, Flag = spec.Flag})
    controls.LookRadius = UI.Slider(group, self, "LookRadius", {Name = "Look Radius", Min = 30, Max = 200, Default = self.Options.LookRadius,
        Suffix = " px", Flag = spec.Flag})
    return controls
end

return ThreatWatch
