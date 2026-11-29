-- Brainrot Sniper — RenCore UNC-S v1
-- Intercepts selected brainrots on the conveyor, buys them, verifies each purchase
-- (plot attachment, coin drop, name mention), auto base lock and anti-AFK.

local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("BrainrotSniper")
Ren.UI.Warmup()
local AntiAFK, Game = Ren.ImportAll("Universal/AntiAFK", "Special/BrainrotSniper")
local RenLib = Ren.UI.Start(Session)

local State = Game.State
local Window = RenLib:CreateWindow({Name = "Brainrot Sniper", Subtitle = "Multi-select"})
local Sniper = Window:CreateTab({Name = "Sniper", Icon = "Dashboard"})
local Targets = Sniper:CreateSection({Name = "Targets", Side = "Left"})
local Run = Sniper:CreateSection({Name = "Auto Snipe", Side = "Right"})
local Console = Window:CreateTab({Name = "Log", Icon = "Menu"}):CreateSection({Name = "Log", Side = "Full"}):CreateLogConsole({MaxLines = 300})

local LEVELS = {SUCCESS = "Success", WARN = "Warn", ERROR = "Error", DEBUG = "Log"}
Game.Log = function(message, level) local method = LEVELS[level or ""] or "Info" Console[method](Console, tostring(message)) end
Session:Give(function() Game.Log = function(message, level) print(("[%s][Sniper] %s"):format(level or "INFO", message)) end end)
Game.Start(Session.Maid)

local AFK = Session:Give(AntiAFK.new({Method = "Both", Interval = 30}))
local Names = Game.Names()

local TargetDropdown = Targets:CreateDropdown({Name = "Brainrots", Values = Names, Multi = true, Default = {}, Flag = "BrainrotTargets",
    Callback = function(value) State.Selected = Ren.UI.Selected(value) end})
Targets:CreateButton({Name = "Select All", Callback = function() pcall(TargetDropdown.Set, TargetDropdown, table.clone(Names)) State.Selected = table.clone(Names) end})
Targets:CreateButton({Name = "Clear Selection", Callback = function() pcall(TargetDropdown.Set, TargetDropdown, {}) State.Selected = {} end})
Targets:CreateButton({Name = "Refresh List", Callback = function() Names = Game.Names() pcall(TargetDropdown.Refresh, TargetDropdown, Names) end})

local Amount = Run:CreateInput({Name = "Amount", Default = "1", Placeholder = "1", Numeric = true, Flag = "BrainrotAmount"})
local SnipeToggle
SnipeToggle = Run:CreateToggle({Name = "Auto Snipe", Default = false, Callback = function(on)
    if not on then
        if State.AutoSnipe then Game.StopSnipe() Game.Log("Auto snipe stopped") end
        return
    end
    if #State.Selected == 0 then
        RenLib:Notify({Title = "Sniper", Content = "Select at least one brainrot", Duration = 3, Type = "Warning"})
        task.defer(function() pcall(SnipeToggle.Set, SnipeToggle, false, true) end)
        return
    end
    State.TargetCount = math.max(tonumber(Amount:Get()) or 1, 1)
    Session:Set("snipe", task.spawn(Game.RunAutoSnipe,
        function(name) RenLib:Notify({Title = "Sniped", Content = name .. " (" .. State.CurrentCount .. "/" .. State.TargetCount .. ")", Duration = 3, Type = "Success"}) end,
        function() pcall(SnipeToggle.Set, SnipeToggle, false, true) end))
end})
Run:CreateToggle({Name = "Auto Lock Base", Description = "Locks your base when the timer is under 7 s", Default = false, Flag = "BrainrotAutoLock",
    Callback = function(on)
        State.AutoLock = on
        if on then Session:Set("lock", task.spawn(Game.RunAutoLock)) end
    end})
AFK:Controls(Run, {Name = "Anti-AFK"})

local Live = Window:CreateDashboard({}):AddCard({Name = "Sniper"})
local StatusMetric = Live:CreateMetric({Name = "Status", Value = "Idle"})
local ProgressMetric = Live:CreateMetric({Name = "Progress", Value = "0/0"})
Session:Give(Ren.Every(0.5, function()
    StatusMetric:SetValue(State.Snipping and "Sniping" or (State.AutoSnipe and "Waiting for a target" or "Idle"))
    ProgressMetric:SetValue(State.CurrentCount .. "/" .. State.TargetCount)
end, "BrainrotStatus"))
