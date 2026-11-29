-- RenHub Fisch — RenCore UNC-S v1
-- Independent fishing toggles (equip, cast, shake, reel, sell) and the reversible FPS booster.
-- Fishing methods live in Modules/Special/Fisch.lua and are kept exactly as designed.

if not game:IsLoaded() then game.Loaded:Wait() end

local Ren = loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("Fisch")
local RenLib = Ren.UI.Start(Session)
local FPSBoost, Game = Ren.ImportAll("Universal/FPSBoost", "Special/Fisch")

local VERSION = "2.1.0-renhub"
local State = {AutoCast = false, AutoShake = false, AutoReel = false, AutoSell = false, SellInterval = 300}

local statusControl, lastStatus
local function setStatus(message)
    message = tostring(message)
    if message == lastStatus then return end
    lastStatus = message
    if statusControl and statusControl.SetContent then pcall(statusControl.SetContent, statusControl, message) end
end

local Booster = Session:Give(FPSBoost.new({OnStatus = setStatus}))

local function setOption(key, value)
    State[key] = value == true
    if key == "AutoCast" and not value then Game.SetPrimaryInput(false) end
    if key == "AutoShake" and not value then Game.ResetShake() end
    if key == "AutoReel" and not value then Game.RestoreReel() end
    setStatus(key .. ": " .. (value and "ON" or "OFF"))
end

Game.Track(Session.Maid, function(kind) return State["Auto" .. kind] == true end)
Session:Give(function()
    Game.SetPrimaryInput(false)
    Game.RestoreReel()
end)

--==============================================================================
-- UI
--==============================================================================
local Icons = RenLib.Icons or {}
local Window = RenLib:CreateWindow({
    Name = "RenHub | Fisch", Width = 860, Height = 560, DisplayOrder = 1000, ShowUserProfile = true,
    ProfileUserId = Ren.LocalPlayer.UserId, ProfileSubtitle = "Updated fishing automation", ShowInfiniteYield = false,
    EnableGlobalSearch = false, EnableSidebarResize = true, SidebarMode = "Dynamic", MaterialMode = "Solid",
})

local FishingTab = Window:CreateTab({Name = "Fishing", Icon = Icons.Play})
local Automation = FishingTab:CreateSection({Name = "Automation", Side = "Left", Icon = Icons.Play})
local Selling = FishingTab:CreateSection({Name = "Selling", Side = "Left", Icon = Icons.Star or Icons.Info})
local Utility = FishingTab:CreateSection({Name = "Utilities", Side = "Right", Icon = Icons.Terminal or Icons.Info})

Automation:CreateToggle({Name = "Auto Equip Rod", Flag = "RenHubFischAutoEquip", Default = true, Callback = function(v) Game.Config.AutoEquip = v == true end})
Automation:CreateToggle({Name = "Auto Cast", Flag = "RenHubFischAutoCast", Default = false, Callback = function(v) setOption("AutoCast", v) end})
Automation:CreateToggle({Name = "Auto Shake", Flag = "RenHubFischAutoShake", Default = false, Callback = function(v) setOption("AutoShake", v) end})
Automation:CreateToggle({
    Name = "Auto Reel", Flag = "RenHubFischAutoReel", Default = false,
    Tooltip = "Patches the live internal reel width and lets the normal game reel finish.",
    Callback = function(v) setOption("AutoReel", v) end,
})

Selling:CreateToggle({
    Name = "Auto Sell Fish", Flag = "RenHubFischAutoSell", Default = false, Tooltip = "Uses only a verified sell-all remote.",
    Callback = function(v) setOption("AutoSell", v) end,
})
Selling:CreateSlider({
    Name = "Sell Interval (seconds)", Flag = "RenHubFischSellInterval", Min = 30, Max = 3600, Step = 30, Default = State.SellInterval,
    Callback = function(v) State.SellInterval = v end,
})
Selling:CreateButton({Name = "Sell All Now", Callback = function()
    task.spawn(function()
        local ok, result = Game.SellAll()
        if ok then setStatus("Sell-all request sent") else
            setStatus("Sell failed: " .. tostring(result))
            Game.Log("manual sell: " .. tostring(result))
        end
    end)
end})

Utility:CreateToggle({
    Name = "Aggressive FPS Booster", Flag = "RenHubFischFpsBooster", Default = false,
    Tooltip = "Reversibly reduces materials, textures, shadows, lights, effects, atmosphere, water, and render quality.",
    Callback = function(v) Booster:SetEnabled(v) end,
})
Utility:CreateParagraph({Title = "FPS booster", Content = "Aggressively lowers visual cost without deleting gameplay parts or changing collisions. Turning it off restores every captured property. Actual FPS gain depends on the device and current scene."})
statusControl = Utility:CreateParagraph({Title = "Status", Content = "Ready"})
Utility:CreateParagraph({Title = "Optimizations", Content = "Shared RenCore runtime, independent fishing toggles, event-aware shake discovery, cached rod classification, bounded reel-controller scans, cached remotes and session-managed cleanup."})

--==============================================================================
-- Automation loop (20 Hz)
--==============================================================================
local nextCast, lastShake = 0, 0
local nextSell = os.clock() + State.SellInterval
local lastError = ""

Session:Give(Ren.Every(0.05, function()
    local now = os.clock()
    if State.AutoCast or State.AutoShake or State.AutoReel then
        local ok, result = pcall(function()
            local rod
            if State.AutoCast then
                rod = Game.EquippedRod() or (Game.Config.AutoEquip and Game.EquipRod())
            end
            local reeling = State.AutoReel and Game.Reel() or false
            local button = not reeling and State.AutoShake and Game.ShakeButton(now) or nil

            if reeling then
                setStatus(Game.ReelPatched() and "Auto Reel: internal max bar active" or "Auto Reel: finding controller")
            elseif button and now - lastShake >= Game.Config.ShakeInterval then
                lastShake = now
                Game.ClickButton(button)
                setStatus("Auto Shake: activated")
            elseif State.AutoCast and rod and now >= nextCast and not Game.HasBobber(rod) then
                local castOk, castError = Game.Cast(function() return Session.Alive and State.AutoCast end)
                nextCast = now + Game.Config.CastInterval
                if not castOk then error(castError) end
                setStatus("Auto Cast: cast sent")
            end
        end)
        if not ok then
            local message = tostring(result)
            if message ~= lastError then
                Game.Log("fishing automation: " .. message)
                lastError = message
            end
            setStatus("Automation waiting: " .. message)
        else
            lastError = ""
        end
    end

    if State.AutoSell and now >= nextSell then
        nextSell = now + State.SellInterval
        local ok, result = Game.SellAll()
        if not ok then Game.Log("auto sell: " .. tostring(result)) end
    elseif not State.AutoSell then
        nextSell = now + State.SellInterval
    end
end, "FischLoop"))

Game.Log("started version " .. VERSION)
setStatus("Ready - each automation toggle works independently")
