-- Criminality Helper — made by xsakyx for RenCore — UNC-S v1
-- Player ESP (corner box, skeleton, identity, health, highlight), vault / register / crate ESP,
-- aim assist with adaptive prediction, friends / blacklist, lockpick magnifier, doors, instant interact,
-- money pickup and an FPS booster. The engine lives in Modules/Special/Criminality.lua.

local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("Criminality")
Ren.UI.Warmup()
local Game = Ren.Import("Special/Criminality")
local RenLib = Ren.UI.Start(Session)

local Runtime = Game.new(RenLib)
Session:Give(function() Runtime:Destroy() end)

local Players = Ren.Services.Players
local LocalPlayer = Ren.LocalPlayer
local Config, Lists, Aim, Utility = Runtime.Config, Runtime.Lists, Runtime.Aim, Runtime.Utility

local function notify(title, content, duration)
    pcall(function() RenLib:Notify({Title = title, Content = content, Duration = duration or 3}) end)
end

-- UI: Visuals, Combat, Players, and Utility. Shortcuts are visible/rebindable.
local UI = {Controls = {}}
Runtime.UI = UI

function UI:GetLivePlayerNames()
    local names = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            table.insert(names, player.Name)
        end
    end
    table.sort(names, function(a, b)
        return string.lower(a) < string.lower(b)
    end)
    if #names == 0 then
        table.insert(names, "<no players>")
    end
    return names
end

function UI:RefreshLists()
    if self.FriendList then
        self.FriendList:SetItems(Lists:GetFriendItems())
    end
    if self.BlacklistList then
        self.BlacklistList:SetItems(Lists:GetBlacklistItems())
    end
    local live = self:GetLivePlayerNames()
    if self.FriendDropdown then
        self.FriendDropdown:Refresh(live, true)
    end
    if self.BlacklistDropdown then
        self.BlacklistDropdown:Refresh(live, true)
    end
end

function UI:Build()
    local window = RenLib:CreateWindow({
        Name = "Criminality Helper v" .. Runtime.Version,
        SidebarMode = "Dynamic",
        ShowUserProfile = true,
        ProfileUserId = LocalPlayer.UserId,
        ProfileSubtitle = "Criminality runtime",
        EnableGlobalSearch = true,
        BeforeRelaunch = function()
            Runtime:Destroy()
        end,
    })
    self.Window = window

    window:CreateTabCategory("Gameplay")
    local visualsTab = window:CreateTab({Name = "Visuals", Icon = 6034316009})
    local combatTab = window:CreateTab({Name = "Combat", Icon = 6031154871})
    local playersTab = window:CreateTab({Name = "Players", Icon = 6022668898})
    local utilityTab = window:CreateTab({Name = "Utility", Icon = RenLib.Icons.Settings or 6031280882})

    local playerEsp = visualsTab:CreateSection({Name = "Player ESP", Side = "Left"})
    local playerColors = visualsTab:CreateSection({Name = "Player colors", Side = "Right"})
    local worldEsp = visualsTab:CreateSection({Name = "World ESP", Side = "Left"})
    local worldColors = visualsTab:CreateSection({Name = "World colors", Side = "Right"})

    self.Controls.ESP = playerEsp:CreateToggle({
        Name = "Player ESP",
        Flag = "CrimESP",
        Default = Config.ESP.Enabled,
        Callback = function(value)
            Config.ESP.Enabled = value
        end,
    })
    playerEsp:CreateToggle({
        Name = "Skeleton",
        Flag = "CrimSkeleton",
        Default = Config.ESP.Skeleton,
        Callback = function(value)
            Config.ESP.Skeleton = value
        end,
    })
    playerEsp:CreateToggle({
        Name = "Character highlight",
        Flag = "CrimHighlight",
        Default = Config.ESP.Highlight,
        Callback = function(value)
            Config.ESP.Highlight = value
        end,
    })
    playerEsp:CreateToggle({
        Name = "Show health",
        Flag = "CrimHealth",
        Default = Config.ESP.ShowHealth,
        Callback = function(value)
            Config.ESP.ShowHealth = value
        end,
    })
    playerEsp:CreateToggle({
        Name = "Show distance",
        Flag = "CrimDistance",
        Default = Config.ESP.ShowDistance,
        Callback = function(value)
            Config.ESP.ShowDistance = value
        end,
    })
    playerEsp:CreateToggle({
        Name = "Show identity",
        Flag = "CrimIdentity",
        Default = Config.ESP.ShowIdentity,
        Callback = function(value)
            Config.ESP.ShowIdentity = value
        end,
    })
    playerEsp:CreateLabel("Distance LOD automatically reduces skeleton/text/health clutter on far targets.")

    playerColors:CreateColorPicker({
        Name = "Normal player",
        Flag = "CrimNormalColor",
        Default = Config.ESP.NormalColor,
        Callback = function(value)
            Config.ESP.NormalColor = value
        end,
    })
    playerColors:CreateColorPicker({
        Name = "Friend",
        Flag = "CrimFriendColor",
        Default = Config.ESP.FriendColor,
        Callback = function(value)
            Config.ESP.FriendColor = value
        end,
    })
    playerColors:CreateColorPicker({
        Name = "Blacklist",
        Flag = "CrimBlacklistColor",
        Default = Config.ESP.BlacklistColor,
        Callback = function(value)
            Config.ESP.BlacklistColor = value
        end,
    })

    self.Controls.WorldESP = worldEsp:CreateToggle({
        Name = "Vault / register / crate ESP",
        Flag = "CrimWorldESP",
        Default = Config.WorldESP.Enabled,
        Callback = function(value)
            Config.WorldESP.Enabled = value
        end,
    })
    worldEsp:CreateToggle({
        Name = "Show health",
        Flag = "CrimWorldHealth",
        Default = Config.WorldESP.ShowHealth,
        Callback = function(value)
            Config.WorldESP.ShowHealth = value
        end,
    })
    worldEsp:CreateToggle({
        Name = "Show drop amount",
        Flag = "CrimWorldDrop",
        Default = Config.WorldESP.ShowDrop,
        Callback = function(value)
            Config.WorldESP.ShowDrop = value
        end,
    })
    worldEsp:CreateToggle({
        Name = "Show distance",
        Flag = "CrimWorldDistance",
        Default = Config.WorldESP.ShowDistance,
        Callback = function(value)
            Config.WorldESP.ShowDistance = value
        end,
    })
    worldEsp:CreateLabel("Looted/broken/empty objects are filtered before rendering.")

    worldColors:CreateColorPicker({
        Name = "Vault / safe",
        Flag = "CrimVaultColor",
        Default = Config.WorldESP.VaultColor,
        Callback = function(value)
            Config.WorldESP.VaultColor = value
        end,
    })
    worldColors:CreateColorPicker({
        Name = "Register",
        Flag = "CrimRegisterColor",
        Default = Config.WorldESP.RegisterColor,
        Callback = function(value)
            Config.WorldESP.RegisterColor = value
        end,
    })
    worldColors:CreateColorPicker({
        Name = "Supply crate",
        Flag = "CrimCrateColor",
        Default = Config.WorldESP.CrateColor,
        Callback = function(value)
            Config.WorldESP.CrateColor = value
        end,
    })

    local aimMain = combatTab:CreateSection({Name = "Aim assist", Side = "Left"})
    local aimTuning = combatTab:CreateSection({Name = "Aim tuning", Side = "Right"})
    local aimVisuals = combatTab:CreateSection({Name = "FOV visuals", Side = "Right"})

    self.Controls.Aim = aimMain:CreateToggle({
        Name = "Aimbot",
        Flag = "CrimAim",
        Default = Config.Aim.Enabled,
        Callback = function(value)
            Aim:SetEnabled(value)
        end,
    })
    aimMain:CreateToggle({
        Name = "Stick to target",
        Flag = "CrimAimSticky",
        Default = Config.Aim.StickToTarget,
        Callback = function(value)
            Config.Aim.StickToTarget = value
            if not value then
                Aim.CurrentTarget = nil
                Aim.Motion = {}
            end
        end,
    })
    aimMain:CreateToggle({
        Name = "Wall check",
        Flag = "CrimAimWall",
        Default = Config.Aim.WallCheck,
        Callback = function(value)
            Config.Aim.WallCheck = value
        end,
    })
    aimMain:CreateToggle({
        Name = "Ignore friends",
        Flag = "CrimAimFriends",
        Default = Config.Aim.IgnoreFriends,
        Callback = function(value)
            Config.Aim.IgnoreFriends = value
        end,
    })
    aimMain:CreateDropdown({
        Name = "Target part",
        Flag = "CrimAimPart",
        Values = {"Head", "Torso", "HumanoidRootPart"},
        Default = Config.Aim.TargetPart,
        Multi = false,
        Callback = function(value)
            Config.Aim.TargetPart = value
            Aim.Motion = {}
        end,
    })
    aimMain:CreateLabel("Ragdolled/downed targets are rejected and prediction is automatically bounded to a small lead.")

    aimTuning:CreateSlider({
        Name = "FOV radius",
        Flag = "CrimAimFOV",
        Min = 50,
        Max = 500,
        Step = 5,
        Default = Config.Aim.FOV,
        Callback = function(value)
            Config.Aim.FOV = value
        end,
    })
    aimTuning:CreateSlider({
        Name = "Response",
        Flag = "CrimAimResponse",
        Min = 0.05,
        Max = 1,
        Step = 0.05,
        Default = Config.Aim.Response,
        Callback = function(value)
            Config.Aim.Response = value
        end,
    })

    aimVisuals:CreateToggle({
        Name = "Show FOV circle",
        Flag = "CrimAimShowFOV",
        Default = Config.Aim.ShowFOV,
        Callback = function(value)
            Config.Aim.ShowFOV = value
        end,
    })
    aimVisuals:CreateColorPicker({
        Name = "FOV color",
        Flag = "CrimAimFOVColor",
        Default = Config.Aim.FOVColor,
        Callback = function(value)
            Config.Aim.FOVColor = value
        end,
    })
    aimVisuals:CreateSlider({
        Name = "FOV transparency",
        Flag = "CrimAimFOVTransparency",
        Min = 0,
        Max = 1,
        Step = 0.05,
        Default = Config.Aim.FOVTransparency,
        Callback = function(value)
            Config.Aim.FOVTransparency = value
        end,
    })

    local friends = playersTab:CreateSection({Name = "Friends", Side = "Left"})
    local blacklist = playersTab:CreateSection({Name = "Blacklist", Side = "Right"})
    local friendSelection = ""
    local blacklistSelection = ""
    local selectedFriendId
    local selectedBlacklistId

    friends:CreateToggle({
        Name = "Auto-detect Roblox friends",
        Flag = "CrimAutoFriends",
        Default = Config.Lists.AutoDetectRobloxFriends,
        Callback = function(value)
            Config.Lists.AutoDetectRobloxFriends = value
            Lists:DetectAllRobloxFriends()
            self:RefreshLists()
        end,
    })
    self.FriendDropdown = friends:CreateDropdown({
        Name = "Live player",
        Flag = "CrimFriendLive",
        Values = self:GetLivePlayerNames(),
        Callback = function(value)
            friendSelection = value == "<no players>" and "" or tostring(value or "")
        end,
    })
    friends:CreateButton({
        Name = "Add selected as manual friend",
        Callback = function()
            local ok, message = Lists:AddFriend(friendSelection)
            notify(ok and "Friends" or "Friend error", message, 3)
        end,
    })
    self.FriendList = friends:CreateList({
        Name = "Friend list",
        Height = 190,
        Items = Lists:GetFriendItems(),
        Callback = function(value)
            selectedFriendId = value
        end,
    })
    friends:CreateButton({
        Name = "Remove selected friend",
        Callback = function()
            local ok, message = Lists:RemoveFriendByUserId(selectedFriendId)
            if ok then
                selectedFriendId = nil
                if self.FriendList and self.FriendList.Select then self.FriendList:Select(nil) end
            end
            notify(ok and "Friends" or "Friend error", message, 3)
        end,
    })
    friends:CreateLabel("Roblox friends appear automatically. Removing one hides it from friend status for this script session; adding it manually restores it.")

    self.BlacklistDropdown = blacklist:CreateDropdown({
        Name = "Live player",
        Flag = "CrimBlacklistLive",
        Values = self:GetLivePlayerNames(),
        Callback = function(value)
            blacklistSelection = value == "<no players>" and "" or tostring(value or "")
        end,
    })
    blacklist:CreateButton({
        Name = "Blacklist selected player",
        Callback = function()
            local ok, message = Lists:AddBlacklist(blacklistSelection)
            notify(ok and "Blacklist" or "Blacklist error", message, 3)
        end,
    })
    self.BlacklistList = blacklist:CreateList({
        Name = "Blacklist",
        Height = 190,
        Items = Lists:GetBlacklistItems(),
        Callback = function(value)
            selectedBlacklistId = value
        end,
    })
    blacklist:CreateButton({
        Name = "Remove selected blacklist entry",
        Callback = function()
            local ok, message = Lists:RemoveBlacklistByUserId(selectedBlacklistId)
            notify(ok and "Blacklist" or "Blacklist error", message, 3)
        end,
    })
    blacklist:CreateLabel("Blacklist overrides both manual and automatically detected friend status.")

    local interactionSection = utilityTab:CreateSection({Name = "Interactions", Side = "Right"})
    local performanceSection = utilityTab:CreateSection({Name = "Performance", Side = "Left"})
    local shortcuts = utilityTab:CreateSection({Name = "Quick toggles", Side = "Right"})
    local session = utilityTab:CreateSection({Name = "Session", Side = "Left"})


    self.Controls.NoFailLockpick = interactionSection:CreateToggle({
        Name = "Lockpick Magnifier",
        Flag = "CrimNoFailLockpick",
        Default = Config.Utility.NoFailLockpick,
        Tooltip = "Magnifies LockpickGUI B1/B2/B3 bars by setting their UIScale to 10.",
        Callback = function(value) Utility:SetNoFailLockpick(value) end,
    })
    self.Controls.UnlockDoors = interactionSection:CreateToggle({
        Name = "Unlock Nearby Doors",
        Flag = "CrimUnlockDoors",
        Default = Config.Utility.UnlockNearbyDoors,
        Tooltip = "Calls Map.Doors.Events.Toggle with Unlock and the door Lock within 5 studs.",
        Callback = function(value) Config.Utility.UnlockNearbyDoors = value end,
    })
    self.Controls.OpenDoors = interactionSection:CreateToggle({
        Name = "Open Nearby Doors",
        Flag = "CrimOpenDoors",
        Default = Config.Utility.OpenNearbyDoors,
        Tooltip = "Calls Map.Doors.Events.Toggle with Open and Knob2 within 5 studs.",
        Callback = function(value) Config.Utility.OpenNearbyDoors = value end,
    })
    self.Controls.InstantInteract = interactionSection:CreateToggle({
        Name = "Instant Interact",
        Flag = "CrimInstantInteract",
        Default = Config.Utility.InstantInteract,
        Tooltip = "Sets prompt hold time to zero and repeats InputHoldBegin three times when interaction starts.",
        Callback = function(value) Utility:SetInstantInteract(value) end,
    })
    self.Controls.AutoPickupMoney = interactionSection:CreateToggle({
        Name = "Auto Pickup Money",
        Flag = "CrimAutoPickupMoney",
        Default = Config.Utility.AutoPickupMoney,
        Tooltip = "Collects nearby dropped cash within 15 studs without teleporting.",
        Callback = function(value)
            Config.Utility.AutoPickupMoney = value
            if value and not Ren.Has("fireproximityprompt") and not Ren.Has("firetouchinterest") then
                notify("Auto Pickup Money", "Your executor has neither fireproximityprompt nor firetouchinterest, so cash can't be picked up.", 5)
            end
        end,
    })

    self.Controls.FPSBooster = performanceSection:CreateToggle({
        Name = "FPS Booster",
        Flag = "CrimFPSBooster",
        Default = Config.Utility.FPSBooster,
        Tooltip = "Aggressive reversible FPS mode: batched map simplification, low mesh fidelity, disabled effects/lights/textures, simplified terrain/water, and far static-part culling. Player characters are excluded.",
        Callback = function(value) Utility:SetFPSBooster(value) end,
    })

    shortcuts:CreateKeyPicker({
        Name = "Aimbot",
        Flag = "CrimKeyAim",
        Default = "LeftAlt",
        Mode = "Toggle",
        Callback = function(_, active)
            self.Controls.Aim:Set(active)
        end,
    })
    shortcuts:CreateKeyPicker({
        Name = "Player ESP",
        Flag = "CrimKeyESP",
        Default = "RightShift",
        Mode = "Toggle",
        Callback = function(_, active)
            self.Controls.ESP:Set(active)
        end,
    })
    shortcuts:CreateKeyPicker({
        Name = "World ESP",
        Flag = "CrimKeyWorldESP",
        Default = "RightControl",
        Mode = "Toggle",
        Callback = function(_, active)
            self.Controls.WorldESP:Set(active)
        end,
    })
    shortcuts:CreateKeyPicker({
        Name = "Instant interact",
        Flag = "CrimKeyInteract",
        Default = "None",
        Mode = "Toggle",
        Callback = function(_, active)
            self.Controls.InstantInteract:Set(active)
        end,
    })
    shortcuts:CreateKeyPicker({
        Name = "Auto pickup money",
        Flag = "CrimKeyMoney",
        Default = "None",
        Mode = "Toggle",
        Callback = function(_, active)
            self.Controls.AutoPickupMoney:Set(active)
        end,
    })

    session:CreateButton({
        Name = "Unload Criminality helper",
        Callback = function()
            Runtime:Destroy()
        end,
    })

    self:RefreshLists()
    pcall(function()
        RenLib:LoadAutoloadConfig()
    end)
end

UI:Build()
Runtime:Start()
