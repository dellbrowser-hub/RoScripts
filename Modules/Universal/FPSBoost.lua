--[[
    Universal/FPSBoost  — UNC-S v1
    Reversible aggressive FPS booster: materials, textures, shadows, lights, effects, atmosphere,
    water, terrain decoration and render quality. Never deletes parts or changes collisions.
    Every changed property is captured once and restored on disable.
    New instances are processed while enabled (single DescendantAdded listener).
]]
local Ren = ...
local LightingService = Ren.Services.Lighting

local FPSBoost = Ren.Module("FPSBoost", {
    Version = "1.0.0",
    Defaults = {
        FPSCap = 240,          -- raised with setfpscap when available (nil = untouched)
        BatchSize = 300,       -- instances processed per frame during the initial pass
        OnStatus = nil,        -- function(text)
    },
})

local EFFECTS = {"ParticleEmitter", "Trail", "Beam", "Smoke", "Fire", "Sparkles", "PostEffect",
    "PointLight", "SpotLight", "SurfaceLight", "Highlight"}

function FPSBoost:SetProperty(target, property, desired)
    local slots = self.Slots[target]
    if not slots then slots = {} self.Slots[target] = slots end
    if slots[property] then
        pcall(function() target[property] = desired end)
        return
    end
    local ok, original = pcall(function() return target[property] end)
    if not ok or original == desired then return end
    local change = {Target = target, Property = property, Original = original}
    slots[property] = change
    self.Changes[#self.Changes + 1] = change
    pcall(function() target[property] = desired end)
end

function FPSBoost:Reduce(instance)
    if instance:IsA("BasePart") then
        self:SetProperty(instance, "CastShadow", false)
        self:SetProperty(instance, "Material", Enum.Material.SmoothPlastic)
        self:SetProperty(instance, "Reflectance", 0)
        if instance:IsA("MeshPart") then
            self:SetProperty(instance, "RenderFidelity", Enum.RenderFidelity.Performance)
            self:SetProperty(instance, "TextureID", "")
        end
    elseif instance:IsA("Decal") or instance:IsA("Texture") then
        self:SetProperty(instance, "Transparency", 1)
    elseif instance:IsA("Atmosphere") then
        self:SetProperty(instance, "Density", 0)
        self:SetProperty(instance, "Haze", 0)
        self:SetProperty(instance, "Glare", 0)
    elseif instance:IsA("Clouds") then
        self:SetProperty(instance, "Enabled", false)
        self:SetProperty(instance, "Cover", 0)
        self:SetProperty(instance, "Density", 0)
    elseif instance:IsA("Sky") then
        self:SetProperty(instance, "StarCount", 0)
        self:SetProperty(instance, "CelestialBodiesShown", false)
    elseif instance:IsA("Explosion") or instance:IsA("ForceField") then
        self:SetProperty(instance, "Visible", false)
    else
        for _, class in ipairs(EFFECTS) do
            if instance:IsA(class) then self:SetProperty(instance, "Enabled", false) return end
        end
    end
end

function FPSBoost:Status(text)
    if self.Options.OnStatus then pcall(self.Options.OnStatus, text) end
end

function FPSBoost:OnEnable()
    self.Changes, self.Slots = {}, {}
    self.Generation = (self.Generation or 0) + 1
    local generation = self.Generation
    self:Status("Applying aggressive FPS booster...")

    pcall(function() self:SetProperty(settings().Rendering, "QualityLevel", Enum.QualityLevel.Level01) end)
    self:SetProperty(LightingService, "GlobalShadows", false)
    self:SetProperty(LightingService, "EnvironmentDiffuseScale", 0)
    self:SetProperty(LightingService, "EnvironmentSpecularScale", 0)
    self:SetProperty(LightingService, "Technology", Enum.Technology.Compatibility)
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        self:SetProperty(terrain, "Decoration", false)
        self:SetProperty(terrain, "WaterWaveSize", 0)
        self:SetProperty(terrain, "WaterWaveSpeed", 0)
        self:SetProperty(terrain, "WaterReflectance", 0)
        self:SetProperty(terrain, "WaterTransparency", 1)
    end
    self:SetProperty(workspace, "GlobalWind", Vector3.zero)

    if self.Options.FPSCap and type(getfpscap) == "function" and type(setfpscap) == "function" then
        local ok, cap = pcall(getfpscap)
        if ok and type(cap) == "number" then
            self.PreviousCap = cap
            pcall(setfpscap, math.max(cap, self.Options.FPSCap))
        end
    end

    self.Active:Give(game.DescendantAdded:Connect(function(instance)
        if instance:IsDescendantOf(workspace) or instance:IsDescendantOf(LightingService) then self:Reduce(instance) end
    end))

    self.Active:Give(task.spawn(function()
        local list = workspace:GetDescendants()
        for _, instance in ipairs(LightingService:GetDescendants()) do list[#list + 1] = instance end
        for index, instance in ipairs(list) do
            if not self.Enabled or generation ~= self.Generation then return end
            self:Reduce(instance)
            if index % self.Options.BatchSize == 0 then task.wait() end
        end
        if self.Enabled and generation == self.Generation then self:Status("Aggressive FPS booster active") end
    end))
end

function FPSBoost:OnDisable()
    self.Generation = (self.Generation or 0) + 1
    for index = #self.Changes, 1, -1 do
        local change = self.Changes[index]
        pcall(function() change.Target[change.Property] = change.Original end)
    end
    self.Changes, self.Slots = {}, {}
    if self.PreviousCap and type(setfpscap) == "function" then pcall(setfpscap, self.PreviousCap) end
    self.PreviousCap = nil
    self:Status("FPS booster disabled and visuals restored")
end

return FPSBoost
