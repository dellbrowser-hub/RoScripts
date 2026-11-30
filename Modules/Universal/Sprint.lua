--[[
    Universal/Sprint  — UNC-S v1
    Sets WalkSpeed to Speed while engaged, NormalSpeed otherwise.
    Engaged when: HoldKey is held (PC), or :SetEngaged(true) was called (mobile button),
    or Mode = "Always".
]]
local Ren = ...

local Sprint = Ren.Module("Sprint", {
    Version = "1.0.0",
    Defaults = {
        Speed = 20,
        NormalSpeed = 16,
        Mode = "Hold",          -- "Hold" | "Always"
        HoldKey = "LeftShift",  -- KeyCode name or RenLib keybind controller
        Interval = 0,           -- seconds between enforcement passes (0 = every Heartbeat)
    },
})

function Sprint:Init()
    self.Forced = false
    self.Engaged = false
end

function Sprint:IsEngaged()
    local o = self.Options
    if o.Mode == "Always" or self.Forced then return true end
    return o.HoldKey ~= nil and not Ren.Services.UserInputService:GetFocusedTextBox() and Ren.Input.IsDown(o.HoldKey)
end

function Sprint:SetEngaged(state)
    self.Forced = state == true
end

function Sprint:OnEnable()
    self.Active:Give(Ren.Step(function()
        local humanoid = Ren.LocalHumanoid()
        if not humanoid then return end
        local engaged = self:IsEngaged()
        if engaged then
            if humanoid.WalkSpeed ~= self.Options.Speed then humanoid.WalkSpeed = self.Options.Speed end
        elseif self.Engaged then
            humanoid.WalkSpeed = self.Options.NormalSpeed
        end
        self.Engaged = engaged
    end, {Event = "Heartbeat", Rate = self.Options.Interval, Name = "Sprint"}))
end

function Sprint:OnDisable()
    self.Forced = false
    if self.Engaged then
        local humanoid = Ren.LocalHumanoid()
        if humanoid then humanoid.WalkSpeed = self.Options.NormalSpeed end
    end
    self.Engaged = false
end

-- Standard controls: toggle, speed slider and the hold key.  spec = {Name, Flag, Speed = {Min, Max}}
function Sprint:Controls(container, spec)
    spec = spec or {}
    local UI = Ren.UI
    local controls = {Toggle = UI.FeatureToggle(container, self, {Name = spec.Name or "Sprint", Flag = spec.Flag, Description = spec.Description})}
    local range = spec.Speed or {}
    controls.Speed = UI.Slider(container, self, "Speed", {Name = "Sprint Speed", Min = range.Min or 16, Max = range.Max or 60,
        Default = self.Options.Speed, Flag = spec.Flag})
    if self.Options.Mode == "Hold" then
        controls.Key = container:CreateKeyPicker({
            Name = "Sprint Key", Default = self.Options.HoldKey, Mode = "Hold", Flag = UI.Flag(spec, "SprintKey"),
            ChangedCallback = function(key) self:Set("HoldKey", key) end,
        })
    end
    return controls
end

return Sprint
