--[[
    Universal/ESP  — UNC-S v1
    Modes (each is a boolean option, mix freely):
        Box, Name, Distance, Health (text), HealthBar, Tracer, Highlight, Billboard
    Shortcut: ESP.new({Modes = {"Box", "Name", "Highlight"}})

    Target source: GetTargets() -> {Target}   (default: every other player)
    Per-target hooks: Filter, GetColor, GetName, GetInfo, GetHealth, GetBoxColor ...
    Transparency options use Roblox semantics (0 = opaque).
]]
local Ren = ...

local ESP = Ren.Module("ESP", {
    Version = "1.0.0",
    Defaults = {
        -- Source / filtering
        GetTargets = nil,          -- function() -> {Target}; default Ren.Targets.Players()
        Filter = nil,              -- function(target) -> bool (false hides)
        TeamCheck = false,         -- hide teammates
        MaxDistance = 2000,        -- studs
        DistanceFrom = "Camera",   -- "Camera" | "Character"
        RefreshRate = 0,           -- seconds between updates (0 = every frame)

        -- Colors
        Color = Color3.fromRGB(255, 255, 255),
        UseTeamColor = false,
        GetColor = nil,            -- function(target) -> Color3

        -- Box
        Box = true,
        BoxStyle = "Full",         -- "Full" | "Corner"
        BoxSizing = "Dynamic",     -- "Dynamic" | "Bounds" | "Fixed" (distance scaled) | "Static" (StaticSize px)
        StaticSize = Vector2.new(100, 100),
        BoxScale = 1,
        BoxThickness = 1,
        BoxTransparency = 0,
        BoxOutline = false,
        BoxFilled = false,
        BoxFillTransparency = 0.85,
        BoxColor = nil,
        CornerLength = 0.22,       -- fraction of box size (Corner style)
        FixedScale = 1800, FixedMin = 25, FixedMax = 250, FixedAspect = 0.65,

        -- Text
        Name = true,
        NameColor = nil,
        GetName = nil,             -- function(target) -> string
        GetInfo = nil,             -- function(target) -> string | nil (extra line)
        InfoColor = nil,
        InfoPosition = "Top",      -- "Top" | "Bottom"
        InfoSize = nil,            -- nil = TextSize
        Distance = true,
        DistanceColor = nil,
        DistanceFormat = "%d studs",
        TextSize = 13,
        TextFont = 2,
        TextOutline = true,
        TextLayout = "Split",      -- "Split" (name top / distance bottom) | "Stack" (all on top)

        -- Health
        GetHealth = nil,           -- function(target) -> health, maxHealth
        Health = false,            -- text
        HealthFormat = "{hp}/{max} HP", -- tokens {hp} {max} {pct}
        HealthTextColor = nil,     -- nil = health colored
        HealthColorMode = "Gradient", -- "Gradient" | "Tiered" (4 steps) | "Simple" (green/yellow/red)
        GetEmphasis = nil,         -- function(target) -> Color3 | nil: extra outer frame (blacklist, marked...)
        HealthTextPosition = "Top",-- "Top" | "Bar"
        HealthBar = false,
        HealthBarSide = "Left",    -- "Left" | "Bottom"
        HealthBarWidth = 3,
        HealthBarColor = nil,      -- nil = health colored

        -- Tracer
        Tracer = false,
        TracerOrigin = "Bottom",   -- "Bottom" | "Center" | "Top" | "Mouse"
        TracerThickness = 1,
        TracerTransparency = 0,
        TracerColor = nil,

        -- Highlight (Roblox renders at most 31 Highlights at once)
        Highlight = false,
        HighlightFillColor = nil,
        HighlightOutlineColor = nil,
        HighlightFillTransparency = 0.5,
        HighlightOutlineTransparency = 0,
        HighlightAlwaysOnTop = true,

        -- Billboard (GUI name tag)
        Billboard = false,
        BillboardStyle = "Text",   -- "Text" (name + distance) | "Card" (name, health bar, hp, distance)
        BillboardOffset = Vector3.new(0, 2.5, 0),
        BillboardTextSize = 14,
        BillboardShowDistance = true,
        BillboardShowHealth = true,
        BillboardBackgroundTransparency = 0.8,
    },
})

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local MODE_KEYS = {"Box", "Name", "Distance", "Health", "HealthBar", "Tracer", "Highlight", "Billboard"}

--==============================================================================
-- Entries (one per target key) with lazily created drawings
--==============================================================================
local function newEntry()
    return {Drawings = {}, Corners = nil, Highlight = nil, Billboard = nil, Seen = 0}
end

local function drawing(entry, name, class, props)
    local object = entry.Drawings[name]
    if object == nil then
        object = Ren.Draw(class, props) or false
        entry.Drawings[name] = object
    end
    return object or nil
end

local function hide(object)
    if object then object.Visible = false end
end

local function hideEntry(entry)
    for _, object in pairs(entry.Drawings) do hide(object) end
    if entry.Corners then for _, line in ipairs(entry.Corners) do line.Visible = false end end
    if entry.Highlight then entry.Highlight.Enabled = false end
    if entry.Billboard then entry.Billboard.Enabled = false end
end

local function destroyEntry(entry)
    for _, object in pairs(entry.Drawings) do if object then pcall(function() object:Remove() end) end end
    if entry.Corners then for _, line in ipairs(entry.Corners) do pcall(function() line:Remove() end) end end
    if entry.Highlight then pcall(function() entry.Highlight:Destroy() end) end
    if entry.Billboard then pcall(function() entry.Billboard:Destroy() end) end
    table.clear(entry.Drawings)
    entry.Corners, entry.Highlight, entry.Billboard = nil, nil, nil
end

--==============================================================================
-- Lifecycle
--==============================================================================
function ESP:Init()
    self.Entries = {}
    self.Count = 0
    if type(self.Options.Modes) == "table" then
        local wanted = Ren.Set(self.Options.Modes)
        for _, key in ipairs(MODE_KEYS) do self.Options[key] = wanted[key] == true end
        self.Options.Modes = nil
    end
    if not self.Options.GetTargets then self.Options.GetTargets = Ren.Targets.Players() end
end

function ESP:OnEnable()
    self._step = self.Active:Give(Ren.Step(function() self:Update() end, {
        Name = "ESP", Rate = self.Options.RefreshRate,
    }))
    self.Active:Give(function() self:Clear() end)
end

function ESP:OnSet(key, value)
    if key == "RefreshRate" and self._step then self._step:SetRate(value) end
    if key == "Highlight" and not value then
        for _, entry in pairs(self.Entries) do
            if entry.Highlight then entry.Highlight:Destroy() entry.Highlight = nil end
        end
    elseif key == "Billboard" and not value then
        for _, entry in pairs(self.Entries) do
            if entry.Billboard then entry.Billboard:Destroy() entry.Billboard = nil end
        end
    elseif key == "BoxStyle" or key == "TextFont" then
        self:Clear() -- rebuild drawings with the new style
    end
end

function ESP:Clear()
    for key, entry in pairs(self.Entries) do
        destroyEntry(entry)
        self.Entries[key] = nil
    end
    self.Count = 0
end

function ESP:GetCount()
    return self.Count
end

--==============================================================================
-- Helpers
--==============================================================================
local function resolveColor(self, target)
    local o = self.Options
    if o.GetColor then
        local ok, color = pcall(o.GetColor, target)
        if ok and typeof(color) == "Color3" then return color end
    end
    if o.UseTeamColor and target.Player and target.Player.Team then
        return target.Player.TeamColor.Color
    end
    return o.Color or WHITE
end

local function healthOf(self, target)
    if self.Options.GetHealth then
        local ok, hp, max = pcall(self.Options.GetHealth, target)
        if ok and hp then return hp, max or 100 end
    end
    local humanoid = target.Humanoid
    if humanoid and humanoid.Parent then return humanoid.Health, humanoid.MaxHealth end
    return nil
end

local function healthColor(self, ratio)
    local mode = self.Options.HealthColorMode
    if mode == "Tiered" then return Ren.TieredHealthColor(ratio * 100) end
    if mode == "Simple" then
        return ratio > 0.6 and Color3.new(0, 1, 0) or ratio > 0.3 and Color3.new(1, 1, 0) or Color3.new(1, 0, 0)
    end
    return Ren.HealthColor(ratio)
end

local function formatHealth(format, hp, max)
    local pct = max > 0 and math.floor(hp / max * 100 + 0.5) or 0
    return (format:gsub("{hp}", tostring(math.floor(hp + 0.5)))
        :gsub("{max}", tostring(math.floor(max + 0.5)))
        :gsub("{pct}", tostring(pct)))
end

-- Screen box (x, y, w, h) or nil when off screen.
local BODY_SKIP = {HumanoidRootPart = true}
local function computeBox(self, target, camera)
    local o = self.Options
    local root = target.Root
    local model = target.Model
    if o.BoxSizing == "Static" then
        local screen, onScreen = Ren.WorldToScreen(root.Position)
        if not onScreen then return nil end
        local w, h = o.StaticSize.X * o.BoxScale, o.StaticSize.Y * o.BoxScale
        return screen.X - w * 0.5, screen.Y - h * 0.5, w, h
    end

    if o.BoxSizing == "Fixed" then
        local screen, onScreen = Ren.WorldToScreen(root.Position)
        if not onScreen then return nil end
        local dist = (camera.CFrame.Position - root.Position).Magnitude
        local h = math.clamp(o.FixedScale / math.max(dist, 1), o.FixedMin, o.FixedMax) * o.BoxScale
        local w = h * o.FixedAspect
        return screen.X - w * 0.5, screen.Y - h * 0.5, w, h
    end

    if o.BoxSizing == "Bounds" and model:IsA("Model") then
        local rootCF = root.CFrame
        local minV, maxV = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
        local any = false
        for _, part in ipairs(model:GetChildren()) do
            if part:IsA("BasePart") and not BODY_SKIP[part.Name] then
                local rel = rootCF:ToObjectSpace(part.CFrame)
                local half = part.Size * 0.5
                local r = rel.Rotation
                local ext = Vector3.new(
                    math.abs(r.XVector.X) * half.X + math.abs(r.YVector.X) * half.Y + math.abs(r.ZVector.X) * half.Z,
                    math.abs(r.XVector.Y) * half.X + math.abs(r.YVector.Y) * half.Y + math.abs(r.ZVector.Y) * half.Z,
                    math.abs(r.XVector.Z) * half.X + math.abs(r.YVector.Z) * half.Y + math.abs(r.ZVector.Z) * half.Z)
                minV = minV:Min(rel.Position - ext)
                maxV = maxV:Max(rel.Position + ext)
                any = true
            end
        end
        if any then
            local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
            local visible = false
            for i = 0, 7 do
                local corner = Vector3.new(
                    (i % 2 == 0) and minV.X or maxV.X,
                    (math.floor(i / 2) % 2 == 0) and minV.Y or maxV.Y,
                    (i < 4) and minV.Z or maxV.Z)
                local point = camera:WorldToViewportPoint(rootCF * corner)
                if point.Z > 0 then
                    visible = true
                    if point.X < x0 then x0 = point.X end
                    if point.X > x1 then x1 = point.X end
                    if point.Y < y0 then y0 = point.Y end
                    if point.Y > y1 then y1 = point.Y end
                end
            end
            if not visible then return nil end
            local w, h = (x1 - x0) * o.BoxScale, (y1 - y0) * o.BoxScale
            local cx, cy = (x0 + x1) * 0.5, (y0 + y1) * 0.5
            return cx - w * 0.5, cy - h * 0.5, w, h
        end
    end

    -- Dynamic: head top to feet, works for R6/R15 and most custom rigs
    local _, onScreen = Ren.WorldToScreen(root.Position)
    if not onScreen then return nil end
    local head = model:FindFirstChild("Head")
    local topWorld = (head and head:IsA("BasePart")) and (head.Position + Vector3.new(0, head.Size.Y * 0.5 + 0.2, 0))
        or (root.Position + Vector3.new(0, 2.5, 0))
    local top = camera:WorldToViewportPoint(topWorld)
    local bottom = camera:WorldToViewportPoint(root.Position - Vector3.new(0, 3, 0))
    local h = math.abs(bottom.Y - top.Y) * o.BoxScale
    local w = h * 0.55
    local cx = (top.X + bottom.X) * 0.5
    local cy = (top.Y + bottom.Y) * 0.5
    return cx - w * 0.5, cy - h * 0.5, w, h
end

local function drawCorners(self, entry, x, y, w, h, color, opacity)
    local o = self.Options
    if not entry.Corners then
        entry.Corners = {}
        for i = 1, 8 do entry.Corners[i] = Ren.Draw("Line", {Thickness = o.BoxThickness}) end
    end
    local c = entry.Corners
    if not c[1] then return end
    local lx, ly = w * o.CornerLength, h * o.CornerLength
    local pts = {
        {Vector2.new(x, y), Vector2.new(x + lx, y)}, {Vector2.new(x, y), Vector2.new(x, y + ly)},
        {Vector2.new(x + w, y), Vector2.new(x + w - lx, y)}, {Vector2.new(x + w, y), Vector2.new(x + w, y + ly)},
        {Vector2.new(x, y + h), Vector2.new(x + lx, y + h)}, {Vector2.new(x, y + h), Vector2.new(x, y + h - ly)},
        {Vector2.new(x + w, y + h), Vector2.new(x + w - lx, y + h)}, {Vector2.new(x + w, y + h), Vector2.new(x + w, y + h - ly)},
    }
    for i = 1, 8 do
        local line = c[i]
        line.From, line.To = pts[i][1], pts[i][2]
        line.Color = color
        line.Thickness = o.BoxThickness
        line.Transparency = opacity
        line.Visible = true
    end
end

local function hideCorners(entry)
    if entry.Corners then for _, line in ipairs(entry.Corners) do line.Visible = false end end
end

local function text(entry, name, o)
    return drawing(entry, name, "Text", {
        Center = true, Outline = o.TextOutline, OutlineColor = BLACK, Font = o.TextFont, Size = o.TextSize,
    })
end

local function placeText(object, value, color, size, position, o)
    object.Text = value
    object.Color = color
    object.Size = size
    object.Outline = o.TextOutline
    object.Position = position
    object.Visible = true
end

--==============================================================================
-- Highlight / Billboard
--==============================================================================
local function updateHighlight(self, entry, target, color)
    local o = self.Options
    local highlight = entry.Highlight
    if not highlight or highlight.Parent == nil then
        highlight = Instance.new("Highlight")
        highlight.Name = "RenESP"
        highlight.Parent = Ren.AdornFolder()
        entry.Highlight = highlight
    end
    if highlight.Adornee ~= target.Model then highlight.Adornee = target.Model end
    highlight.FillColor = o.HighlightFillColor or color
    highlight.OutlineColor = o.HighlightOutlineColor or color
    highlight.FillTransparency = o.HighlightFillTransparency
    highlight.OutlineTransparency = o.HighlightOutlineTransparency
    highlight.DepthMode = o.HighlightAlwaysOnTop and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
    highlight.Enabled = true
end

local function label(parent, name, size, position, font, textSize)
    return Ren.Instance("TextLabel", {
        Name = name, BackgroundTransparency = 1, Size = size, Position = position, Font = font,
        TextScaled = textSize == nil, TextSize = textSize or 14, TextColor3 = WHITE,
        TextStrokeTransparency = 0.3, TextStrokeColor3 = BLACK,
    }, parent)
end

local function buildBillboard(o)
    local gui = Ren.Instance("BillboardGui", {Name = "RenESPTag", AlwaysOnTop = true, LightInfluence = 0})
    if o.BillboardStyle == "Card" then
        gui.Size = UDim2.fromOffset(100, 80)
        local frame = Ren.Instance("Frame", {
            Name = "Card", Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK,
            BackgroundTransparency = o.BillboardBackgroundTransparency, BorderSizePixel = 0,
        }, gui)
        Ren.Instance("UICorner", {CornerRadius = UDim.new(0, 4)}, frame)
        label(frame, "Label", UDim2.fromScale(1, 0.4), UDim2.new(), Enum.Font.GothamBold)
        local barBG = Ren.Instance("Frame", {
            Name = "BarBG", Size = UDim2.fromScale(0.9, 0.15), Position = UDim2.fromScale(0.05, 0.45),
            BackgroundColor3 = Color3.fromRGB(50, 50, 50), BorderSizePixel = 0,
        }, frame)
        Ren.Instance("UICorner", {CornerRadius = UDim.new(0, 2)}, barBG)
        local bar = Ren.Instance("Frame", {Name = "Bar", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0}, barBG)
        Ren.Instance("UICorner", {CornerRadius = UDim.new(0, 2)}, bar)
        label(frame, "Health", UDim2.fromScale(1, 0.25), UDim2.fromScale(0, 0.65), Enum.Font.Gotham)
        label(frame, "Distance", UDim2.fromScale(1, 0.25), UDim2.fromScale(0, 0.9), Enum.Font.Gotham).TextColor3 = Color3.fromRGB(200, 200, 200)
    else
        gui.Size = UDim2.fromOffset(200, 40)
        label(gui, "Label", UDim2.fromScale(1, 1), UDim2.new(), Enum.Font.GothamBold, o.BillboardTextSize)
    end
    gui.Parent = Ren.AdornFolder()
    return gui
end

local function updateBillboard(self, entry, target, color, text, distance)
    local o = self.Options
    local gui = entry.Billboard
    if not gui or gui.Parent == nil or entry.BillboardStyle ~= o.BillboardStyle then
        if gui then gui:Destroy() end
        gui = buildBillboard(o)
        entry.Billboard = gui
        entry.BillboardStyle = o.BillboardStyle
    end
    local adornee = (o.BillboardStyle == "Card" and target.Model:FindFirstChild("Head")) or target.Root
    if gui.Adornee ~= adornee then gui.Adornee = adornee end
    gui.StudsOffsetWorldSpace = o.BillboardOffset
    local distanceText = o.DistanceFormat:format(math.floor(distance + 0.5))

    if o.BillboardStyle == "Card" then
        local card = gui.Card
        card.Label.Text = text
        card.Label.TextColor3 = o.NameColor or WHITE
        local hp, max = healthOf(self, target)
        local showHealth = o.BillboardShowHealth and hp ~= nil
        card.BarBG.Visible, card.Health.Visible = showHealth, showHealth
        if showHealth then
            local ratio = math.clamp(hp / math.max(max, 1), 0, 1)
            local hpColor = ratio > 0.6 and Color3.fromRGB(0, 255, 0) or ratio > 0.3 and Color3.fromRGB(255, 255, 0) or Color3.fromRGB(255, 0, 0)
            card.BarBG.Bar.Size = UDim2.fromScale(ratio, 1)
            card.BarBG.Bar.BackgroundColor3 = hpColor
            card.Health.Text = math.floor(hp) .. "/" .. math.floor(max)
            card.Health.TextColor3 = hpColor
        end
        card.Distance.Text = o.BillboardShowDistance and distanceText or ""
    else
        local labelObj = gui.Label
        labelObj.TextSize = o.BillboardTextSize
        labelObj.TextColor3 = color
        labelObj.Text = o.BillboardShowDistance and (text .. "\n" .. distanceText) or text
    end
    gui.Enabled = true
end

--==============================================================================
-- Update (one pass per step for every target)
--==============================================================================
function ESP:Update()
    local o = self.Options
    local camera = workspace.CurrentCamera
    if not camera then return end
    local now = os.clock()
    local origin
    if o.DistanceFrom == "Character" then
        local root = Ren.LocalRoot()
        origin = root and root.Position
    end
    origin = origin or camera.CFrame.Position

    local ok, targets = pcall(o.GetTargets)
    if not ok or type(targets) ~= "table" then targets = {} end

    local seen = {}
    local count = 0
    local viewport = camera.ViewportSize
    local localPlayer = Ren.LocalPlayer

    for _, target in ipairs(targets) do
        local key = target.Key or target.Model
        local root = target.Root
        if key and root and root.Parent and not seen[key] then
            local allowed = true
            if o.TeamCheck and target.Player and Ren.SameTeam(target.Player, localPlayer) then allowed = false end
            if allowed and o.Filter then
                local fok, result = pcall(o.Filter, target)
                allowed = fok and result ~= false
            end
            local distance = (root.Position - origin).Magnitude
            if allowed and distance <= o.MaxDistance then
                seen[key] = true
                count += 1
                local entry = self.Entries[key]
                if not entry then entry = newEntry() self.Entries[key] = entry end
                entry.Seen = now
                self:Render(entry, target, camera, viewport, distance)
            end
        end
    end
    self.Count = count

    for key, entry in pairs(self.Entries) do
        if not seen[key] then
            local model = typeof(key) == "Instance" and key or nil
            if now - entry.Seen > 3 or (model and model.Parent == nil) then
                destroyEntry(entry)
                self.Entries[key] = nil
            else
                hideEntry(entry)
            end
        end
    end
end

function ESP:Render(entry, target, camera, viewport, distance)
    local o = self.Options
    local color = resolveColor(self, target)

    -- Highlight works off screen too
    if o.Highlight then updateHighlight(self, entry, target, color)
    elseif entry.Highlight then entry.Highlight.Enabled = false end

    local label = target.Name
    if o.GetName then
        local ok, value = pcall(o.GetName, target)
        if ok and value then label = tostring(value) end
    end

    if o.Billboard then updateBillboard(self, entry, target, color, label, distance)
    elseif entry.Billboard then entry.Billboard.Enabled = false end

    local x, y, w, h = computeBox(self, target, camera)
    local d = entry.Drawings
    if not x then
        for _, object in pairs(d) do hide(object) end
        hideCorners(entry)
        return
    end

    -- Box
    local boxColor = o.BoxColor or color
    local boxOpacity = Ren.Opacity(o.BoxTransparency)
    if o.Box then
        if o.BoxFilled then
            local fill = drawing(entry, "BoxFill", "Square", {Filled = true, Thickness = 1})
            if fill then
                fill.Position, fill.Size = Vector2.new(x, y), Vector2.new(w, h)
                fill.Color, fill.Transparency, fill.Visible = boxColor, Ren.Opacity(o.BoxFillTransparency), true
            end
        else hide(d.BoxFill) end
        if o.BoxStyle == "Corner" then
            hide(d.Box) hide(d.BoxOutline)
            drawCorners(self, entry, x, y, w, h, boxColor, boxOpacity)
        else
            hideCorners(entry)
            if o.BoxOutline then
                local outline = drawing(entry, "BoxOutline", "Square", {Filled = false, Color = BLACK})
                if outline then
                    outline.Position, outline.Size = Vector2.new(x, y), Vector2.new(w, h)
                    outline.Thickness, outline.Transparency, outline.Visible = o.BoxThickness + 2, boxOpacity, true
                end
            else hide(d.BoxOutline) end
            local box = drawing(entry, "Box", "Square", {Filled = false})
            if box then
                box.Position, box.Size = Vector2.new(x, y), Vector2.new(w, h)
                box.Color, box.Thickness, box.Transparency, box.Visible = boxColor, o.BoxThickness, boxOpacity, true
            end
        end
    else
        hide(d.Box) hide(d.BoxOutline) hide(d.BoxFill) hideCorners(entry)
    end

    local emphasis = nil
    if o.GetEmphasis then
        local ok, value = pcall(o.GetEmphasis, target)
        if ok and typeof(value) == "Color3" then emphasis = value end
    end
    if emphasis then
        local frame = drawing(entry, "Emphasis", "Square", {Filled = false, Thickness = 4})
        if frame then
            frame.Position, frame.Size = Vector2.new(x - 4, y - 4), Vector2.new(w + 8, h + 8)
            frame.Color, frame.Visible = emphasis, true
        end
    else hide(d.Emphasis) end

    -- Health
    local hp, maxHp = nil, nil
    if o.Health or o.HealthBar then hp, maxHp = healthOf(self, target) end
    local ratio = hp and math.clamp(hp / math.max(maxHp, 1), 0, 1) or 0
    local hpColor = hp and healthColor(self, ratio) or WHITE

    if o.HealthBar and hp then
        local bg = drawing(entry, "HealthBarBG", "Square", {Filled = true, Color = Color3.fromRGB(15, 15, 15)})
        local fill = drawing(entry, "HealthBar", "Square", {Filled = true})
        if bg and fill then
            local bw = o.HealthBarWidth
            if o.HealthBarSide == "Bottom" then
                bg.Position, bg.Size = Vector2.new(x, y + h + 2), Vector2.new(w, bw)
                fill.Position, fill.Size = Vector2.new(x, y + h + 2), Vector2.new(w * ratio, bw)
            else
                local bx = x - bw - 3
                local fh = math.max(h * ratio, 1)
                bg.Position, bg.Size = Vector2.new(bx, y), Vector2.new(bw, h)
                fill.Position, fill.Size = Vector2.new(bx, y + h - fh), Vector2.new(bw, fh)
            end
            fill.Color = o.HealthBarColor or hpColor
            bg.Visible, fill.Visible = true, true
        end
    else
        hide(d.HealthBarBG) hide(d.HealthBar)
    end

    -- Text lines
    local size = o.TextSize
    local gap = size + 2
    local cx = x + w * 0.5
    local topY = y - gap
    local bottomY = y + h + ((o.HealthBar and o.HealthBarSide == "Bottom") and (o.HealthBarWidth + 4) or 2)
    local stack = o.TextLayout == "Stack"

    if o.Name then
        placeText(text(entry, "Name", o), label, o.NameColor or color, size, Vector2.new(cx, topY), o)
        topY -= gap
    else hide(d.Name) end

    if o.Health and hp then
        local value = formatHealth(o.HealthFormat, hp, maxHp)
        local object = text(entry, "Health", o)
        if o.HealthTextPosition == "Bar" and o.HealthBar and o.HealthBarSide ~= "Bottom" then
            object.Center = false
            placeText(object, value, o.HealthTextColor or Color3.fromRGB(220, 220, 220), math.max(size - 2, 9),
                Vector2.new(x - o.HealthBarWidth - 4 - #value * (size - 2) * 0.5, y + h * 0.5 - size * 0.5), o)
        else
            object.Center = true
            placeText(object, value, o.HealthTextColor or hpColor, size, Vector2.new(cx, topY), o)
            topY -= gap
        end
    else hide(d.Health) end

    local infoText = nil
    if o.GetInfo then
        local ok, info = pcall(o.GetInfo, target)
        if ok and info and info ~= "" then infoText = tostring(info) end
    end
    local infoBottom = o.InfoPosition == "Bottom" and not stack
    if infoText and not infoBottom then
        placeText(text(entry, "Info", o), infoText, o.InfoColor or color, o.InfoSize or size, Vector2.new(cx, topY), o)
        topY -= gap
    elseif not infoText then hide(d.Info) end

    if o.Distance then
        local position = stack and Vector2.new(cx, topY) or Vector2.new(cx, bottomY)
        placeText(text(entry, "Distance", o), o.DistanceFormat:format(math.floor(distance + 0.5)), o.DistanceColor or color, size, position, o)
        if not stack then bottomY += gap end
    else hide(d.Distance) end

    if infoText and infoBottom then
        placeText(text(entry, "Info", o), infoText, o.InfoColor or color, o.InfoSize or size, Vector2.new(cx, bottomY), o)
    end

    -- Tracer
    if o.Tracer then
        local line = drawing(entry, "Tracer", "Line", {})
        if line then
            local from
            if o.TracerOrigin == "Center" then from = Vector2.new(viewport.X * 0.5, viewport.Y * 0.5)
            elseif o.TracerOrigin == "Top" then from = Vector2.new(viewport.X * 0.5, 0)
            elseif o.TracerOrigin == "Mouse" then from = Ren.MousePosition()
            else from = Vector2.new(viewport.X * 0.5, viewport.Y) end
            line.From = from
            line.To = Vector2.new(cx, y + h)
            line.Color = o.TracerColor or color
            line.Thickness = o.TracerThickness
            line.Transparency = Ren.Opacity(o.TracerTransparency)
            line.Visible = true
        end
    else hide(d.Tracer) end
end

return ESP
