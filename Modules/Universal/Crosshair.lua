--[[
    Universal/Crosshair  — UNC-S v1
    Center ring + dot, plus an optional prediction dot:
        Dynamic = true and GetPredictionPoint(camera) -> Vector3 | nil
    draws a dot where that world point lands on screen (e.g. bullet-drop impact).
]]
local Ren = ...

local Crosshair = Ren.Module("Crosshair", {
    Version = "1.0.0",
    Defaults = {
        Color = Color3.fromRGB(0, 255, 0),
        RingRadius = 5,
        RingThickness = 2,
        DotRadius = 2,
        Ring = true,
        Dot = true,
        Dynamic = false,
        PredictionColor = Color3.fromRGB(255, 255, 0),
        PredictionRadius = 3,
        GetPredictionPoint = nil,
    },
})

function Crosshair:OnEnable()
    local o = self.Options
    local ring = self.Active:Give(Ren.Draw("Circle", {Filled = false, NumSides = 30}))
    local dot = self.Active:Give(Ren.Draw("Circle", {Filled = true, NumSides = 20, Thickness = 1}))
    local prediction = self.Active:Give(Ren.Draw("Circle", {Filled = false, NumSides = 20, Thickness = 2}))
    self.Active:Give(Ren.Step(function()
        local center = Ren.ScreenCenter()
        if ring then
            ring.Position, ring.Radius, ring.Thickness, ring.Color = center, o.RingRadius, o.RingThickness, o.Color
            ring.Visible = o.Ring
        end
        if dot then
            dot.Position, dot.Radius, dot.Color = center, o.DotRadius, o.Color
            dot.Visible = o.Dot
        end
        if prediction then
            local point = nil
            if o.Dynamic and o.GetPredictionPoint then
                local ok, value = pcall(o.GetPredictionPoint, workspace.CurrentCamera)
                point = ok and value or nil
            end
            local screen, onScreen
            if point then screen, onScreen = Ren.WorldToScreen(point) end
            if onScreen then
                prediction.Position, prediction.Radius, prediction.Color = screen, o.PredictionRadius, o.PredictionColor
                prediction.Visible = true
            else
                prediction.Visible = false
            end
        end
    end, {Name = "Crosshair"}))
end

-- Standard controls.  spec = {Name, Keybind, Flag}
function Crosshair:Controls(container, spec)
    spec = spec or {}
    local controls = {Toggle = Ren.UI.FeatureToggle(container, self, {Name = spec.Name or "Crosshair", Keybind = spec.Keybind, Flag = spec.Flag})}
    if self.Options.GetPredictionPoint then
        controls.Dynamic = Ren.UI.Check(container, self, "Dynamic", {Name = "Impact Dot", Description = "Shows where the bullet lands",
            Default = self.Options.Dynamic, Flag = spec.Flag})
    end
    controls.Color = Ren.UI.Color(container, self, "Color", {Name = "Crosshair Color", Flag = spec.Flag})
    return controls
end

return Crosshair
