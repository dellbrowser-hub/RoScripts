-- Parkour Recorder — made by xsakyx for RenCore — UNC-S v1
-- Works in any game: record a run from Point A to Point B, replay it once or in a loop with drift correction.

local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("ParkourRecorder")
Ren.UI.Warmup()
local PathRecorder = Ren.Import("Universal/PathRecorder")
local RenLib = Ren.UI.Start(Session)

local function notify(title, content, kind) RenLib:Notify({Title = title, Content = content, Duration = 3, Type = kind}) end

local Recorder = Session:Give(PathRecorder.new({
    Enabled = true,
    OnRecordingComplete = function(frames, fps) notify("Recording complete", ("%d frames @ %d FPS"):format(frames, math.floor(fps)), "Success") end,
}))
local Data = Recorder.Data

local Window = RenLib:CreateWindow({Name = "Parkour Recorder", Subtitle = "Record · Replay · Loop"})

-- Path
local PathTab = Window:CreateTab({Name = "Path", Icon = "Layers"})
local Points = PathTab:CreateSection({Name = "Points", Side = "Left"})
local PointA = Points:CreateButton({Name = "Set Point A (here)", Callback = function()
    local root = Ren.LocalRoot()
    if root then Recorder:SetPointA(root.Position) notify("Point A", "Start saved", "Success") end
end})
local PointB = Points:CreateButton({Name = "Set Point B (here)", Callback = function()
    local root = Ren.LocalRoot()
    if root then Recorder:SetPointB(root.Position) notify("Point B", "Finish saved", "Success") end
end})
Points:CreateButton({Name = "Clear Points", Callback = function() Recorder:ClearPoints() notify("Points", "Cleared") end})
Points:CreateButton({Name = "Go To Point A", Callback = function() if not Recorder:TeleportTo(Data.PointA) then notify("Point A", "Not set", "Warning") end end})
Points:CreateButton({Name = "Go To Point B", Callback = function() if not Recorder:TeleportTo(Data.PointB) then notify("Point B", "Not set", "Warning") end end})

local Record = PathTab:CreateSection({Name = "Recording", Side = "Right"})
Record:CreateButton({Name = "Start Recording", Primary = true, Callback = function()
    if Data.Replaying or Data.LoopEnabled then notify("Recording", "Stop the replay first", "Warning") return end
    local ok, err = Recorder:StartRecording()
    if ok then notify("Recording", "Follow the green marker to Point B") else notify("Recording", err, "Warning") end
end})
Record:CreateButton({Name = "Stop Recording", Callback = function()
    if Data.Recording then Recorder:StopRecording() notify("Recording", Data.TotalFrames .. " frames saved") end
end})
Record:CreateButton({Name = "Delete Recording", Confirm = "Click again to delete", Callback = function()
    if Recorder:ClearRecording() then notify("Recording", "Deleted") else notify("Recording", "Stop everything first", "Warning") end
end})

-- Replay
local ReplayTab = Window:CreateTab({Name = "Replay", Icon = "Play"})
local Replay = ReplayTab:CreateSection({Name = "Replay", Side = "Left"})
local LoopToggle
LoopToggle = Replay:CreateToggle({Name = "Loop Replay", Default = false, Flag = "ReplayLoop", Callback = function(on)
    if on then
        local ok, err = Recorder:SetLoop(true)
        if not ok then notify("Loop", err, "Warning") task.defer(function() pcall(LoopToggle.Set, LoopToggle, false, true) end) end
    elseif Data.LoopEnabled then
        Recorder:SetLoop(false)
        notify("Loop", Data.LoopIteration .. " loops completed")
    end
end})
Replay:CreateButton({Name = "Replay Once", Primary = true, Callback = function()
    if #Data.Frames == 0 then notify("Replay", "Record a path first", "Warning") return end
    if Data.Recording or Data.LoopEnabled then notify("Replay", "Stop recording / loop first", "Warning") return end
    task.spawn(Recorder.StartReplay, Recorder)
end})
Replay:CreateButton({Name = "Stop", Callback = function() Recorder:EmergencyStop() pcall(LoopToggle.Set, LoopToggle, false, true) end})

local Tuning = ReplayTab:CreateSection({Name = "Tuning", Side = "Right"})
Ren.UI.Slider(Tuning, Recorder, "MaxDrift", {Name = "Hard Reset Drift", Description = "Snap back to the path beyond this distance",
    Min = 10, Max = 30, Default = 15, Suffix = " studs"})
Ren.UI.Check(Tuning, Recorder, "Debug", {Name = "Debug Output", Description = "Prints corrections to the console"})

-- Live stats on Home
local Live = Window:CreateDashboard({}):AddCard({Name = "Recorder"})
local StatusMetric = Live:CreateMetric({Name = "Status", Value = "Idle"})
local FramesMetric = Live:CreateMetric({Name = "Frames", Value = "0"})
local ProgressMetric = Live:CreateMetric({Name = "Progress", Value = "-"})
local DriftMetric = Live:CreateMetric({Name = "Drift", Value = "-"})
Session:Give(Ren.Every(0.2, function()
    local status = Data.Recording and "Recording" or Data.Replaying and ("Replaying" .. (Data.LoopEnabled and (" · loop " .. Data.LoopIteration) or ""))
        or Data.LoopEnabled and "Resetting" or "Idle"
    StatusMetric:SetValue(status)
    FramesMetric:SetValue(tostring(Data.Recording and #Data.Frames or Data.TotalFrames))
    if Data.Replaying then
        ProgressMetric:SetValue(("%d%%"):format(Data.TotalFrames > 0 and math.floor(Data.FrameIndex / Data.TotalFrames * 100) or 0))
        DriftMetric:SetValue(("%.1f studs"):format(Recorder:CurrentDrift()))
    else
        ProgressMetric:SetValue("-")
        DriftMetric:SetValue("-")
    end
    pcall(PointA.SetName, PointA, Data.PointA and "Point A ✓ (set again)" or "Set Point A (here)")
    pcall(PointB.SetName, PointB, Data.PointB and "Point B ✓ (set again)" or "Set Point B (here)")
end, "ParkourStats"))
