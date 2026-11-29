--[[
    Universal/Lighting  — UNC-S v1
    Presets:
        "Fullbright"   day lighting, no fog, no shadows (re-applied when the game changes it)
        "NightVision"  white ambient + high brightness (global illumination)
        "Custom"       uses the Properties table
    Every touched Lighting property is restored on disable.
]]
local Ren = ...
local LightingService = Ren.Services.Lighting

local PRESETS = {
    Fullbright = {
        Brightness = 3, ClockTime = 14, FogEnd = 100000, GlobalShadows = false,
        Ambient = Color3.fromRGB(180, 180, 180), OutdoorAmbient = Color3.fromRGB(180, 180, 180),
    },
    NightVision = {
        Ambient = Color3.new(1, 1, 1), Brightness = 8,
    },
}

local Lighting = Ren.Module("Lighting", {
    Version = "1.0.0",
    Defaults = {
        Preset = "Fullbright",
        Properties = nil,      -- table of Lighting properties for "Custom" (merged over the preset otherwise)
        Lock = true,           -- re-apply when the game overwrites a value
    },
})
Lighting.Presets = PRESETS

function Lighting:Values()
    local values = {}
    for k, v in pairs(PRESETS[self.Options.Preset] or {}) do values[k] = v end
    for k, v in pairs(self.Options.Properties or {}) do values[k] = v end
    return values
end

function Lighting:Apply()
    self.Applying = true
    for property, value in pairs(self:Values()) do
        if self.Original[property] == nil then self.Original[property] = LightingService[property] end
        if LightingService[property] ~= value then pcall(function() LightingService[property] = value end) end
    end
    self.Applying = false
end

function Lighting:OnEnable()
    self.Original = {}
    self:Apply()
    if self.Options.Lock then
        self.Active:Give(LightingService.Changed:Connect(function(property)
            if self.Applying or self.Original[property] == nil then return end
            task.defer(function() if self.Enabled then self:Apply() end end)
        end))
    end
end

function Lighting:OnSet()
    if self.Enabled then self:Disable() self:Enable() end
end

function Lighting:OnDisable()
    for property, value in pairs(self.Original or {}) do
        pcall(function() LightingService[property] = value end)
    end
    self.Original = {}
end

return Lighting
