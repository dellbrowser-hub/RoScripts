--[[
    Universal/HeadLight  — UNC-S v1
    A PointLight on the local character's head (light helmet / night vision layer 2).
    Re-attaches after respawn.
]]
local Ren = ...

local HeadLight = Ren.Module("HeadLight", {
    Version = "1.0.0",
    Defaults = {
        Brightness = 5,
        Range = 60,
        Color = Color3.fromRGB(255, 255, 255),
        Shadows = false,
        Part = "Head",
    },
})

function HeadLight:Attach(character)
    self.Active:Set("light", nil)
    if not character then return end
    local part = character:FindFirstChild(self.Options.Part) or character:WaitForChild(self.Options.Part, 5)
    if not part or not self.Enabled then return end
    local o = self.Options
    self.Light = self.Active:Set("light", Ren.Instance("PointLight", {
        Name = "RenHeadLight", Brightness = o.Brightness, Range = o.Range, Color = o.Color, Shadows = o.Shadows,
    }, part))
end

function HeadLight:OnEnable()
    task.spawn(self.Attach, self, Ren.LocalCharacter())
    self.Active:Give(Ren.LocalPlayer.CharacterAdded:Connect(function(character)
        self:Attach(character)
    end))
end

function HeadLight:OnSet(key, value)
    local light = self.Light
    if light and light.Parent and (key == "Brightness" or key == "Range" or key == "Color" or key == "Shadows") then
        light[key] = value
    elseif key == "Part" and self.Enabled then
        task.spawn(self.Attach, self, Ren.LocalCharacter())
    end
end

function HeadLight:OnDisable()
    self.Light = nil
end

-- Standard controls: toggle (+keybind) and brightness.  spec = {Name, Keybind, Flag, Brightness = {Min, Max}}
function HeadLight:Controls(container, spec)
    spec = spec or {}
    local controls = {Toggle = Ren.UI.FeatureToggle(container, self, {Name = spec.Name or "Head Light", Keybind = spec.Keybind, Flag = spec.Flag,
        Description = spec.Description})}
    local range = spec.Brightness or {}
    controls.Brightness = Ren.UI.Slider(container, self, "Brightness", {Name = "Brightness", Min = range.Min or 1, Max = range.Max or 10,
        Default = math.min(self.Options.Brightness, range.Max or 10), Flag = spec.Flag})
    return controls
end

return HeadLight
