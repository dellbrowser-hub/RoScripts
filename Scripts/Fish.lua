-- RenHub Fisch — RenCore UNC-S v1
-- Independent fishing toggles (equip, cast, shake, reel, sell) and the reversible FPS booster.
-- Fishing methods live in Modules/Special/Fisch.lua.

if not game:IsLoaded() then game.Loaded:Wait() end

local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("Fisch")
Ren.UI.Warmup()
local FPSBoost, Game = Ren.ImportAll("Universal/FPSBoost", "Special/Fisch")
local RenLib = Ren.UI.Start(Session)

local State = {AutoCast = false, AutoShake = false, AutoReel = false, AutoSell = false, SellInterval = 300}

local Window = RenLib:CreateWindow({Name = "RenHub | Fisch", Subtitle = "Fishing automation"})
local Fishing = Window:CreateTab({Name = "Fishing", Icon = "Play"})
local Automation = Fishing:CreateSection({Name = "Automation", Side = "Left"})
local Selling = Fishing:CreateSection({Name = "Selling", Side = "Left"})
local Output = Fishing:CreateSection({Name = "Log", Side = "Right"})
local Console = Output:CreateLogConsole({MaxLines = 150})
Game.Log = function(message) Console:Log(tostring(message)) end
Session:Give(function() Game.Log = function(message) warn("[RenHub Fisch] " .. tostring(message)) end end)

local Live = Window:CreateDashboard({}):AddCard({Name = "Fisch"})
local StatusMetric = Live:CreateMetric({Name = "Status", Value = "Ready"})
local CastMetric = Live:CreateMetric({Name = "Casts", Value = "0"})
local casts, lastStatus = 0, nil
local function status(message)
    if message == lastStatus then return end
    lastStatus = message
    StatusMetric:SetValue(message)
end

local Booster = Session:Give(FPSBoost.new({OnStatus = function(text) Console:Info(text) end}))

local function option(key, value)
    State[key] = value == true
    if key == "AutoCast" and not value then Game.SetPrimaryInput(false) end
    if key == "AutoShake" and not value then Game.ResetShake() end
    if key == "AutoReel" and not value then Game.RestoreReel() end
end

Game.Track(Session.Maid, function(kind) return State["Auto" .. kind] == true end)
Session:Give(function() Game.SetPrimaryInput(false) Game.RestoreReel() end)

Automation:CreateToggle({Name = "Auto Equip Rod", Default = true, Flag = "RenHubFischAutoEquip", Callback = function(v) Game.Config.AutoEquip = v end})
local CastToggle = Automation:CreateToggle({Name = "Auto Cast", Default = false, Flag = "RenHubFischAutoCast", Callback = function(v) option("AutoCast", v) end})
Ren.UI.Group(Automation, CastToggle):CreateSlider({Name = "Cast Power", Min = 10, Max = 100, Suffix = "%", Default = 100, Flag = "RenHubFischCastPower",
    Callback = function(v) Game.Config.CastPower = v end})
Automation:CreateToggle({Name = "Auto Shake", Default = false, Flag = "RenHubFischAutoShake", Callback = function(v) option("AutoShake", v) end})
Automation:CreateToggle({Name = "Auto Reel", Description = "Widens the live reel bar and lets the game finish the reel", Default = false,
    Flag = "RenHubFischAutoReel", Callback = function(v) option("AutoReel", v) end})

local SellToggle = Selling:CreateToggle({Name = "Auto Sell", Description = "Only uses a sell-all remote", Default = false, Flag = "RenHubFischAutoSell",
    Callback = function(v) option("AutoSell", v) end})
Ren.UI.Group(Selling, SellToggle):CreateSlider({Name = "Sell Interval", Min = 30, Max = 3600, Step = 30, Suffix = " s", Default = State.SellInterval,
    Flag = "RenHubFischSellInterval", Callback = function(v) State.SellInterval = v end})
Selling:CreateButton({Name = "Sell All Now", Callback = function()
    task.spawn(function()
        local ok, err = Game.SellAll()
        if ok then Console:Success("Sell-all sent") else Console:Error("Sell failed: " .. tostring(err)) end
    end)
end})

local Utility = Window:CreateTab({Name = "Performance", Icon = "Settings"})
Booster:Controls(Utility:CreateSection({Name = "FPS Booster", Side = "Left"}), {Name = "Aggressive FPS Booster",
    Description = "Lowers materials, textures, shadows, lights and effects. Turning it off restores everything."})

--==============================================================================
-- Automation loop (20 Hz)
--==============================================================================
local nextCast, lastShake, lastError = 0, 0, ""
local nextSell = os.clock() + State.SellInterval

Session:Give(Ren.Every(0.05, function()
    local now = os.clock()
    if State.AutoCast or State.AutoShake or State.AutoReel then
        local ok, err = pcall(function()
            local rod = State.AutoCast and (Game.EquippedRod() or (Game.Config.AutoEquip and Game.EquipRod())) or nil
            local reeling = State.AutoReel and Game.Reel() or false
            local button = not reeling and State.AutoShake and Game.ShakeButton(now) or nil
            if reeling then
                status(Game.ReelPatched() and "Reeling (max bar)" or "Reeling (finding controller)")
            elseif button and now - lastShake >= Game.Config.ShakeInterval then
                lastShake = now
                Game.ClickButton(button)
                status("Shaking")
            elseif State.AutoCast and rod and now >= nextCast and not Game.HasBobber(rod) then
                local castOk, castError = Game.Cast(function() return Session.Alive and State.AutoCast end)
                nextCast = now + Game.Config.CastInterval
                if not castOk then error(castError, 0) end
                casts += 1
                CastMetric:SetValue(tostring(casts))
                status("Waiting for a bite")
            end
        end)
        if not ok then
            local message = tostring(err)
            if message ~= lastError then Console:Warn(message) lastError = message end
            status("Waiting: " .. message)
        else
            lastError = ""
        end
    end
    if State.AutoSell and now >= nextSell then
        nextSell = now + State.SellInterval
        local ok, err = Game.SellAll()
        if ok then Console:Success("Auto sell sent") else Console:Error("Auto sell: " .. tostring(err)) end
    elseif not State.AutoSell then
        nextSell = now + State.SellInterval
    end
end, "FischLoop"))

Console:Info("Ready - each toggle works on its own")
