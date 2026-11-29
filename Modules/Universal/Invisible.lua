--[[
    Universal/Invisible  — UNC-S v1
    Local-character transparency invisibility: hides body parts, accessories, decals,
    textures, surface GUIs and clothing. Everything is restored on disable.
    Re-applies after respawn while enabled.
]]
local Ren = ...

local Invisible = Ren.Module("Invisible", {
    Version = "1.0.0",
    Defaults = {
        HideClothing = true,
        KeepRootPart = true,   -- HumanoidRootPart transparency is left alone
    },
})

function Invisible:Hide(character)
    if not character then return end
    local o = self.Options
    local saved = self.Saved
    local function hidePart(part)
        if saved[part] == nil then saved[part] = {"Transparency", part.Transparency} end
        part.Transparency = 1
    end
    for _, d in ipairs(character:GetDescendants()) do
        if d:IsA("BasePart") then
            if not (o.KeepRootPart and d.Name == "HumanoidRootPart") then hidePart(d) end
        elseif d:IsA("Decal") or d:IsA("Texture") then
            if saved[d] == nil then saved[d] = {"Transparency", d.Transparency} end
            d.Transparency = 1
        elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
            if saved[d] == nil then saved[d] = {"Enabled", d.Enabled} end
            d.Enabled = false
        elseif o.HideClothing and (d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic")) and d.Parent == character then
            if saved[d] == nil then saved[d] = {"Parent", character} end
            d.Parent = nil
        end
    end
end

function Invisible:OnEnable()
    self.Saved = {}
    self:Hide(Ren.LocalCharacter())
    self.Active:Give(Ren.LocalPlayer.CharacterAdded:Connect(function(character)
        self.Saved = {}
        task.wait(0.5)
        if self.Enabled then self:Hide(character) end
    end))
end

function Invisible:OnDisable()
    for object, record in pairs(self.Saved or {}) do
        pcall(function()
            if record[1] == "Parent" then
                if record[2].Parent then object.Parent = record[2] end
            elseif object.Parent then
                object[record[1]] = record[2]
            end
        end)
    end
    self.Saved = {}
end

return Invisible
