--[[
    Universal/GuiSerializer  — UNC-S v1 (library module)
    Turns a live GUI tree into a standalone LocalScript that rebuilds it.
    Elements are created inside functions of 150 to stay under Luau's 200-local limit,
    only non-default properties are written (one cached template instance per class),
    scripts are skipped.

        GuiSerializer.Serialize(root) -> code, elementCount
        GuiSerializer.Split(code, maxLength) -> {pages}
        GuiSerializer.Resolve(pathString) -> Instance | nil   e.g. game:GetService("StarterGui").Shop
        GuiSerializer.Properties                               property list that is captured
]]
local Ren = ...

local GuiSerializer = {Name = "GuiSerializer", Version = "1.0.0", Api = 1}

GuiSerializer.Properties = {
    "Name", "Text", "Size", "Position", "BackgroundColor3", "TextColor3", "Visible",
    "Font", "TextSize", "BorderSizePixel", "BorderColor3", "AnchorPoint", "Rotation",
    "BackgroundTransparency", "TextTransparency", "ZIndex", "LayoutOrder",
    "Image", "ImageColor3", "ImageTransparency", "ScaleType", "SliceCenter", "SliceScale",
    "TileSize", "ImageRectOffset", "ImageRectSize", "ResampleMode",
    "TextWrapped", "TextScaled", "TextStrokeTransparency", "TextStrokeColor3",
    "TextXAlignment", "TextYAlignment", "RichText", "TextTruncate", "LineHeight", "MaxVisibleGraphemes",
    "PlaceholderText", "ClearTextOnFocus", "MultiLine", "TextEditable", "ShowNativeInput",
    "Active", "Selectable", "ClipsDescendants", "AutomaticSize", "Enabled", "Modal",
    "ScrollBarThickness", "ScrollingDirection", "CanvasSize", "CanvasPosition",
    "ScrollBarImageColor3", "ScrollBarImageTransparency", "TopImage", "MidImage", "BottomImage",
    "AutomaticCanvasSize", "ScrollingEnabled", "ElasticBehavior", "HorizontalScrollBarInset",
    "VerticalScrollBarInset", "VerticalScrollBarPosition",
    "DisplayOrder", "ResetOnSpawn", "IgnoreGuiInset", "ScreenInsets",
    "GroupTransparency", "GroupColor3", "NextSelectionUp", "NextSelectionDown",
    "NextSelectionLeft", "NextSelectionRight", "SelectionImageObject", "SelectionOrder",
    "Style", "AutoButtonColor", "Selected",
}

local function format(value)
    local kind = typeof(value)
    if kind == "string" then
        return '"' .. value:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "\\r"):gsub("\t", "\\t") .. '"'
    elseif kind == "boolean" or kind == "number" or kind == "EnumItem" then
        return tostring(value)
    elseif kind == "Color3" then
        return ("Color3.fromRGB(%d,%d,%d)"):format(math.floor(value.R * 255), math.floor(value.G * 255), math.floor(value.B * 255))
    elseif kind == "UDim2" then
        return ("UDim2.new(%s,%s,%s,%s)"):format(value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset)
    elseif kind == "UDim" then
        return ("UDim.new(%s,%s)"):format(value.Scale, value.Offset)
    elseif kind == "Vector2" then
        return ("Vector2.new(%s,%s)"):format(value.X, value.Y)
    elseif kind == "Vector3" then
        return ("Vector3.new(%s,%s,%s)"):format(value.X, value.Y, value.Z)
    elseif kind == "Rect" then
        return ("Rect.new(%s,%s,%s,%s)"):format(value.Min.X, value.Min.Y, value.Max.X, value.Max.Y)
    end
    return nil
end
GuiSerializer.Format = format

function GuiSerializer.Resolve(path)
    local chunk = Ren.Compile("return " .. tostring(path), "=GuiPath")
    if not chunk then return nil end
    local ok, result = pcall(chunk)
    return (ok and typeof(result) == "Instance") and result or nil
end

function GuiSerializer.Serialize(root)
    local used, templates, elements = {}, {}, {}

    local function uniqueName(base)
        base = base:gsub("[^%w_]", ""):gsub("^%d+", "")
        if base == "" then base = "Element" end
        if not used[base] then used[base] = true return base end
        local counter = 1
        while used[base .. counter] do counter += 1 end
        used[base .. counter] = true
        return base .. counter
    end

    local function template(className)
        local cached = templates[className]
        if cached == nil then
            local ok, instance = pcall(Instance.new, className)
            cached = ok and instance or false
            templates[className] = cached
        end
        return cached or nil
    end

    local function collect(instance, parentVar)
        if instance:IsA("LuaSourceContainer") then return end
        local element = {Instance = instance, Var = uniqueName(instance.Name), Parent = parentVar, Properties = {}}
        local defaults = template(instance.ClassName)
        for _, property in ipairs(GuiSerializer.Properties) do
            local ok, value = pcall(function() return instance[property] end)
            if ok and value ~= nil then
                local isDefault = false
                if defaults then pcall(function() isDefault = defaults[property] == value end) end
                if not isDefault then
                    local text = format(value)
                    if text then element.Properties[#element.Properties + 1] = {property, text} end
                end
            end
        end
        elements[#elements + 1] = element
        for _, child in ipairs(instance:GetChildren()) do collect(child, element.Var) end
    end
    collect(root, nil)
    for _, instance in pairs(templates) do if instance then instance:Destroy() end end
    if #elements == 0 then return "-- nothing to serialize", 0 end

    local lines = {
        "-- Complete GUI Script (generated by RenCore GuiSerializer)",
        "-- IMPORTANT: This must be a LocalScript, NOT a ServerScript!",
        "-- Place this LocalScript in StarterPlayerScripts or StarterGui",
        "-- Elements are created in functions to avoid Roblox's 200 local variable limit",
        "",
        'local Players = game:GetService("Players")',
        "local LocalPlayer = Players.LocalPlayer",
        'local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")',
        "",
        "local gui = {}",
        "",
    }
    local CHUNK = 150
    local chunkCount = math.ceil(#elements / CHUNK)
    for chunk = 1, chunkCount do
        local first, last = (chunk - 1) * CHUNK + 1, math.min(chunk * CHUNK, #elements)
        lines[#lines + 1] = ("-- Function %d: elements %d to %d"):format(chunk, first, last)
        lines[#lines + 1] = "local function createElements" .. chunk .. "()"
        for index = first, last do
            local element = elements[index]
            lines[#lines + 1] = "    -- " .. element.Instance.ClassName .. ": " .. element.Instance.Name
            lines[#lines + 1] = ('    gui.%s = Instance.new("%s")'):format(element.Var, element.Instance.ClassName)
            for _, pair in ipairs(element.Properties) do
                lines[#lines + 1] = ("    gui.%s.%s = %s"):format(element.Var, pair[1], pair[2])
            end
        end
        lines[#lines + 1] = "end"
        lines[#lines + 1] = ""
    end

    lines[#lines + 1] = "local function setupParenting()"
    local rootElement = elements[1]
    if rootElement.Instance:IsA("ScreenGui") then
        lines[#lines + 1] = "    gui." .. rootElement.Var .. ".Parent = PlayerGui"
    else
        lines[#lines + 1] = '    local container = Instance.new("ScreenGui")'
        lines[#lines + 1] = '    container.Name = "GeneratedGui"'
        lines[#lines + 1] = "    container.Parent = PlayerGui"
        lines[#lines + 1] = "    gui." .. rootElement.Var .. ".Parent = container"
    end
    for _, element in ipairs(elements) do
        if element.Parent then lines[#lines + 1] = ("    gui.%s.Parent = gui.%s"):format(element.Var, element.Parent) end
    end
    lines[#lines + 1] = "end"
    lines[#lines + 1] = ""

    lines[#lines + 1] = "local function setupEvents()"
    local buttons = 0
    for _, element in ipairs(elements) do
        if element.Instance:IsA("GuiButton") then
            buttons += 1
            lines[#lines + 1] = ("    gui.%s.MouseButton1Click:Connect(function()"):format(element.Var)
            lines[#lines + 1] = ('        print("%s was clicked!") -- add your logic here'):format(element.Var)
            lines[#lines + 1] = "    end)"
        end
    end
    if buttons == 0 then lines[#lines + 1] = "    -- No buttons found" end
    lines[#lines + 1] = "end"
    lines[#lines + 1] = ""
    for chunk = 1, chunkCount do lines[#lines + 1] = "createElements" .. chunk .. "()" end
    lines[#lines + 1] = "setupParenting()"
    lines[#lines + 1] = "setupEvents()"
    lines[#lines + 1] = ('print("GUI created with %d elements (stored in the gui table)")'):format(#elements)
    return table.concat(lines, "\n"), #elements
end

function GuiSerializer.Split(code, maxLength)
    maxLength = maxLength or 16384
    local pages, current = {}, {}
    local size = 0
    for line in (code .. "\n"):gmatch("(.-)\n") do
        while #line > maxLength do
            if size > 0 then pages[#pages + 1] = table.concat(current, "\n") current, size = {}, 0 end
            pages[#pages + 1] = line:sub(1, maxLength)
            line = line:sub(maxLength + 1)
        end
        if size + #line + 1 > maxLength and size > 0 then
            pages[#pages + 1] = table.concat(current, "\n")
            current, size = {}, 0
        end
        current[#current + 1] = line
        size += #line + 1
    end
    if size > 0 then pages[#pages + 1] = table.concat(current, "\n") end
    return pages
end

return GuiSerializer
