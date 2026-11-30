-- Hollow Point v6.0 — made by xsakyx for RenCore — UNC-S v1
-- ESP (corner boxes, team colors), sticky recoil-lock aimbot, night vision (100k studs) and Watch Mode
-- (who is aiming at me). The engine lives in Modules/Special/HollowPoint.lua.

local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("HollowPoint")
Ren.UI.Warmup()
local Game = Ren.Import("Special/HollowPoint")
local Library = Ren.UI.Start(Session)
local E = Game.new(Library, Session)
local Cfg, ESP, ESPMgr, Aim, NV, Watch = E.Cfg, E.ESP, E.ESPMgr, E.Aim, E.NV, E.Watch

local Win = Library:CreateWindow({ Name = "Hollow Point" })

-- ─── TAB: ESP ────────────────────────────────────────────────────────
local tESP  = Win:CreateTab({ Name="ESP", Emoji="👁️" })
local sEGen = tESP:CreateSection({ Name="General",      Side="Left"  })
local sEInf = tESP:CreateSection({ Name="Info Display", Side="Right" })

sEGen:CreateToggle({ Name="Enable ESP", Default=false, Flag="esp_on",
    Callback=function(v)
        Cfg.ESP.Enabled=v
        if v then ESPMgr.Start() else ESPMgr.Stop(); ESP.Clear() end
    end })
sEGen:CreateToggle({ Name="Ignore Teammates", Default=false, Flag="esp_tm",
    Callback=function(v) Cfg.ESP.IgnoreTeammates=v; ESPMgr.Refresh() end })

sEInf:CreateToggle({ Name="Show Username", Default=true,  Flag="esp_nm",
    Callback=function(v) Cfg.ESP.ShowName=v end })
sEInf:CreateToggle({ Name="Show Health",   Default=true,  Flag="esp_hp",
    Callback=function(v) Cfg.ESP.ShowHealth=v end })
sEInf:CreateToggle({ Name="Show Distance", Default=true,  Flag="esp_ds",
    Callback=function(v) Cfg.ESP.ShowDistance=v end })

-- ─── TAB: AIMBOT ─────────────────────────────────────────────────────
local tAim  = Win:CreateTab({ Name="Aimbot", Emoji="🎯" })
local sASet = tAim:CreateSection({ Name="Settings", Side="Left"  })
local sAFov = tAim:CreateSection({ Name="FOV",      Side="Right" })

sASet:CreateToggle({ Name="Enable Aimbot", Default=false, Flag="aim_on",
    Callback=function(v)
        Cfg.Aimbot.Enabled=v
        if v then Aim.Start() else Aim.Stop(); Aim.Start() end
    end })
sASet:CreateDropdown({ Name="Aim Target",
    Values={"Head","Torso","HumanoidRootPart","Left Arm","Right Arm","Left Leg","Right Leg"},
    Default="Head", Flag="aim_pt",
    Callback=function(v) Cfg.Aimbot.Target=v end })
sASet:CreateSlider({ Name="Smoothness  (1=Instant | 20=Smooth)",
    Min=1, Max=20, Default=8, Flag="aim_sm",
    Callback=function(v) Cfg.Aimbot.Smoothness = 1/math.max(v,1) end })
sASet:CreateSlider({ Name="Sticky Radius  (px — recoil-lock zone)",
    Min=5, Max=80, Default=30, Flag="aim_sr",
    Callback=function(v) Cfg.Aimbot.StickyRadius=v end })
sASet:CreateToggle({ Name="Target Prediction",  Default=true,  Flag="aim_pr",
    Callback=function(v) Cfg.Aimbot.Prediction=v end })
sASet:CreateToggle({ Name="Ignore Teammates",   Default=true,  Flag="aim_tm",
    Callback=function(v) Cfg.Aimbot.IgnoreTeammates=v end })
sASet:CreateToggle({ Name="Wall Check",         Default=false, Flag="aim_wc",
    Callback=function(v) Cfg.Aimbot.WallCheck=v end })

sAFov:CreateToggle({ Name="Show FOV Circle", Default=true, Flag="aim_fv",
    Callback=function(v)
        Cfg.Aimbot.FOVVisible=v
        if Aim._fov then Aim._fov.Visible = v and Cfg.Aimbot.Enabled end
    end })
sAFov:CreateSlider({ Name="FOV Radius", Min=20, Max=500, Default=120, Flag="aim_fr",
    Callback=function(v)
        Cfg.Aimbot.FOVRadius=v
        if Aim._fov then Aim._fov.Radius=v end
    end })

-- ─── TAB: NIGHT VISION ───────────────────────────────────────────────
local tNV   = Win:CreateTab({ Name="Night Vision", Emoji="🌙" })
local sNSet = tNV:CreateSection({ Name="Settings", Side="Left"  })

sNSet:CreateToggle({ Name="Enable Night Vision", Default=false, Flag="nv_on",
    Callback=function(v) if v then NV.Enable() else NV.Disable() end end })
sNSet:CreateSlider({ Name="Head Light Brightness", Min=1, Max=5, Default=1, Flag="nv_br",
    Callback=function(v) NV.SetIntensity(v) end })
-- Range is locked at 100,000 studs (config default).
-- Adjusting it via slider is intentionally omitted — any value below 100k
-- would reduce visibility at range which is the opposite of what's wanted.

-- ─── TAB: WATCH MODE ─────────────────────────────────────────────────
local tWatch = Win:CreateTab({ Name="Watch Mode", Emoji="🔴" })
local sWMain = tWatch:CreateSection({ Name="Detection", Side="Left"  })
local sWVis  = tWatch:CreateSection({ Name="Visuals",   Side="Right" })

sWMain:CreateToggle({ Name="Enable Watch Mode", Default=false, Flag="watch_on",
    Callback=function(v)
        Cfg.Watch.Enabled=v
        if v then Watch.Start() else Watch.Stop() end
    end })
sWMain:CreateSlider({ Name="Detection Angle  (higher=wider cone)",
    Min=50, Max=99, Default=85, Flag="watch_dot",
    Callback=function(v) Cfg.Watch.ThreatDot=v/100 end })
sWMain:CreateSlider({ Name="Indicator Duration  (sec)",
    Min=1, Max=6, Default=3, Flag="watch_exp",
    Callback=function(v) Cfg.Watch.ExpireTime=v end })

sWVis:CreateToggle({ Name="Show Arrows", Default=true, Flag="watch_arr",
    Callback=function(v) Cfg.Watch.ArrowEnabled=v end })
sWVis:CreateSlider({ Name="Look Radius  (px from screen center)",
    Min=30, Max=200, Default=100, Flag="watch_lr",
    Callback=function(v) Cfg.Watch.LookRadius=v end })

-- ─── TAB: SETTINGS ───────────────────────────────────────────────────
local tSet  = Win:CreateTab({ Name="Settings", Emoji="⚙️" })
local sSESP = tSet:CreateSection({ Name="ESP Appearance",  Side="Left"  })
local sSCtl = tSet:CreateSection({ Name="Script Controls", Side="Right" })

sSESP:CreateSlider({ Name="Text Size",     Min=9, Max=20, Default=13, Flag="set_ts",
    Callback=function(v) Cfg.ESP.TextSize=v end })
sSESP:CreateSlider({ Name="Box Thickness", Min=1, Max=4,  Default=2,  Flag="set_bt",
    Callback=function(v) Cfg.ESP.BoxThickness=v end })

sSCtl:CreateButton({ Name="Unload Script",
    Callback=function()
        ESPMgr.Stop(); ESP.Clear()
        Aim.Stop(); NV.Disable(); Watch.Stop()
        Library:Unload()
    end })

-- ══════════════════════════════════════════════════════════════════════
-- [14] STARTUP
-- ══════════════════════════════════════════════════════════════════════
Aim.Start()   -- standby: FOV circle rendered immediately

Library:Notify({
    Title    = "Hollow Point",
    Content  = "v6.0 loaded! Press K to toggle UI.",
    Emoji    = "💀",
    Duration = 4,
})

