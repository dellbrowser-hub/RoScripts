-- Brainrot Sniper V3 (multi-select) — RenCore UNC-S v1
-- Intercepts selected brainrots on the conveyor, buys them (hold E), verifies with
-- three signals (plot attachment, coin drop, name mention), auto base lock, anti-AFK.

local Ren = loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("BrainrotSniper")
local RenLib = Ren.UI.Start(Session)
local AntiAFK, Game = Ren.ImportAll("Universal/AntiAFK", "Special/BrainrotSniper")

local State = Game.State
Game.Start(Session.Maid)

local AFK = Session:Give(AntiAFK.new({Method = "Actions", Interval = 30, OnAction = function() Game.Log("Anti-AFK action performed", "DEBUG") end}))
local Names = Game.Names()

--==============================================================================
-- UI
--==============================================================================
local Window = RenLib:CreateWindow({Name = "Brainrot Sniper", Subtitle = "V3 • multi-select"})
local function notify(title, content, duration) RenLib:Notify({Title = title, Content = content, Duration = duration or 3}) end

local MainTab = Window:CreateTab({Name = "Sniper", Icon = 6031154871})
local SelectSection = MainTab:CreateSection({Name = "Targets", Side = "Left"})
local SelectedLabel = SelectSection:CreateLabel("No brainrots selected")
local function updateSelected()
    local count = #State.Selected
    SelectedLabel:SetText(count == 0 and "No brainrots selected" or (count .. " brainrots selected"))
end

local TargetDropdown = SelectSection:CreateDropdown({
    Name = "Brainrots", Values = Names, Default = {}, Multi = true, Flag = "BrainrotTargets",
    Callback = function(selection)
        State.Selected = Ren.UI.Selected(selection)
        updateSelected()
    end,
})
SelectSection:CreateButton({Name = "Select All", Callback = function()
    State.Selected = table.clone(Names)
    pcall(TargetDropdown.Set, TargetDropdown, table.clone(Names))
    updateSelected()
end})
SelectSection:CreateButton({Name = "Deselect All", Callback = function()
    State.Selected = {}
    pcall(TargetDropdown.Set, TargetDropdown, {})
    updateSelected()
end})
SelectSection:CreateButton({Name = "Refresh Brainrot List", Callback = function()
    Names = Game.Names()
    pcall(TargetDropdown.Refresh, TargetDropdown, Names)
end})

local RunSection = MainTab:CreateSection({Name = "Auto Snipe", Side = "Right"})
local CountInput = RunSection:CreateInput({Name = "Amount to snipe", Default = "1", Placeholder = "1", Flag = "BrainrotCount", Callback = function() end})

local SnipeToggle
SnipeToggle = RunSection:CreateToggle({
    Name = "Auto Snipe", Default = false,
    Callback = function(on)
        if not on then
            if State.AutoSnipe then Game.StopSnipe() Game.Log("Auto-snipe stopped") end
            return
        end
        if State.AutoSnipe then return end
        if #State.Selected == 0 then
            notify("Sniper", "Select at least one brainrot!")
            task.defer(function() pcall(SnipeToggle.Set, SnipeToggle, false) end)
            return
        end
        local text = tostring(CountInput:Get() or ""):gsub("[^%d]", "")
        local count = tonumber(text)
        if not count or count <= 0 then count = 1 end
        State.TargetCount = count
        Session:Set("snipe", task.spawn(Game.RunAutoSnipe,
            function(name) notify("✓ Sniped!", name .. " (" .. State.CurrentCount .. "/" .. State.TargetCount .. ")", 3) end,
            function() pcall(SnipeToggle.Set, SnipeToggle, false) end))
    end,
})

RunSection:CreateToggle({
    Name = "Auto Lock Base", Default = false, Flag = "BrainrotAutoLock",
    Callback = function(on)
        State.AutoLock = on
        if on then Session:Set("lock", task.spawn(Game.RunAutoLock)) end
    end,
})
RunSection:CreateToggle({
    Name = "Anti-AFK", Default = false, Flag = "BrainrotAntiAFK",
    Callback = function(on)
        AFK:SetEnabled(on)
        Game.Log(on and "Anti-AFK enabled" or "Anti-AFK disabled")
    end,
})

local StatusParagraph = RunSection:CreateParagraph({Title = "Status", Content = "Idle"})
Session:Give(Ren.Every(0.5, function()
    local status = State.Snipping and "Snipping..." or (State.AutoSnipe and "Active" or "Idle")
    StatusParagraph:SetContent(("Status: %s\nProgress: %d/%d\nLock: %s | AFK: %s"):format(
        status, State.CurrentCount, State.TargetCount, State.AutoLock and "Enabled" or "Disabled", AFK:IsEnabled() and "Enabled" or "Disabled"))
end, "BrainrotStatus"))

Game.Log("BRAINROT SNIPER V3 — multi-select, smart base lock, anti-AFK, obstacle avoidance, movement prediction, triple-layer verification")
