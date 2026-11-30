--[[
    Universal/ESP  — UNC-S v1
    One house style for every script. Scripts only choose WHICH parts exist (Modes) and feed
    game data through a Profile (targets, colors, names, info line, health, teams...).

    Modes: Box, Name, Info, Distance, Health, HealthBar, Tracer, Highlight, Billboard

        local PlayerESP = ESP.new({Profile = Game.Profile, Modes = {"Box", "Name", "Distance", "Highlight"}, Off = {"Highlight"}})
        PlayerESP:Controls(section, {Modes = {"Box", "Name", "Distance", "Highlight"}, Keybind = "F2", Checks = {"Team"}})

    Characters get a head-to-feet box; anything else (items, vaults, NPC props) gets its bounding box.
]]
local Ren = ...

local ESP = Ren.Module("ESP", {
    Version = "1.0.0",
    Defaults = {
        Profile = false,
        AliveCheck = true,
        TeamCheck = false,
        FriendCheck = false,
        Ignore = nil,            -- {player names}
        Filter = nil,            -- function(target) -> bool
        MaxDistance = 2000,
        RefreshRate = 0,

        Color = Color3.fromRGB(255, 255, 255),  -- used when the profile gives no color
        BoxStyle = "Full",                      -- "Full" | "Corner"
        TextSize = 13,
        HighlightTransparency = 0.6,

        Box = true, Name = true, Info = true, Distance = true,
        Health = false, HealthBar = false, Tracer = false, Highlight = false, Billboard = false,
    },
})

local MODES = {"Box", "Name", "Info", "Distance", "Health", "HealthBar", "Tracer", "Highlight", "Billboard"}
ESP.Modes = MODES
ESP.ModeLabels = {
    Box = "Boxes", Name = "Names", Info = "Info", Distance = "Distance", Health = "Health Text",
    HealthBar = "Health Bar", Tracer = "Tracers", Highlight = "Chams", Billboard = "Name Tags",
}

-- House style (identical in every script)
local STYLE = {
    Font = 2,
    Outline = Color3.new(0, 0, 0),
    Sub = Color3.fromRGB(205, 205, 205),
    BarBack = Color3.fromRGB(12, 12, 12),
    BarWidth = 2,
    Corner = 0.25,
    Highlight = {OutlineTransparency = 0},
}
ESP.Style = STYLE

--==============================================================================
-- Entries
--==============================================================================
local function newEntry() return {D = {}, Seen = 0} end

local function get(entry, name, class, props)
    local object = entry.D[name]
    if object == nil then
        object = Ren.Draw(class, props) or false
        entry.D[name] = object
    end
    return object or nil
end

local function hide(object) if object then object.Visible = false end end

local function hideDrawings(entry)
    for _, object in pairs(entry.D) do hide(object) end
    if entry.Corners then for _, line in ipairs(entry.Corners) do line.Visible = false end end
end

local function hideEntry(entry)
    hideDrawings(entry)
    if entry.Highlight then entry.Highlight.Enabled = false end
    if entry.Tag then entry.Tag.Enabled = false end
end

local function destroyEntry(entry)
    for _, object in pairs(entry.D) do if object then pcall(function() object:Remove() end) end end
    for _, line in ipairs(entry.Corners or {}) do pcall(function() line:Remove() end) end
    if entry.Highlight then pcall(entry.Highlight.Destroy, entry.Highlight) end
    if entry.Tag then pcall(entry.Tag.Destroy, entry.Tag) end
    table.clear(entry.D)
    entry.Corners, entry.Highlight, entry.Tag = nil, nil, nil
end

--==============================================================================
-- Lifecycle
--==============================================================================
function ESP:Init()
    self.Entries, self.Count = {}, 0
    local modes = self.Options.Modes
    if type(modes) == "table" then
        local wanted = Ren.Set(modes)
        for _, mode in ipairs(MODES) do self.Options[mode] = wanted[mode] == true end
        self.Allowed = wanted
        self.Options.Modes = nil
    end
    for _, mode in ipairs(self.Options.Off or {}) do self.Options[mode] = false end -- allowed but off by default
    self.Options.Off = nil
end

function ESP:OnEnable()
    self._step = self.Active:Give(Ren.Step(function() self:Update() end, {Name = "ESP", Rate = self.Options.RefreshRate}))
    self.Active:Give(function() self:Clear() end)
end

function ESP:OnSet(key, value)
    if key == "RefreshRate" and self._step then self._step:SetRate(value) end
    if (key == "Highlight" or key == "Billboard") and not value then
        for _, entry in pairs(self.Entries) do
            local field = key == "Highlight" and "Highlight" or "Tag"
            if entry[field] then entry[field]:Destroy() entry[field] = nil end
        end
    elseif key == "BoxStyle" then
        for _, entry in pairs(self.Entries) do hideDrawings(entry) end
    end
end

function ESP:Clear()
    for key, entry in pairs(self.Entries) do
        destroyEntry(entry)
        self.Entries[key] = nil
    end
    self.Count = 0
end

function ESP:GetCount() return self.Count end

--==============================================================================
-- Geometry
--==============================================================================
local function project(camera, points)
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    local any = false
    for _, point in ipairs(points) do
        local p = camera:WorldToViewportPoint(point)
        if p.Z > 0 then
            any = true
            if p.X < x0 then x0 = p.X end
            if p.X > x1 then x1 = p.X end
            if p.Y < y0 then y0 = p.Y end
            if p.Y > y1 then y1 = p.Y end
        end
    end
    if not any then return nil end
    return x0, y0, x1 - x0, y1 - y0
end

local function corners(cframe, size)
    local h = size * 0.5
    local list = {}
    for i = 0, 7 do
        list[i + 1] = cframe * Vector3.new(i % 2 == 0 and -h.X or h.X, math.floor(i / 2) % 2 == 0 and -h.Y or h.Y, i < 4 and -h.Z or h.Z)
    end
    return list
end

local function screenBox(target, camera)
    local root, model = target.Root, target.Model
    local _, onScreen = Ren.WorldToScreen(root.Position)
    if not onScreen then return nil end
    if target.Humanoid then
        local head = model:FindFirstChild("Head")
        local top = (head and head:IsA("BasePart")) and head.Position + Vector3.new(0, head.Size.Y * 0.5 + 0.25, 0)
            or root.Position + Vector3.new(0, 2.5, 0)
        local a = camera:WorldToViewportPoint(top)
        local b = camera:WorldToViewportPoint(root.Position - Vector3.new(0, 3, 0))
        local h = math.max(math.abs(b.Y - a.Y), 4)
        local w = h * 0.55
        return (a.X + b.X) * 0.5 - w * 0.5, math.min(a.Y, b.Y), w, h
    end
    if model:IsA("Model") then
        local ok, cframe, size = pcall(model.GetBoundingBox, model)
        if ok then return project(camera, corners(cframe, size)) end
    end
    if model:IsA("BasePart") then return project(camera, corners(model.CFrame, model.Size)) end
    return project(camera, corners(root.CFrame, root.Size))
end

--==============================================================================
-- Highlight / name tag
--==============================================================================
local function updateHighlight(self, entry, target, color)
    local highlight = entry.Highlight
    if not highlight or not highlight.Parent then
        highlight = Ren.Instance("Highlight", {Name = "RenESP", DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
            OutlineTransparency = STYLE.Highlight.OutlineTransparency}, Ren.AdornFolder())
        entry.Highlight = highlight
    end
    if highlight.Adornee ~= target.Model then highlight.Adornee = target.Model end
    highlight.FillColor, highlight.OutlineColor = color, color
    highlight.FillTransparency = self.Options.HighlightTransparency
    highlight.Enabled = true
end

local function label(parent, name, size, position, font)
    return Ren.Instance("TextLabel", {
        Name = name, BackgroundTransparency = 1, Size = size, Position = position, Font = font, TextScaled = true,
        TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.35, TextStrokeColor3 = Color3.new(0, 0, 0),
    }, parent)
end

local function buildTag()
    local gui = Ren.Instance("BillboardGui", {Name = "RenESPTag", AlwaysOnTop = true, LightInfluence = 0,
        Size = UDim2.fromOffset(110, 46), StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)})
    local card = Ren.Instance("Frame", {Name = "Card", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 0.55, BorderSizePixel = 0}, gui)
    Ren.Instance("UICorner", {CornerRadius = UDim.new(0, 5)}, card)
    label(card, "Name", UDim2.fromScale(1, 0.42), UDim2.fromScale(0, 0.04), Enum.Font.GothamBold)
    local back = Ren.Instance("Frame", {Name = "Bar", Size = UDim2.new(0.86, 0, 0, 3), Position = UDim2.fromScale(0.07, 0.5),
        BackgroundColor3 = STYLE.BarBack, BorderSizePixel = 0}, card)
    Ren.Instance("Frame", {Name = "Fill", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0}, back)
    label(card, "Sub", UDim2.fromScale(1, 0.36), UDim2.fromScale(0, 0.6), Enum.Font.Gotham).TextColor3 = STYLE.Sub
    gui.Parent = Ren.AdornFolder()
    return gui
end

local function updateTag(self, entry, target, color, name, sub, hp, max)
    local gui = entry.Tag
    if not gui or not gui.Parent then gui = buildTag() entry.Tag = gui end
    local adornee = target.Model:FindFirstChild("Head") or target.Root
    if gui.Adornee ~= adornee then gui.Adornee = adornee end
    local card = gui.Card
    card.Name.Text, card.Name.TextColor3 = name, color
    card.Sub.Text = sub
    local showBar = hp ~= nil and (self.Options.Health or self.Options.HealthBar)
    card.Bar.Visible = showBar
    if showBar then
        local ratio = math.clamp(hp / math.max(max, 1), 0, 1)
        card.Bar.Fill.Size = UDim2.fromScale(ratio, 1)
        card.Bar.Fill.BackgroundColor3 = Ren.HealthColor(ratio)
    end
    gui.Enabled = true
end

--==============================================================================
-- Drawing helpers
--==============================================================================
local function text(entry, name, size)
    local object = get(entry, name, "Text", {Center = true, Outline = true, OutlineColor = STYLE.Outline, Font = STYLE.Font})
    if object then object.Size = size end
    return object
end

local function place(object, value, color, position)
    if not object then return end
    object.Text, object.Color, object.Position, object.Visible = value, color, position, true
end

local function drawCorners(entry, x, y, w, h, color)
    if not entry.Corners then
        entry.Corners = {}
        for i = 1, 16 do
            entry.Corners[i] = Ren.Draw("Line", {Thickness = i > 8 and 1 or 3, Color = i > 8 and color or STYLE.Outline})
        end
    end
    local lx, ly = w * STYLE.Corner, h * STYLE.Corner
    local segments = {
        {x, y, x + lx, y}, {x, y, x, y + ly}, {x + w, y, x + w - lx, y}, {x + w, y, x + w, y + ly},
        {x, y + h, x + lx, y + h}, {x, y + h, x, y + h - ly}, {x + w, y + h, x + w - lx, y + h}, {x + w, y + h, x + w, y + h - ly},
    }
    for i, s in ipairs(segments) do
        for layer = 0, 1 do
            local line = entry.Corners[i + layer * 8]
            if line then
                line.From, line.To = Vector2.new(s[1], s[2]), Vector2.new(s[3], s[4])
                if layer == 1 then line.Color = color end
                line.Visible = true
            end
        end
    end
end

local function hideCorners(entry)
    for _, line in ipairs(entry.Corners or {}) do line.Visible = false end
end

--==============================================================================
-- Frame
--==============================================================================
function ESP:Update()
    local o = self.Options
    local camera = workspace.CurrentCamera
    if not camera then return end
    local profile = o.Profile
    local origin = profile:Origin()
    local now = os.clock()
    local seen, count = {}, 0
    local viewport = camera.ViewportSize
    local checks = self.Checks or {}
    checks.AliveCheck, checks.TeamCheck, checks.FriendCheck, checks.Ignore, checks.Filter =
        o.AliveCheck, o.TeamCheck, o.FriendCheck, o.Ignore, o.Filter
    self.Checks = checks

    for _, target in ipairs(profile:Targets()) do
        local key = target.Key or target.Model
        if key and not seen[key] and profile:Allows(target, checks) then
            local distance = (target.Root.Position - origin).Magnitude
            if distance <= o.MaxDistance then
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
            if now - entry.Seen > 3 or (typeof(key) == "Instance" and key.Parent == nil) then
                destroyEntry(entry)
                self.Entries[key] = nil
            else
                hideEntry(entry)
            end
        end
    end
end

function ESP:Render(entry, target, camera, viewport, distance)
    local o, profile, d = self.Options, self.Options.Profile, entry.D
    local color = profile:Color(target) or o.Color
    local name = profile:Name(target)
    local info = o.Info and profile:Info(target) or nil
    if info == "" then info = nil end
    local hp, max
    if o.Health or o.HealthBar then hp, max = profile:Health(target) end
    local distanceText = math.floor(distance + 0.5) .. "m"

    if o.Highlight then updateHighlight(self, entry, target, color) elseif entry.Highlight then entry.Highlight.Enabled = false end
    if o.Billboard then
        local sub = {}
        if info then sub[#sub + 1] = info end
        if o.Distance then sub[#sub + 1] = distanceText end
        updateTag(self, entry, target, color, name, table.concat(sub, " · "), hp, max)
    elseif entry.Tag then
        entry.Tag.Enabled = false
    end

    local drawingsWanted = o.Box or o.Name or o.Distance or o.Tracer or ((o.Health or o.HealthBar) and not o.Billboard)
        or (info and not o.Billboard)
    if not drawingsWanted then hideDrawings(entry) return end
    local x, y, w, h = screenBox(target, camera)
    if not x then hideDrawings(entry) return end

    -- Box (1px color over a 3px black outline) or corners
    if o.Box then
        if o.BoxStyle == "Corner" then
            hide(d.Box) hide(d.BoxOutline)
            drawCorners(entry, x, y, w, h, color)
        else
            hideCorners(entry)
            local outline = get(entry, "BoxOutline", "Square", {Filled = false, Thickness = 3, Color = STYLE.Outline})
            local box = get(entry, "Box", "Square", {Filled = false, Thickness = 1})
            if outline then outline.Position, outline.Size, outline.Visible = Vector2.new(x, y), Vector2.new(w, h), true end
            if box then box.Position, box.Size, box.Color, box.Visible = Vector2.new(x, y), Vector2.new(w, h), color, true end
        end
    else
        hide(d.Box) hide(d.BoxOutline) hideCorners(entry)
    end

    local emphasis = profile:Emphasis(target)
    if typeof(emphasis) == "Color3" then
        local frame = get(entry, "Emphasis", "Square", {Filled = false, Thickness = 2})
        if frame then frame.Position, frame.Size, frame.Color, frame.Visible = Vector2.new(x - 4, y - 4), Vector2.new(w + 8, h + 8), emphasis, true end
    else hide(d.Emphasis) end

    -- Health bar (left, vertical) + health number
    local barShown = o.HealthBar and hp and not o.Billboard
    if barShown then
        local ratio = math.clamp(hp / math.max(max, 1), 0, 1)
        local bx = x - STYLE.BarWidth - 4
        local back = get(entry, "BarBack", "Square", {Filled = true, Color = STYLE.BarBack})
        local fill = get(entry, "BarFill", "Square", {Filled = true})
        if back then back.Position, back.Size, back.Visible = Vector2.new(bx - 1, y - 1), Vector2.new(STYLE.BarWidth + 2, h + 2), true end
        if fill then
            local fh = math.max(h * ratio, 1)
            fill.Position, fill.Size, fill.Color, fill.Visible = Vector2.new(bx, y + h - fh), Vector2.new(STYLE.BarWidth, fh), Ren.HealthColor(ratio), true
        end
    else hide(d.BarBack) hide(d.BarFill) end

    if o.Health and hp and not o.Billboard then
        local size = math.max(o.TextSize - 2, 9)
        local object = text(entry, "Health", size)
        local ratio = math.clamp(hp / math.max(max, 1), 0, 1)
        local hx = barShown and (x - STYLE.BarWidth - 6 - size) or (x - size)
        place(object, tostring(math.floor(hp + 0.5)), Ren.HealthColor(ratio), Vector2.new(hx, y + h * (1 - ratio) - size * 0.5))
    else hide(d.Health) end

    -- Texts
    local cx = x + w * 0.5
    local top = y - o.TextSize - 2
    if o.Name and not o.Billboard then
        place(text(entry, "Name", o.TextSize), name, color, Vector2.new(cx, top))
        top -= o.TextSize + 1
    else hide(d.Name) end
    if info and not o.Billboard then
        place(text(entry, "Info", math.max(o.TextSize - 1, 9)), info, color, Vector2.new(cx, top))
    else hide(d.Info) end
    if o.Distance and not o.Billboard then
        place(text(entry, "Distance", math.max(o.TextSize - 1, 9)), distanceText, STYLE.Sub, Vector2.new(cx, y + h + 2))
    else hide(d.Distance) end

    if o.Tracer then
        local line = get(entry, "Tracer", "Line", {Thickness = 1})
        if line then
            line.From, line.To, line.Color, line.Visible = Vector2.new(viewport.X * 0.5, viewport.Y), Vector2.new(cx, y + h), color, true
        end
    else hide(d.Tracer) end
end

--==============================================================================
-- Standard controls
--   spec = {Modes = {...} (shown toggles, default: modes passed to new), Name = "ESP", Keybind,
--           Flag, Checks = {"Team", "Friend"}, Color = true, InfoName = "Info", Distance = {Min, Max}}
--==============================================================================
function ESP:Controls(container, spec)
    spec = spec or {}
    local UI = Ren.UI
    local controls = {}
    controls.Toggle = UI.FeatureToggle(container, self, {
        Name = spec.Name or "ESP", Description = spec.Description, Keybind = spec.Keybind, Flag = spec.Flag,
    })
    local group = UI.Group(container, controls.Toggle)
    controls.Group = group
    -- spec.Flag is a prefix: flags become <prefix>ESP<Option> (default prefix = session name).
    local function flag() return {Flag = spec.Flag} end

    local modes = spec.Modes
    if not modes then
        modes = {}
        for _, mode in ipairs(MODES) do if not self.Allowed or self.Allowed[mode] then modes[#modes + 1] = mode end end
    end
    local hasText = false
    for _, mode in ipairs(modes) do
        local label = mode == "Info" and (spec.InfoName or "Info") or ESP.ModeLabels[mode]
        controls[mode] = UI.Check(group, self, mode, {Name = label, Default = self.Options[mode], Flag = flag(mode).Flag})
        if mode == "Name" or mode == "Distance" or mode == "Info" or mode == "Health" then hasText = true end
    end
    if table.find(modes, "Box") then
        controls.BoxStyle = UI.Choice(group, self, "BoxStyle", {Name = "Box Style", Values = {"Full", "Corner"}, Default = self.Options.BoxStyle,
            Segmented = true, Flag = flag("BoxStyle").Flag})
    end
    for _, check in ipairs(spec.Checks or {}) do
        local key = check .. "Check"
        controls[key] = UI.Check(group, self, key, {Name = check .. " Check", Default = self.Options[key], Flag = flag(key).Flag})
    end
    if spec.Color ~= false then
        controls.Color = UI.Color(group, self, "Color", {Name = spec.ColorName or "Color", Flag = flag("Color").Flag})
    end
    if table.find(modes, "Highlight") then
        controls.HighlightTransparency = UI.Slider(group, self, "HighlightTransparency", {Name = "Chams Fill", Min = 0, Max = 100,
            Default = math.floor((1 - self.Options.HighlightTransparency) * 100), Suffix = "%", Map = function(v) return 1 - v / 100 end,
            Flag = flag("HighlightFill").Flag})
    end
    if hasText then
        controls.TextSize = UI.Slider(group, self, "TextSize", {Name = "Text Size", Min = 9, Max = 20, Default = self.Options.TextSize, Flag = flag("TextSize").Flag})
    end
    local range = spec.Distance or {}
    if spec.Distance ~= false then
        controls.MaxDistance = UI.Slider(group, self, "MaxDistance", {Name = "Max Distance", Min = range.Min or 100, Max = range.Max or 5000,
            Step = 50, Suffix = " studs", Default = math.min(self.Options.MaxDistance, range.Max or 5000), Flag = flag("MaxDistance").Flag})
    end
    return controls
end

return ESP
