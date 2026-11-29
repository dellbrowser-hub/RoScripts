--[[
    Special/Criminality  — UNC-S v1 (game adapter)
    Characters live in workspace.Characters[PlayerName]. Friends / team / blacklist / ignore are
    script-side name lists; "Real Teams" also counts players on your Roblox team as team.

        Game.Lists           {Friends, Team, Blacklist, Ignore}  (arrays of names, edited by the UI)
        Game.UseRealTeams    bool
        Game.Palette(base)   regenerates the distinct role colors from a base color
        Game.Profile         players: role colors, role info line, custom team/friend checks, wall ignore
        Game.VaultProfile    vaults, registers and supply crates with health / drop info
        Game.Forget(player)  drops a leaving player from every list
]]
local Ren = ...
local LocalPlayer = Ren.LocalPlayer

local Game = {Name = "Criminality", Version = "1.0.0", Api = 1}
Game.Lists = {Friends = {}, Team = {}, Blacklist = {}, Ignore = {}}
Game.UseRealTeams = false
Game.Colors = {}

--==============================================================================
-- Distinct palette
--==============================================================================
local function gap(a, b)
    local dr, dg, db = a.R - b.R, a.G - b.G, a.B - b.B
    return math.sqrt(dr * dr + dg * dg + db * db)
end

local function distinct(base, used)
    local h, s, v = base:ToHSV()
    for attempt = 0, 49 do
        local candidate
        if attempt < 10 then candidate = Color3.fromHSV((h + 0.5) % 1, s, v)
        elseif attempt < 30 then candidate = Color3.fromHSV((h + (attempt < 20 and 1 or 2) / 3) % 1, math.min(s + 0.2, 1), math.min(v + 0.1, 1))
        else candidate = Color3.fromHSV((h + attempt * 0.13) % 1, math.clamp(s + ((attempt % 3) - 1) * 0.2, 0.6, 1), math.clamp(v + ((attempt % 2) - 0.5) * 0.2, 0.7, 1)) end
        local far = true
        for _, color in ipairs(used) do if gap(candidate, color) < 0.4 then far = false break end end
        if far then return candidate end
        h = (h + 0.07) % 1
    end
    return Color3.fromHSV(math.random(), 0.8, 0.9)
end

function Game.Palette(base)
    local used, colors = {base}, {Normal = base}
    for _, key in ipairs({"Friend", "Team", "Blacklist", "Vault", "Register", "Crate"}) do
        colors[key] = distinct(base, used)
        used[#used + 1] = colors[key]
    end
    Game.Colors = colors
    return colors
end
Game.Palette(Color3.fromRGB(255, 255, 255))

--==============================================================================
-- Players
--==============================================================================
local function listed(list, player) return player ~= nil and table.find(list, player.Name) ~= nil end
function Game.IsFriend(player) return listed(Game.Lists.Friends, player) end
function Game.IsBlacklisted(player) return listed(Game.Lists.Blacklist, player) end
function Game.IsTeam(player)
    if listed(Game.Lists.Team, player) then return true end
    return Game.UseRealTeams and LocalPlayer.Team ~= nil and player.Team == LocalPlayer.Team
end

function Game.Role(player)
    if Game.IsBlacklisted(player) then return "BLACKLISTED", Game.Colors.Blacklist end
    if Game.IsFriend(player) then return "FRIEND", Game.Colors.Friend end
    if Game.IsTeam(player) then return "TEAM", Game.Colors.Team end
    return nil, Game.Colors.Normal
end

function Game.Character(player)
    local folder = workspace:FindFirstChild("Characters")
    return folder and player and folder:FindFirstChild(player.Name) or nil
end

function Game.Forget(player)
    for _, list in pairs(Game.Lists) do
        local index = table.find(list, player.Name)
        if index then table.remove(list, index) end
    end
end

Game.Profile = Ren.Profile({
    GetCharacter = Game.Character,
    TeamMode = "Custom", IsTeammate = Game.IsTeam,
    FriendMode = "Custom", IsFriend = Game.IsFriend,
    AimParts = {"Head", "HumanoidRootPart"},
    WallIgnore = function() return {workspace:FindFirstChild("Characters")} end,
    GetColor = function(target) return select(2, Game.Role(target.Player)) end,
    GetInfo = function(target) return (Game.Role(target.Player)) end,
})

--==============================================================================
-- Vaults / registers / supply crates
--==============================================================================
local function vaultInfo(model)
    local info = {Type = "Unknown", Color = Game.Colors.Vault, Hidden = false}
    if model.Name == "SupplyCrate" then
        local contents = 0
        for _, child in ipairs(model:GetChildren()) do if not child:IsA("PlacementConstraint") then contents += 1 end end
        info.Type, info.Color, info.Hidden, info.Crate = "Supply Crate", Game.Colors.Crate, contents == 0, true
        return info
    end
    local values = model:FindFirstChild("Values")
    local broken = values and values:FindFirstChild("Broken")
    if broken and broken.Value == true then info.Hidden = true return info end
    if model.Name:match("Register") then info.Type, info.Color = "Register", Game.Colors.Register
    else info.Type = model.Name:match("^(%w+)") or model.Name end
    local health = values and values:FindFirstChild("Health")
    if health then info.Health = math.floor((health.Value or 0) / math.max(health.MaxValue or 100, 1) * 100) end
    local drop = values and values:FindFirstChild("DropA")
    if drop then info.Drop = {math.floor(drop.MinValue or 0), math.floor(drop.MaxValue or 0)} end
    return info
end

local function vaultTarget(list, model, kind)
    local part = model:FindFirstChild("PrimaryPart") or model:FindFirstChildWhichIsA("BasePart")
    if not part then return end
    local target = Ren.Targets.Make(model, nil, kind)
    target.Root, target.Data = part, vaultInfo(model)
    list[#list + 1] = target
end

Game.VaultProfile = Ren.Profile({
    GetTargets = Ren.Targets.Cache(function()
        local list = {}
        local map = workspace:FindFirstChild("Map")
        local bred = map and map:FindFirstChild("BredMakurz")
        for _, vault in ipairs(bred and bred:GetChildren() or {}) do
            if vault:IsA("Model") or vault:IsA("Folder") then vaultTarget(list, vault, "Vault") end
        end
        local debris = workspace:FindFirstChild("Debris")
        local vparts = debris and debris:FindFirstChild("VParts")
        for _, crate in ipairs(vparts and vparts:GetChildren() or {}) do
            if crate.Name == "SupplyCrate" then vaultTarget(list, crate, "Crate") end
        end
        return list
    end, 0.1),
    AliveMode = "Custom",
    IsAlive = function(target) return not target.Data.Hidden end,
    GetColor = function(target) return target.Data.Color end,
    GetName = function(target) return target.Data.Type end,
    GetInfo = function(target)
        local info, parts = target.Data, {}
        if info.Health then parts[#parts + 1] = "HP " .. info.Health .. "%" end
        if info.Drop then parts[#parts + 1] = ("$%d-$%d"):format(info.Drop[1], info.Drop[2]) end
        return table.concat(parts, " · ")
    end,
})

return Game
