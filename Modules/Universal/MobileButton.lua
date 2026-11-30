--[[
    Universal/MobileButton  — UNC-S v1
    Round, draggable on-screen button for touch devices.
    Enable() shows it, Disable() hides it, Destroy() removes it.
        OnPress()            finger/mouse down
        OnRelease(isTap)     finger up; isTap = short press without dragging
    :SetActive(bool) swaps between Color and ActiveColor.
]]
local Ren = ...

local MobileButton = Ren.Module("MobileButton", {
    Version = "1.0.0",
    Defaults = {
        Text = "•",
        Position = UDim2.new(1, -80, 0.6, 0),
        Size = 64,
        Color = Color3.fromRGB(60, 60, 60),
        ActiveColor = Color3.fromRGB(200, 30, 30),
        StrokeColor = Color3.fromRGB(200, 200, 200),
        Draggable = true,
        OnPress = nil,
        OnRelease = nil,
        TapMaxDistance = 10,
        TapMaxTime = 0.35,
    },
})

local sharedGui
local function container()
    if sharedGui and sharedGui.Parent then return sharedGui end
    sharedGui = Ren.ScreenGui("RenMobileButtons", {DisplayOrder = 50})
    return sharedGui
end

function MobileButton:Init()
    local o = self.Options
    local frame = Ren.Instance("Frame", {
        Name = "RenButton", Size = UDim2.fromOffset(o.Size, o.Size), Position = o.Position,
        BackgroundColor3 = o.Color, BorderSizePixel = 0, Active = true, Visible = false, ZIndex = 10,
    })
    Ren.Instance("UICorner", {CornerRadius = UDim.new(1, 0)}, frame)
    Ren.Instance("UIStroke", {Color = o.StrokeColor, Thickness = 2}, frame)
    self.Label = Ren.Instance("TextLabel", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = o.Text, TextScaled = true,
        TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, ZIndex = 11,
    }, frame)
    frame.Parent = container()
    self.Frame = self.Maid:Give(frame)

    local dragInput, dragStart, startPos, pressedAt
    self.Maid:Give(frame.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragInput, dragStart, startPos, pressedAt = input, input.Position, frame.Position, os.clock()
            if self.Options.OnPress then task.spawn(self.Options.OnPress) end
        end
    end))
    self.Maid:Give(frame.InputChanged:Connect(function(input)
        if input == dragInput and self.Options.Draggable then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end))
    self.Maid:Give(frame.InputEnded:Connect(function(input)
        if input ~= dragInput then return end
        local moved = (Vector2.new(input.Position.X, input.Position.Y) - Vector2.new(dragStart.X, dragStart.Y)).Magnitude
        local isTap = os.clock() - pressedAt <= self.Options.TapMaxTime and moved <= self.Options.TapMaxDistance
        dragInput = nil
        if self.Options.OnRelease then task.spawn(self.Options.OnRelease, isTap) end
    end))
end

function MobileButton:OnEnable() self.Frame.Visible = true end
function MobileButton:OnDisable() if self.Frame then self.Frame.Visible = false end end

function MobileButton:SetActive(state)
    self.Frame.BackgroundColor3 = state and self.Options.ActiveColor or self.Options.Color
end

function MobileButton:OnSet(key, value)
    if key == "Text" then self.Label.Text = value
    elseif key == "Color" or key == "ActiveColor" then self.Frame.BackgroundColor3 = self.Options.Color
    elseif key == "Position" then self.Frame.Position = value
    elseif key == "Size" then self.Frame.Size = UDim2.fromOffset(value, value) end
end

return MobileButton
