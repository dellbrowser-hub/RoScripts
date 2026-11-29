-- Parkour Recorder V3 — made by xsakyx for RenCore — UNC-S v1
-- Works in any game: record yourself from Point A to Point B, replay once or in a loop
-- with FPS-adaptive interpolation and drift correction.

local Ren = loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("ParkourRecorder")
local RenLib = Ren.UI.Start(Session)
local PathRecorder = Ren.Import("Universal/PathRecorder")

local function notify(title, content, duration)
    RenLib:Notify({Title = title, Content = content, Duration = duration or 3, Image = 4483362458})
end

local Recorder = Session:Give(PathRecorder.new({
    Enabled = true,
    OnRecordingComplete = function(frames, fps)
        notify("Recording Complete", ("Recorded %d frames @ %d FPS"):format(frames, math.floor(fps)), 5)
    end,
}))
local Data = Recorder.Data

local Window = RenLib:CreateWindow({Name = "Parkour Recorder V3 - Zero Drift", SidebarMode = "Dynamic", ShowUserProfile = true, EnableGlobalSearch = true})
local SetupTab = Window:CreateTab({Name = "Setup", Icon = 6031280882})
local RecordTab = Window:CreateTab({Name = "Record", Icon = 6026663699})
local ReplayTab = Window:CreateTab({Name = "Replay", Icon = 6031260800})
local SettingsTab = Window:CreateTab({Name = "Settings", Icon = 6031280882})

-- Setup
local PointSection = SetupTab:CreateSection({Name = "Point Selection", Side = "Left"})
local PointALabel = PointSection:CreateLabel("Point A: Not Set")
local PointBLabel = PointSection:CreateLabel("Point B: Not Set")
PointSection:CreateButton({Name = "Select Point A (Current Position)", Callback = function()
    local root = Ren.LocalRoot()
    if not root then return end
    Recorder:SetPointA(root.Position)
    PointALabel:SetText("Point A: Set ✓")
    notify("Point A Set", "Start position saved!")
end})
PointSection:CreateButton({Name = "Select Point B (Current Position)", Callback = function()
    local root = Ren.LocalRoot()
    if not root then return end
    Recorder:SetPointB(root.Position)
    PointBLabel:SetText("Point B: Set ✓")
    notify("Point B Set", "End position saved!")
end})
PointSection:CreateButton({Name = "Clear Points", Callback = function()
    Recorder:ClearPoints()
    PointALabel:SetText("Point A: Not Set")
    PointBLabel:SetText("Point B: Not Set")
    notify("Points Cleared", "Reset point selection", 2)
end})

local InfoSection = SetupTab:CreateSection({Name = "Info", Side = "Right"})
local DistanceLabel = InfoSection:CreateLabel("Distance: N/A")
local FPSLabel = InfoSection:CreateLabel("Current FPS: 60")

-- Record
local RecordSection = RecordTab:CreateSection({Name = "Recording", Side = "Left"})
local RecordStatusLabel = RecordSection:CreateLabel("Status: Not Recording")
local FramesLabel = RecordSection:CreateLabel("Frames: 0")
local RecordedFPSLabel = RecordSection:CreateLabel("Recording FPS: N/A")
RecordSection:CreateButton({Name = "Start Path Training", Callback = function()
    if not Data.PointA or not Data.PointB then notify("Error", "Set Point A and Point B first!") return end
    if Data.Replaying or Data.LoopEnabled then notify("Error", "Stop replay first!") return end
    local ok, err = Recorder:StartRecording()
    if ok then notify("Recording Started", "Follow the green marker to Point B!", 5) else notify("Error", err) end
end})
RecordSection:CreateButton({Name = "Stop Recording", Callback = function()
    if Data.Recording then
        Recorder:StopRecording()
        notify("Recording Stopped", "Saved " .. Data.TotalFrames .. " frames")
    else
        notify("Not Recording", "No active recording to stop", 2)
    end
end})

-- Replay
local ReplaySection = ReplayTab:CreateSection({Name = "Replay Control", Side = "Left"})
local ReplayStatusLabel = ReplaySection:CreateLabel("Status: Idle")
local LoopCountLabel = ReplaySection:CreateLabel("Loops: 0")
local ProgressLabel = ReplaySection:CreateLabel("Progress: 0%")
local DriftLabel = ReplaySection:CreateLabel("Drift: 0 studs")
local DriftStatusLabel = ReplaySection:CreateLabel("Drift Status: ✓ Perfect")

local LoopToggle
LoopToggle = ReplaySection:CreateToggle({
    Name = "Enable Replay Loop", Default = false, Flag = "ReplayLoop",
    Callback = function(value)
        if value then
            local ok, err = Recorder:SetLoop(true)
            if ok then
                notify("Loop Started", "Zero-drift loop activated!")
            else
                notify("Error", err)
                task.defer(function() pcall(LoopToggle.Set, LoopToggle, false) end)
            end
        elseif Data.LoopEnabled then
            Recorder:SetLoop(false)
            notify("Loop Stopped", "Completed " .. Data.LoopIteration .. " loops")
        end
    end,
})
ReplaySection:CreateButton({Name = "Replay Once", Callback = function()
    if #Data.Frames == 0 then notify("Error", "No recording to replay!") return end
    if Data.Recording then notify("Error", "Stop recording first!") return end
    if Data.LoopEnabled then notify("Error", "Disable loop first!") return end
    task.spawn(function()
        if Recorder:StartReplay() then notify("Replaying", "Zero-drift playback active!") end
    end)
end})
ReplaySection:CreateButton({Name = "Stop Replay", Callback = function()
    if Data.Replaying then Recorder:StopReplay() notify("Stopped", "Replay stopped", 2) end
end})
ReplayTab:CreateSection({Name = "Statistics", Side = "Right"}):CreateLabel("Live progress and drift are shown on the left.")

-- Settings
local DebugSection = SettingsTab:CreateSection({Name = "Debug", Side = "Left"})
DebugSection:CreateToggle({Name = "Debug Mode (Console Output)", Default = false, Flag = "Debug", Callback = function(v)
    Recorder:Set("Debug", v)
    print("[PathRecorder] Debug mode " .. (v and "ENABLED - Check console (F9)" or "DISABLED"))
end})
DebugSection:CreateButton({Name = "Print Recording Stats", Callback = function()
    if Data.TotalFrames == 0 then notify("No Recording", "Record a path first!", 2) return end
    print(("=== RECORDING STATS ===\nTotal Frames: %d\nDuration: %.2fs\nRecorded FPS: %d\nDistance: %d studs\n====================="):format(
        Data.TotalFrames, Data.Duration, math.floor(Data.RecordedFPS),
        (Data.PointA and Data.PointB) and math.floor((Data.PointB - Data.PointA).Magnitude) or 0))
    notify("Stats Printed", "Check console (F9)", 2)
end})

local AdvancedSection = SettingsTab:CreateSection({Name = "Advanced Settings", Side = "Right"})
AdvancedSection:CreateSlider({Name = "Max Drift Before Reset (studs)", Min = 10, Max = 30, Step = 1, Default = 15, Flag = "DriftTolerance",
    Callback = function(v) Recorder:Set("MaxDrift", v) end})

local ControlSection = SettingsTab:CreateSection({Name = "Controls", Side = "Left"})
ControlSection:CreateButton({Name = "🛑 EMERGENCY STOP", Callback = function()
    Recorder:EmergencyStop()
    pcall(LoopToggle.Set, LoopToggle, false)
    notify("Emergency Stop", "All systems stopped!", 2)
end})
ControlSection:CreateButton({Name = "Clear Recording Data", Callback = function()
    if Recorder:ClearRecording() then notify("Data Cleared", "Recording deleted", 2) else notify("Error", "Stop all actions first!") end
end})
ControlSection:CreateButton({Name = "Teleport to Point A", Callback = function()
    if Recorder:TeleportTo(Data.PointA) then notify("Teleported", "Moved to Point A", 2) else notify("Error", "Set Point A first!", 2) end
end})
ControlSection:CreateButton({Name = "Teleport to Point B", Callback = function()
    if Recorder:TeleportTo(Data.PointB) then notify("Teleported", "Moved to Point B", 2) else notify("Error", "Set Point B first!", 2) end
end})
SettingsTab:CreateSection({Name = "GUI", Side = "Right"}):CreateButton({Name = "Destroy GUI", Callback = function() RenLib:Unload("script cleanup") end})

-- Live labels (one 5 Hz loop for every tab)
Session:Give(Ren.Every(0.2, function()
    DistanceLabel:SetText((Data.PointA and Data.PointB) and ("Distance: " .. math.floor((Data.PointB - Data.PointA).Magnitude) .. " studs") or "Distance: N/A")
    FPSLabel:SetText("Current FPS: " .. math.floor(Data.CurrentFPS))

    if Data.Recording then
        RecordStatusLabel:SetText("Status: 🔴 RECORDING")
        FramesLabel:SetText("Frames: " .. #Data.Frames)
        RecordedFPSLabel:SetText("Recording FPS: " .. math.floor(Data.CurrentFPS))
    else
        RecordStatusLabel:SetText("Status: Not Recording")
        FramesLabel:SetText("Frames: " .. Data.TotalFrames)
        RecordedFPSLabel:SetText(Data.TotalFrames > 0 and ("Recorded @ " .. math.floor(Data.RecordedFPS) .. " FPS") or "Recording FPS: N/A")
    end

    if Data.Replaying then
        ReplayStatusLabel:SetText("Status: 🟢 REPLAYING" .. (Data.LoopEnabled and (" (Loop #" .. Data.LoopIteration .. ")") or ""))
        local progress = Data.TotalFrames > 0 and Data.FrameIndex / Data.TotalFrames * 100 or 0
        ProgressLabel:SetText(("Progress: %d%% (%d/%d)"):format(math.floor(progress), Data.FrameIndex, Data.TotalFrames))
        local drift = Recorder:CurrentDrift()
        DriftLabel:SetText(("Drift: %.1f studs"):format(drift))
        DriftStatusLabel:SetText(drift < 2 and "Drift Status: ✓ Perfect" or drift < 5 and "Drift Status: ⚠️ Minor"
            or drift < 10 and "Drift Status: ⚠️ Medium" or "Drift Status: 🚨 Critical")
    else
        ReplayStatusLabel:SetText(Data.LoopEnabled and "Status: ⏳ Resetting..." or "Status: Idle")
        ProgressLabel:SetText("Progress: 0%")
        DriftLabel:SetText("Drift: 0 studs")
        DriftStatusLabel:SetText("Drift Status: ✓ Perfect")
    end
    LoopCountLabel:SetText("Loops: " .. Data.LoopIteration)
end, "ParkourLabels"))

notify("V3 Loaded", "Perfect loop stability ready!", 5)
print("Parkour Recorder loaded, made by xsakyx for RenCore. Works in any game (small recording drift is possible).")
