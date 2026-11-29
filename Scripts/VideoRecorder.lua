--// Recorder Cinematic Script V3 — RenCore UNC-S v1
--// Freecam + Recording Mode + Physics Ghost + Smooth Keyframes + Curve Freecam

local Ren = loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("VideoRecorder")
local RenLib = Ren.UI.Start(Session)
local Freecam, HideGameUI, Cinematic = Ren.ImportAll("Universal/Freecam", "Universal/HideGameUI", "Universal/Cinematic")

local function Notify(title, text, duration)
    RenLib:Notify({Title = title or "Recorder", Content = text or "", Duration = duration or 4})
end

--==============================================================================
-- Features
--==============================================================================
local Cam = Session:Give(Freecam.new())
local UIHider = Session:Give(HideGameUI.new())
local AutoHideWhileRecording = false
local ResumeFreecam = false

local Shots = Session:Give(Cinematic.new({
    Enabled = true,
    Notify = function(text) Notify("Recorder", text, 3) end,
    BeforeTakeover = function()
        ResumeFreecam = Cam:IsEnabled()
        Cam:Disable()
    end,
    AfterPlayback = function()
        if ResumeFreecam then ResumeFreecam = false Cam:Enable() end
        Notify("Recorder", "Playback stopped.")
    end,
}))

local function returnCameraToPlayer()
    Shots:StopPlayback()
    Shots:FollowGhost(false)
    ResumeFreecam = false
    Cam:ReturnToPlayer()
end
Session:Give(returnCameraToPlayer)

local function setFreecam(on)
    if on then
        Shots:StopPlayback()
        Cam:Enable()
        Notify("Recorder", "Freecam enabled. Hold right click to look around.")
    elseif Cam:IsEnabled() then
        Cam:Disable()
        if not Shots:IsPlaying() and not Shots.Following then returnCameraToPlayer() end
        Notify("Recorder", "Freecam disabled.")
    end
end

local function setRecordingMode(on)
    if not Shots:SetRecordingMode(on) then return end
    if AutoHideWhileRecording then UIHider:SetEnabled(on) end
    Notify("Recording Mode", on and "Ghosts and keyframe labels are now invisible." or "Ghosts and keyframe labels are visible again.")
end

--==============================================================================
-- UI
--==============================================================================
local Window = RenLib:CreateWindow({Name = "Recorder Script V3", SidebarMode = "Dynamic", ShowUserProfile = true, EnableGlobalSearch = true})
local MainTab = Window:CreateTab({Name = "Main", Icon = 6034287594})
local RecordingTab = Window:CreateTab({Name = "Recording", Icon = 6026663699})
local GhostTab = Window:CreateTab({Name = "Physics Ghost", Icon = 6022668898})
local KeyframeTab = Window:CreateTab({Name = "Keyframes", Icon = 6034328955})
local CurveTab = Window:CreateTab({Name = "Curve Freecam", Icon = 6034925618})
local CleanupTab = Window:CreateTab({Name = "Cleanup", Icon = 6031094678})

-- Main
local Main = MainTab:CreateSection({Name = "Controls", Side = "Left"})
local FreecamToggle = Main:CreateToggle({Name = "Freecam", Default = false, Flag = "Recorder_FreecamToggle", Callback = setFreecam})
Main:CreateSlider({Name = "Freecam Speed", Min = 5, Max = 250, Step = 1, Default = 35, Flag = "Recorder_FreecamSpeed", Callback = function(v) Cam:Set("Speed", v) end})
Main:CreateSlider({Name = "Freecam Smoothness", Min = 1, Max = 40, Step = 1, Default = 12, Flag = "Recorder_FreecamSmoothness", Callback = function(v) Cam:Set("Smoothness", v) end})
Main:CreateSlider({Name = "Mouse Sensitivity", Min = 1, Max = 10, Step = 1, Default = 3, Flag = "Recorder_MouseSensitivity", Callback = function(v) Cam:Set("Sensitivity", v / 1000) end})
Main:CreateToggle({Name = "Desync/Sink Character Movement During Freecam", Default = true, Flag = "Recorder_DesyncMovement", Callback = function(v) Cam:Set("SinkMovement", v) end})
Main:CreateToggle({
    Name = "Hide Game UI", Default = false, Flag = "Recorder_HideUI",
    Callback = function(v)
        UIHider:SetEnabled(v)
        Notify("Recorder", v and "Game UI hidden." or "Game UI restored.")
    end,
})
Main:CreateToggle({Name = "Also Hide Roblox CoreGui", Default = true, Flag = "Recorder_HideCoreGui", Callback = function(v) UIHider:Set("CoreGui", v) end})
Main:CreateButton({Name = "Return Camera To Player", Callback = function()
    returnCameraToPlayer()
    pcall(FreecamToggle.Set, FreecamToggle, false)
end})

-- Recording
local Rec = RecordingTab:CreateSection({Name = "Controls", Side = "Left"})
Rec:CreateButton({Name = "Start Recording Mode", Callback = function() setRecordingMode(true) end})
Rec:CreateButton({Name = "Stop Recording Mode", Callback = function() setRecordingMode(false) end})
Rec:CreateKeyPicker({Name = "Toggle Recording Mode Keybind", Default = "R", Flag = "Recorder_ToggleRecordingKey", Mode = "Press",
    Callback = function() setRecordingMode(not Shots.RecordingMode) end})
Rec:CreateToggle({Name = "Auto Hide Game UI While Recording", Default = false, Flag = "Recorder_AutoHideUIRecording", Callback = function(v) AutoHideWhileRecording = v end})
Rec:CreateButton({Name = "Force Hide Ghosts", Callback = function() Shots:SetGhostsVisible(false) end})
Rec:CreateButton({Name = "Force Show Ghosts", Callback = function() Shots:SetGhostsVisible(true) end})

-- Physics ghost
local Ghost = GhostTab:CreateSection({Name = "Controls", Side = "Left"})
Ghost:CreateButton({Name = "Spawn Physics Ghost At Current Camera", Callback = function() Shots:SpawnGhost() end})
Ghost:CreateKeyPicker({Name = "Spawn Physics Ghost Keybind", Default = "G", Flag = "Recorder_SpawnGhostKey", Mode = "Press", Callback = function() Shots:SpawnGhost() end})
Ghost:CreateButton({Name = "Lock Ghost To Mouse Target", Callback = function() Shots:LockGhostToMouse() end})
Ghost:CreateKeyPicker({Name = "Lock Ghost Keybind", Default = "L", Flag = "Recorder_LockGhostKey", Mode = "Press", Callback = function() Shots:LockGhostToMouse() end})
Ghost:CreateToggle({
    Name = "Camera Follows Physics Ghost", Default = false, Flag = "Recorder_FollowGhost",
    Callback = function(v)
        if Shots:FollowGhost(v) and v then Notify("Recorder", "Camera now follows physics ghost.")
        elseif not v then Notify("Recorder", "Camera stopped following ghost.") end
    end,
})
Ghost:CreateToggle({Name = "Ghost Anchored", Default = true, Flag = "Recorder_GhostAnchored", Callback = function(v) if Shots.Ghost then Shots:SetGhostAnchored(v) end end})
Ghost:CreateButton({Name = "Delete Physics Ghost", Callback = function() Shots:DeleteGhost() Notify("Recorder", "Physics ghost deleted.") end})

-- Keyframes
local KF = KeyframeTab:CreateSection({Name = "Controls", Side = "Left"})
local function addKeyframe() Notify("Recorder", "Added keyframe #" .. Shots:AddKeyframe()) end
KF:CreateButton({Name = "Add Camera Keyframe", Callback = addKeyframe})
KF:CreateKeyPicker({Name = "Add Keyframe Keybind", Default = "K", Flag = "Recorder_AddKeyframeKey", Mode = "Press", Callback = addKeyframe})
KF:CreateSlider({Name = "Playback Time Per Segment", Min = 0.25, Max = 10, Step = 0.25, Default = 2.5, Flag = "Recorder_PlaybackSegmentTime", Callback = function(v) Shots:Set("SegmentTime", v) end})
KF:CreateToggle({Name = "Continuous Smooth Path", Default = true, Flag = "Recorder_SmoothPath", Callback = function(v) Shots:Set("SmoothPath", v) end})
KF:CreateToggle({Name = "Stop At Each Keyframe", Default = false, Flag = "Recorder_StopAtEachKeyframe", Callback = function(v) Shots:Set("StopAtEachKeyframe", v) end})
KF:CreateSlider({Name = "Stop Time At Keyframe", Min = 0, Max = 3, Step = 0.05, Default = 0.45, Flag = "Recorder_KeyframePause", Callback = function(v) Shots:Set("PauseTime", v) end})
KF:CreateToggle({Name = "Loop Playback", Default = false, Flag = "Recorder_PlaybackLoop", Callback = function(v) Shots:Set("Loop", v) end})
KF:CreateButton({Name = "Play Keyframes", Callback = function()
    local ok, err = Shots:Play()
    if not ok then Notify("Recorder", err, 3) return end
    Notify("Recorder", Shots:Get("StopAtEachKeyframe") and "Playing keyframes with stop-at-each-keyframe mode." or "Playing continuous smooth cinematic path.")
end})
KF:CreateButton({Name = "Stop Playback", Callback = function() Shots:StopPlayback() end})
KF:CreateInput({Name = "Jump To Keyframe Number", Placeholder = "Example: 1", Flag = "Recorder_JumpInput", Callback = function(text)
    local index = tonumber(text)
    if not index then return end
    if Shots:JumpTo(index) then Notify("Recorder", "Jumped to keyframe #" .. index) else Notify("Recorder", "Keyframe does not exist.", 3) end
end})
KF:CreateButton({Name = "Clear All Keyframes", Callback = function() Shots:ClearKeyframes() Notify("Recorder", "All keyframes cleared.") end})

-- Curve freecam
local Curve = CurveTab:CreateSection({Name = "Controls", Side = "Left"})
local function curveOn(fields, message)
    Cam:CaptureCurve()
    Cam:Set(fields)
    if not Cam:IsEnabled() then setFreecam(true) pcall(FreecamToggle.Set, FreecamToggle, true) end
    Notify("Curve Freecam", message)
end
Curve:CreateToggle({
    Name = "Enable Curve Freecam Stabilizer", Default = false, Flag = "Recorder_CurveEnabled",
    Callback = function(v)
        if v then curveOn({Curve = true}, "Enabled. Current position and angle captured.")
        else Cam:Set("Curve", false) Notify("Curve Freecam", "Disabled.") end
    end,
})
Curve:CreateButton({Name = "Capture Current Position + Angle", Callback = function() Cam:CaptureCurve() Notify("Curve Freecam", "Captured current X/Y/Z position and angle.") end})
Curve:CreateToggle({Name = "Lock Camera Angle", Default = true, Flag = "Recorder_CurveLockAngle", Callback = function(v)
    Cam:Set("LockAngle", v)
    if v then Cam:CaptureCurveAngle() end
end})
Curve:CreateToggle({Name = "Slider Mode: A/D Right-Left Only", Default = true, Flag = "Recorder_CurveSliderMode", Callback = function(v) Cam:Set("SliderMode", v) end})

for _, axis in ipairs({{"X", "X Axis", "Right", "Lock X", "Capture Current X", false}, {"Y", "Y Axis / Height", "Left", "Lock Y Height", "Capture Current Y Height", true},
    {"Z", "Z Axis", "Right", "Lock Z", "Capture Current Z", false}}) do
    local key = axis[1]
    local section = CurveTab:CreateSection({Name = axis[2], Side = axis[3]})
    section:CreateToggle({Name = axis[4], Default = axis[6], Flag = "Recorder_CurveLock" .. key, Callback = function(v)
        Cam:Set("Lock" .. key, v)
        if v then
            Cam:Set(key, workspace.CurrentCamera.CFrame.Position[key])
            Notify("Curve Freecam", "Locked " .. key .. " to current value.")
        end
    end})
    section:CreateButton({Name = axis[5], Callback = function()
        Cam:Set(key, workspace.CurrentCamera.CFrame.Position[key])
        Notify("Curve Freecam", "Captured current " .. key .. ".")
    end})
end

local Presets = CurveTab:CreateSection({Name = "Presets", Side = "Left"})
Presets:CreateButton({Name = "Car Side Shot Preset", Callback = function()
    curveOn({Curve = true, LockAngle = true, SliderMode = true, LockY = true, LockX = false, LockZ = false},
        "Preset active: locked height + locked angle + smooth A/D side movement.")
end})
Presets:CreateButton({Name = "Vertical Crane Shot Preset", Callback = function()
    curveOn({Curve = true, LockAngle = true, SliderMode = true, LockX = true, LockZ = true, LockY = false},
        "Preset active: X/Z locked, move up/down with E/Q or Space/Shift.")
end})

-- Cleanup
local Cleanup = CleanupTab:CreateSection({Name = "Controls", Side = "Left"})
Cleanup:CreateButton({Name = "Clean Runtime Only", Callback = function()
    Shots:StopPlayback()
    Shots:DeleteGhost()
    Shots:ClearKeyframes()
    Shots:SetRecordingMode(false)
    UIHider:Disable()
    returnCameraToPlayer()
    Notify("Recorder", "Recorder runtime cleaned.")
end})
Cleanup:CreateButton({Name = "Destroy Recorder Script", Callback = function() RenLib:Unload("script cleanup") end})

pcall(RenLib.LoadConfig, RenLib, "RecorderSettings")
Notify("Recorder V3 Loaded", "Recording mode, smooth path playback, and curve freecam are ready.", 5)
