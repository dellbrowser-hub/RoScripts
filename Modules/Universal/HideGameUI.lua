--[[
    Universal/HideGameUI  — UNC-S v1
    Hides every PlayerGui ScreenGui (except names matching Keep patterns) and optionally the
    Roblox CoreGui. ScreenGuis added while enabled are hidden too. Everything is restored on disable.
]]
local Ren = ...
local StarterGui = Ren.Services.StarterGui

local HideGameUI = Ren.Module("HideGameUI", {
    Version = "1.0.0",
    Defaults = {
        CoreGui = true,
        Keep = {"rayfield", "recorder", "renlib", "rencore"},   -- lowercase name fragments that stay visible
    },
})

function HideGameUI:Keeps(gui)
    local name = gui.Name:lower()
    for _, fragment in ipairs(self.Options.Keep) do
        if name:find(fragment, 1, true) then return true end
    end
    return false
end

function HideGameUI:Hide(gui)
    if gui:IsA("ScreenGui") and not self:Keeps(gui) and self.Saved[gui] == nil then
        self.Saved[gui] = gui.Enabled
        gui.Enabled = false
    end
end

function HideGameUI:OnEnable()
    self.Saved = {}
    local playerGui = Ren.LocalPlayer:WaitForChild("PlayerGui")
    for _, gui in ipairs(playerGui:GetChildren()) do self:Hide(gui) end
    self.Active:Give(playerGui.ChildAdded:Connect(function(gui)
        task.wait()
        if self.Enabled then self:Hide(gui) end
    end))
    if self.Options.CoreGui then pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false) end
end

function HideGameUI:OnDisable()
    for gui, state in pairs(self.Saved or {}) do
        if gui.Parent then gui.Enabled = state end
    end
    self.Saved = {}
    pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, true)
end

return HideGameUI
