--[[
    Special/Criminality  — UNC-S v1 (game adapter, library module)
    Characters live in workspace.Characters[PlayerName].
        Game.Lists.Friends / Team / Blacklist / Ignore   arrays of player names
        Game.Colors                                       auto-generated distinct palette
        Game.Palette(baseColor)                           regenerates every color from a base
        Game.Character(player) / Game.PlayerTargets       cached provider for ESP + Aimbot
        Game.Role(player), Game.Color(player), Game.IsTeam(player)
        Game.VaultTargets                                 BredMakurz vaults/registers + supply crates
        Game.VaultInfo(target) -> {Type, Color, Hidden, Health, Drop}
]]
local Ren = ...
local Players = Ren.Services.Players
local LocalPlayer = Ren.LocalPlayer

local Game = {Name = "Criminality", Version = "1.0.0", Api = 1}
Game.TeamCheck = false
Game.Lists = {Friends = {}, Team = {}, Blacklist = {}, Ignore = {}}
Game.Colors = {}

--==============================================================================
-- Distinct color palette (complementary / triadic / hue walk)
--==============================================================================
local function distance(a, b)
    local dr, dg, db = a.R - b.R, a.G - b.G, a.B - b.B
    return math.sqrt(dr * dr + dg * dg + db * db)
end

local function distinct(base, used, minDistance)
    local h, s, v = base:ToHSV()
    for attempt = 0, 49 do
        local candidate
        if attempt < 10 then
            candidate = Color3.fromHSV((h + 0.5) % 1, s, v)
        elseif attempt < 20 then
            candidate = Color3.fromHSV((h + 1 / 3) % 1, math.min(s + 0.2, 1), math.min(v + 0.1, 1))
        elseif attempt < 30 then
            candidate = Color3.fromHSV((h + 2 / 3) % 1, math.min(s + 0.2, 1), math.min(v + 0.1, 1))
        else
            candidate = Color3.fromHSV((h + attempt * 0.13) % 1,
                math.clamp(s + ((attempt % 3) - 1) * 0.2, 0.6, 1), math.clamp(v + ((attempt % 2) - 0.5) * 0.2, 0.7, 1))
        end
        local far = true
        for _, color in ipairs(used) do
            if distance(candidate, color) < minDistance then far = false break end
        end
        if far then return candidate end
        h = (h + 0.07) % 1 -- walk the hue so retries do not repeat the same candidate
    end
    return Color3.fromHSV(math.random(), 0.8, 0.9)
end

function Game.Palette(base)
    local used = {base}
    local colors = {Normal = base}
    for _, key in ipairs({"Friend", "Team", "Blacklist", "Vault", "Register", "Crate"}) do
        colors[key] = distinct(base, used, 0.4)
        used[#used + 1] = colors[key]
    end
    Game.Colors = colors
    return colors
end
Game.Palette(Color3.fromRGB(255, 255, 255))

--==============================================================================
-- Players
--==============================================================================
function Game.Character(player)
    local folder = workspace:FindFirstChild("Characters")
    return folder and player and folder:FindFirstChild(player.Name) or nil
end

local function listed(list, player) return player ~= nil and table.find(list, player.Name) ~= nil end
function Game.IsFriend(player) return listed(Game.Lists.Friends, player) end
function Game.IsBlacklisted(player) return listed(Game.Lists.Blacklist, player) end
function Game.IsIgnored(player) return listed(Game.Lists.Ignore, player) end
function Game.IsTeam(player)
    if listed(Game.Lists.Team, player) then return true end
    return Game.TeamCheck and LocalPlayer.Team ~= nil and player.Team == LocalPlayer.Team
end

function Game.Role(player)
    if Game.IsBlacklisted(player) then return "BLACKLISTED" end
    if Game.IsFriend(player) then return "FRIEND" end
    if Game.IsTeam(player) then return "TEAM" end
    return ""
end

function Game.Color(player)
    local c = Game.Colors
    if Game.IsBlacklisted(player) then return c.Blacklist end
    if Game.IsFriend(player) then return c.Friend end
    if Game.IsTeam(player) then return c.Team end
    return c.Normal
end

Game.PlayerTargets = Ren.Targets.Cache(Ren.Targets.Players({GetCharacter = Game.Character}))

-- Removes a player from every list (call on PlayerRemoving).
function Game.Forget(player)
    for _, list in pairs(Game.Lists) do
        local index = table.find(list, player.Name)
        if index then table.remove(list, index) end
    end
end

--==============================================================================
-- Vaults / registers / supply crates
--==============================================================================
Game.VaultTargets = Ren.Targets.Cache(function()
    local list = {}
    local map = workspace:FindFirstChild("Map")
    local bred = map and map:FindFirstChild("BredMakurz")
    if bred then
        for _, vault in ipairs(bred:GetChildren()) do
            if vault:IsA("Model") or vault:IsA("Folder") then
                local part = vault:FindFirstChild("PrimaryPart") or vault:FindFirstChildWhichIsA("BasePart")
                if part then
                    local target = Ren.Targets.Make(vault, nil, "Vault")
                    target.Root = part
                    list[#list + 1] = target
                end
            end
        end
    end
    local debris = workspace:FindFirstChild("Debris")
    local vparts = debris and debris:FindFirstChild("VParts")
    if vparts then
        for _, crate in ipairs(vparts:GetChildren()) do
            if crate.Name == "SupplyCrate" then
                local part = crate:FindFirstChild("PrimaryPart") or crate:FindFirstChildWhichIsA("BasePart")
                if part then
                    local target = Ren.Targets.Make(crate, nil, "Crate")
                    target.Root = part
                    list[#list + 1] = target
                end
            end
        end
    end
    return list
end, 0.1)

function Game.VaultInfo(target)
    local vault = target.Model
    local info = {Type = "Unknown", Color = Game.Colors.Vault, Hidden = false}
    if vault.Name == "SupplyCrate" then
        local contents = 0
        for _, child in ipairs(vault:GetChildren()) do
            if not child:IsA("PlacementConstraint") then contents += 1 end
        end
        info.Type, info.Color, info.Hidden, info.Crate = "SupplyCrate", Game.Colors.Crate, contents == 0, true
        return info
    end
    local values = vault:FindFirstChild("Values")
    local broken = values and values:FindFirstChild("Broken")
    if broken and broken.Value == true then info.Hidden = true return info end
    local name = vault.Name
    if name:match("Register") then
        info.Type, info.Color = "Register", Game.Colors.Register
    else
        info.Type = name:match("^(%w+)") or name
    end
    local health = values and values:FindFirstChild("Health")
    if health then
        info.Health = math.floor((health.Value or 0) / math.max(health.MaxValue or 100, 1) * 100)
    end
    local drop = values and values:FindFirstChild("DropA")
    if drop then info.Drop = {drop.MinValue or 0, drop.MaxValue or 0} end
    return info
end

return Game
