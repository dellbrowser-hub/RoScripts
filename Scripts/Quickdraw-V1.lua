-- QuickDraw — FastCast Combat System — made by xsakyx for RenCore — UNC-S v1
-- Ballistic aimbot (velocity lead + bullet drop from the decompiled FastCast config),
-- dynamic crosshair impact dot, box ESP with health bars, blacklist.

local Ren = loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("Quickdraw")
local RenLib = Ren.UI.Start(Session)
local ESP, Aimbot, Crosshair, Game = Ren.ImportAll("Universal/ESP", "Universal/Aimbot", "Universal/Crosshair", "Special/Quickdraw")

local State = {
    ESPColor = Color3.fromRGB(255, 0, 0),
    Blacklist = {Enabled = false, Players = {}},
    IgnoreFriends = false,
    Ignored = {},
}
local function blacklistColor() return Game.Opposite(State.ESPColor) end
local function isBlacklisted(player)
    return State.Blacklist.Enabled and player ~= nil and table.find(State.Blacklist.Players, player.Name) ~= nil
end

--==============================================================================
-- Features
--==============================================================================
local Targets = Ren.Targets.Cache(Ren.Targets.Players())

local PlayerESP = Session:Give(ESP.new({
    GetTargets = Targets,
    Modes = {"Box", "Name", "Distance", "Health", "HealthBar"},
    BoxOutline = true,
    BoxThickness = 2,
    BoxTransparency = 0.2,
    TextSize = 13,
    HealthFormat = "{hp}",
    HealthTextPosition = "Bar",
    HealthColorMode = "Simple",
    DistanceFormat = "%dm",
    DistanceColor = Color3.new(1, 1, 1),
    DistanceFrom = "Character",
    MaxDistance = 1000,
    GetColor = function(target) return isBlacklisted(target.Player) and blacklistColor() or State.ESPColor end,
    GetInfo = function(target) return isBlacklisted(target.Player) and "[BLACKLISTED]" or nil end,
    GetEmphasis = function(target) return isBlacklisted(target.Player) and blacklistColor() or nil end,
}))

local Aim = Session:Give(Aimbot.new({
    GetTargets = Targets,
    Filter = function(target)
        if State.IgnoreFriends and Ren.IsFriend(target.Player) then return false end
        return not table.find(State.Ignored, target.Player.Name)
    end,
    TargetPart = {"Head"},
    GetAimPosition = function(_, part, camera) return Game.AimPoint(part, camera) end,
    FOV = 200,
    FOVThickness = 2,
    FOVSides = 100,
    FOVTransparency = 0.5,
    Smoothness = 0.5,
    WallCheck = true,
    MaxDistance = 500,
}))

local Cross = Session:Give(Crosshair.new({Dynamic = true, GetPredictionPoint = Game.ImpactPoint}))

--==============================================================================
-- UI
--==============================================================================
local AimbotToggleKeybind = RenLib:RegisterKeybind({Name = "Aimbot Toggle", Default = "V", Flag = "QuickdrawAimbotKey", Mode = "Press"})
local ESPToggleKeybind = RenLib:RegisterKeybind({Name = "ESP Toggle", Default = "B", Flag = "QuickdrawESPKey", Mode = "Press"})
local CrosshairToggleKeybind = RenLib:RegisterKeybind({Name = "Crosshair Toggle", Default = "N", Flag = "QuickdrawCrosshairKey", Mode = "Press"})

local Window = RenLib:CreateWindow({Name = "FastCast Combat System", SidebarMode = "Dynamic", ShowUserProfile = true, EnableGlobalSearch = true})
local Controls = {}

local AimbotTab = Window:CreateTab({Name = "Aimbot", Icon = 6031154871})
local AimMain = AimbotTab:CreateSection({Name = "Main Controls", Side = "Left"})
Controls.Aimbot = AimMain:CreateToggle({
    Name = "Enable Aimbot", Default = false, Flag = "Aimbot",
    Callback = function(v)
        Aim:SetEnabled(v)
        if v then RenLib:Notify({Title = "Aimbot Enabled", Content = "Fast targeting active!", Duration = 3, Image = 4483362458}) end
    end,
})

local AimSettings = AimbotTab:CreateSection({Name = "Settings", Side = "Right"})
AimSettings:CreateToggle({Name = "Visibility Check", Default = true, Flag = "VisCheck", Callback = function(v) Aim:Set("WallCheck", v) end})
AimSettings:CreateToggle({Name = "Ignore Friends", Default = false, Flag = "IgnoreFriends", Callback = function(v) State.IgnoreFriends = v end})
AimSettings:CreateDropdown({
    Name = "Target Part", Values = {"Head", "HumanoidRootPart", "UpperTorso"}, Default = "Head", Multi = false, Flag = "TargetPart",
    Callback = function(v) Aim:Set("TargetPart", {v}) end,
})
AimSettings:CreateSlider({Name = "FOV Size", Min = 50, Max = 500, Step = 10, Default = 200, Flag = "FOV", Callback = function(v) Aim:Set("FOV", v) end})
AimSettings:CreateSlider({Name = "Smoothness (Higher = Faster)", Min = 0.1, Max = 1, Step = 0.05, Default = 0.5, Flag = "Smooth", Callback = function(v) Aim:Set("Smoothness", v) end})
AimSettings:CreateSlider({Name = "Prediction", Min = 0, Max = 0.3, Step = 0.01, Default = 0.13, Flag = "Pred", Callback = function(v) Game.Config.Prediction = v end})

local IgnoreSection = AimbotTab:CreateSection({Name = "Ignore List", Side = "Left"})
local IgnoreDropdown = IgnoreSection:CreateDropdown({
    Name = "Players to Ignore", Values = Ren.PlayerNames(), Default = {}, Multi = true, Flag = "Ignore",
    Callback = function(selection) State.Ignored = Ren.UI.Selected(selection) end,
})
IgnoreSection:CreateButton({Name = "Refresh Player List", Callback = function() IgnoreDropdown:Refresh(Ren.PlayerNames()) end})

local CrosshairTab = Window:CreateTab({Name = "Crosshair", Icon = 6034328955})
local CrossSection = CrosshairTab:CreateSection({Name = "Crosshair Controls", Side = "Left"})
Controls.Crosshair = CrossSection:CreateToggle({Name = "Enable Crosshair", Default = false, Flag = "Crosshair", Callback = function(v) Cross:SetEnabled(v) end})
CrossSection:CreateToggle({Name = "Dynamic Prediction", Default = true, Flag = "DynamicCross", Callback = function(v) Cross:Set("Dynamic", v) end})
CrossSection:CreateLabel("Dynamic prediction shows where")
CrossSection:CreateLabel("your bullet will land (yellow dot)")

local ESPTab = Window:CreateTab({Name = "ESP", Icon = 6034316009})
local ESPControls = ESPTab:CreateSection({Name = "ESP Controls", Side = "Left"})
Controls.ESP = ESPControls:CreateToggle({Name = "Enable ESP", Default = false, Flag = "ESP", Callback = function(v) PlayerESP:SetEnabled(v) end})
local ESPSettings = ESPTab:CreateSection({Name = "Settings", Side = "Right"})
ESPSettings:CreateToggle({Name = "Show Names", Default = true, Flag = "Names", Callback = function(v) PlayerESP:Set("Name", v) end})
ESPSettings:CreateToggle({Name = "Show Distance", Default = true, Flag = "Dist", Callback = function(v) PlayerESP:Set("Distance", v) end})
ESPSettings:CreateToggle({Name = "Show Health", Default = true, Flag = "Health", Callback = function(v) PlayerESP:Set({Health = v, HealthBar = v}) end})
ESPSettings:CreateColorPicker({Name = "ESP Color", Default = State.ESPColor, Flag = "ESPColor", Callback = function(v) State.ESPColor = v end})
ESPSettings:CreateButton({Name = "Refresh ESP", Callback = function() PlayerESP:Clear() end})

local BlacklistTab = Window:CreateTab({Name = "Blacklist", Icon = 6031094678})
local BlacklistSection = BlacklistTab:CreateSection({Name = "Blacklist System", Side = "Left"})
BlacklistSection:CreateLabel("Blacklisted players show in")
BlacklistSection:CreateLabel("opposite color with extra box")
BlacklistSection:CreateToggle({Name = "Enable Blacklist", Default = false, Flag = "Blacklist", Callback = function(v) State.Blacklist.Enabled = v end})
local BlacklistDropdown = BlacklistSection:CreateDropdown({
    Name = "Select Players", Values = Ren.PlayerNames(), Default = {}, Multi = true, Flag = "BlacklistPlayers",
    Callback = function(selection) State.Blacklist.Players = Ren.UI.Selected(selection) end,
})
BlacklistSection:CreateButton({Name = "Refresh List", Callback = function() BlacklistDropdown:Refresh(Ren.PlayerNames()) end})

local ColorsSection = BlacklistTab:CreateSection({Name = "Colors", Side = "Right"})
local ColorLabel1 = ColorsSection:CreateLabel("ESP: RGB(255, 0, 0)")
local ColorLabel2 = ColorsSection:CreateLabel("Blacklist: RGB(0, 255, 255)")
local function rgb(c) return ("RGB(%d, %d, %d)"):format(math.floor(c.R * 255), math.floor(c.G * 255), math.floor(c.B * 255)) end

local StatsTab = Window:CreateTab({Name = "Stats", Icon = 6034287594})
local PerfSection = StatsTab:CreateSection({Name = "Performance", Side = "Left"})
local FPSLabel = PerfSection:CreateLabel("FPS: 0")
local FrameLabel = PerfSection:CreateLabel("Frame Time: 0ms")
local AimStats = StatsTab:CreateSection({Name = "Aimbot", Side = "Right"})
local TargetLabel = AimStats:CreateLabel("Target: None")
local DistLabel = AimStats:CreateLabel("Distance: 0m")

local frames, frameTime = 0, 0
Session:Give(Ren.Step(function(dt) frames += 1 frameTime = dt * 1000 end, {Name = "QuickdrawFPS"}))
local lastFPS = os.clock()
Session:Give(Ren.Every(0.5, function()
    local now = os.clock()
    FPSLabel:SetText("FPS: " .. math.floor(frames / math.max(now - lastFPS, 0.001)))
    frames, lastFPS = 0, now
    FrameLabel:SetText(("Frame Time: %.1fms"):format(frameTime))
    local target = Aim:GetTarget()
    local root = Ren.LocalRoot()
    if target and Aim:IsEnabled() then
        TargetLabel:SetText("Target: " .. target.Name)
        DistLabel:SetText("Distance: " .. (root and math.floor((target.Root.Position - root.Position).Magnitude) or 0) .. "m")
    else
        TargetLabel:SetText("Target: None")
        DistLabel:SetText("Distance: 0m")
    end
    ColorLabel1:SetText("ESP: " .. rgb(State.ESPColor))
    ColorLabel2:SetText("Blacklist: " .. rgb(blacklistColor()))
end, "QuickdrawStats"))

local SettingsTab = Window:CreateTab({Name = "Settings", Icon = 6031280882})
local InfoSection = SettingsTab:CreateSection({Name = "Information", Side = "Left"})
for _, line in ipairs({"FastCast Combat System", "Optimized for realistic games", "", "Features:", "✓ Fast Aimbot (No Priority)",
    "✓ Only targets players in FOV", "✓ Bullet drop compensation", "✓ Dynamic crosshair prediction", "✓ Box ESP with health bars", "✓ Blacklist system"}) do
    InfoSection:CreateLabel(line)
end
local ControlSection = SettingsTab:CreateSection({Name = "Controls", Side = "Right"})
ControlSection:CreateButton({Name = "Disable All", Callback = function()
    for _, control in pairs(Controls) do pcall(control.Set, control, false) end
    Aim:Disable() Cross:Disable() PlayerESP:Disable()
    State.Blacklist.Enabled = false
end})
ControlSection:CreateButton({Name = "Destroy GUI", Callback = function() RenLib:Unload("script cleanup") end})

local function bindToggle(keybind, feature, control)
    Session:Give(Ren.Input.Bind(keybind, {Library = RenLib, Press = function()
        local value = not feature:IsEnabled()
        pcall(control.Set, control, value)
        if feature:IsEnabled() ~= value then feature:SetEnabled(value) end
    end}))
end
bindToggle(AimbotToggleKeybind, Aim, Controls.Aimbot)
bindToggle(ESPToggleKeybind, PlayerESP, Controls.ESP)
bindToggle(CrosshairToggleKeybind, Cross, Controls.Crosshair)

RenLib:Notify({Title = "Combat System Loaded", Content = "FastCast optimized!", Duration = 5, Image = 4483362458})
print("QuickDraw script loaded, made by xsakyx for RenCore.")
