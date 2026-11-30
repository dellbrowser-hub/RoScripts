# Writing scripts for the RenCore hub

This repository is the script hub that RageBlox players run. Anyone can open a pull request. Read this page before you add or change a script, so the hub stays fast and every script looks and behaves the same.

## How the pieces fit

```
RenLib repo: Loaders/RenCoreLoader → FirstStepBêta (no key) → starts Core and opens Loaders/MainHub
Loaders/MainHub       detects the game, offers its script (or Universal / Script Maker)
Loaders/manifest.json list of scripts the hub shows (name, placeId, universal, loadstring, description)
Modules/Core.lua      runtime: imports, sessions, profiles, scheduler, UI helpers, caching
Modules/Universal/    features that work in any game (ESP, Aimbot, Fly, Noclip, ...)
Modules/Special/      one adapter per game: where things are and how the game works (or its whole engine)
Scripts/              one file per game
```

New scripts should not ship their own ESP, aimbot, fly or noclip: describe the game in a **profile** and ask the universal modules for the features, so fixing a module fixes every script that uses it.

Existing scripts keep the engines they were written with. A script is **never** moved onto a shared module if that would drop a control, change how a feature behaves or change its look (ESP colors, layout, modes). Two patterns are used:

- **Engine in the adapter**: `Modules/Special/<Game>.lua` exposes `Game.new(...)`, which builds a fresh copy of the original engine for one run. The script only builds the UI on top of it (Criminality, Hollow Point).
- **Single body**: when the UI and the engine share plain variables, the original script stays in one file. Only its RenLib loader is replaced with `Ren.UI.Start(Session)`, and a `Session:Give(...)` cleanup stops every feature when the window closes or the script is re-run (Masacre, Quickdraw, RenU and the others). Skyven, Brainrot Sniper and the GUI Dumper also keep their original windows.

## The rules

1. **One feature lives in one module.** If two scripts need the same thing, it belongs in `Modules/Universal/`.
2. **Game knowledge lives in the adapter** (`Modules/Special/<Script>.lua`): folder paths, team systems, hitboxes, remote names, detection logic. When a game updates, you fix the adapter.
3. **New scripts only wire things up.** A new script has a header, imports, a profile, features, then UI built with the modules' `:Controls()`.
4. **Use RenLib for the UI.** That means toggles with `Keybind = {...}`, key pickers, dependency boxes, log consoles, dashboard metrics and dialogs. New scripts don't build custom GUIs or their own keybind handling. RenLib 9.2 runs several scripts side by side (players can turn this off in Settings > Interface), so every script, the Script Maker included, uses it.
5. **Stay light.** Use `Ren.Step` (one shared RunService connection per event) and `Ren.Every` (polling). Never connect to every descendant of `game` or `workspace`, and never to every remote.
6. **No filler UI.** Don't add labels or paragraphs that only describe what a toggle already does ("anti-death always active", "made with love"...). A callout is fine when the user needs to know something, for example "Midnight Chasers only".
7. **Never remove a feature.** Every toggle, slider, button, keybind and visual a script had must still be there after a refactor. Compare against the previous version before you open a pull request.
8. **Never break a script's game logic.** If a script finds the head in an unusual place, that logic moves into its adapter's profile (`GetAimPart`). It is never thrown away.
9. **Keep file names.** The manifest points at them.

## Anatomy of a script

```lua
-- My Game — RenCore UNC-S v1
local Ren = (getgenv and getgenv().RenCore) or loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("MyGame")          -- re-running the script cleans the previous run
Ren.UI.Warmup()                                -- RenLib compiles while modules download
local ESP, Aimbot, Game = Ren.ImportAll("Universal/ESP", "Universal/Aimbot", "Special/MyGame")
local RenLib = Ren.UI.Start(Session)           -- closing the window stops every feature

local Aim = Session:Give(Aimbot.new({Profile = Game.Profile, FOV = 150, Sticky = true}))
local PlayerESP = Session:Give(ESP.new({Profile = Game.Profile, Modes = {"Box", "Name", "Distance", "Highlight"}, Off = {"Highlight"}}))

local Window = RenLib:CreateWindow({Name = "My Game", Subtitle = "by you"})
local Combat = Window:CreateTab({Name = "Combat", Icon = "Dashboard"})
Aim:Controls(Combat:CreateSection({Name = "Aimbot", Side = "Left"}), {Keybind = "X", Parts = {"Head", "Torso"}, Checks = {"Wall", "Team"}})
local Visuals = Window:CreateTab({Name = "Visuals", Icon = "Glass"})
PlayerESP:Controls(Visuals:CreateSection({Name = "ESP", Side = "Left"}), {Keybind = "F2"})
```

The Script Maker's **Generator** tab writes this skeleton for you.

## Profiles: describing a game

Every targeting feature (ESP, Aimbot, ThreatWatch) reads the same profile. Its checks are switched on in the feature (`TeamCheck = true`). How each check works comes from the profile, so a custom team system only has to be written once:

```lua
Game.Profile = Ren.Profile({
    GetCharacter = function(player) return workspace.Characters:FindFirstChild(player.Name) end,
    TeamMode = "Custom",   IsTeammate = function(player) return player:GetAttribute("Squad") == Ren.LocalPlayer:GetAttribute("Squad") end,
    AliveMode = "Custom",  IsAlive = function(target) return target.Model:GetAttribute("Downed") ~= true end,
    AimPartMode = "Custom", GetAimPart = function(target) return target.Model:FindFirstChild("HitboxHead") end,
    WallMode = "PassThrough", WallIgnore = function() return {workspace.Hitboxes} end,
    GetColor = function(target) return target.Player.TeamColor.Color end,
    GetInfo  = function(target) return target.Model:GetAttribute("Weapon") end,
})
```

| Field | Default | Meaning |
|---|---|---|
| `GetTargets` | every other player's character | Custom target list (hitboxes, NPCs, items) |
| `GetCharacter` | `player.Character` | Where a player's model lives |
| `TeamMode` / `IsTeammate` | `"Team"` | `"Team"`, `"TeamColor"`, `"None"` or `"Custom"` |
| `FriendMode` / `IsFriend` | `"Roblox"` | `"Roblox"` or `"Custom"` |
| `AliveMode` / `IsAlive` | `"Humanoid"` | `"Humanoid"` or `"Custom"` |
| `AimParts`, `AimPartMode` / `GetAimPart` | `{"Head", "HumanoidRootPart"}`, `"Child"` | `"Child"`, `"Recursive"` or `"Custom"` |
| `WallMode`, `WallRays`, `WallIgnore` / `IsVisible` | `"Raycast"`, 1 | `"Raycast"`, `"PassThrough"` (glass and non-collide parts) or `"Custom"` |
| `GetHealth`, `GetColor`, `GetName`, `GetInfo`, `GetEmphasis` | humanoid / feature color / name | What the ESP shows |
| `DistanceFrom` | `"Character"` | `"Character"` or `"Camera"` |

`Profile:Extend({...})` copies a profile and replaces fields, which is useful for a second target list in the same game.

## ESP style

Scripts built on `Universal/ESP` share one look: a 1 px box over a black outline (or corners), the name above, the info line above the name, distance under the box, a vertical health bar on the left, highlight chams and a name-tag card. A script **only picks which modes exist** (`Modes`) and which start off (`Off`). If a script originally used only highlights, give it only `Highlight`.

Scripts that keep their original engine keep their original ESP exactly, colors included (for example Criminality: white players, green friends, red blacklist, yellow vaults, blue registers, purple crates).

## Flags and configs

Controls created by modules use the session name as a prefix (`Criminality_ESPBox`), so RenLib configs never collide between scripts. If one script has two instances of the same module, pass `Flag = "Vault"` (a prefix) to the second instance's `:Controls()`.

## Changing a module without breaking scripts

- Never rename or remove an option, method or field inside the same `Api`.
- New options must default to the old behavior.
- Bump `Version` on every change: patch for fixes, minor for new options.
- For a breaking change, create `<Name>V2.lua` with `Api = 2` and move scripts over one at a time. The old file stays frozen.
- In `Core.lua`, bump `CORE_VERSION`.
- To test before you push, run `getgenv().RenCoreDev = true` and put your file at `workspace/RenCore/Modules/<path>.lua`. `Ren.Import` reads it first.

## Speed

- Modules, RenLib and scripts are cached on disk under `workspace/RenCore/Cache` and refreshed in the background, at most every 10 minutes. Updates reach players on their next launch.
- `Ren.ImportAll` downloads all its modules at the same time. `Ren.UI.Warmup()` compiles RenLib while they download, and RenLib is compiled only once per game session.
- `getgenv().RenCoreNoCache = true` turns the disk cache off, which is handy while you test pushes. The hub's **Tools → Clear Download Cache** does the same for players.

## Script Maker

`Scripts/ScriptMaker.lua` (Hub → Tools) is the dev workbench:

- **Executor**: sandboxed runs track every Instance, Drawing, thread, signal connection, global and RenCore session the code creates. **Clean Scripts** removes all of it.
- **Tools**: Infinite Yield, Dex++, Dex, Dark Dex, SimpleSpy, Hydroxide, the GUI Dumper and the Parkour Recorder. Add a tool to the `TOOLS` table.
- **Generator**: pick features to get a RenCore skeleton. The **Snippets** buttons insert common code.
- **Files**: save to and open from `workspace/RenCore/ScriptMaker`.

## Adding a game: checklist

1. Write `Modules/Special/<Name>.lua` with a `Game.Profile`, plus any game actions.
2. Write `Scripts/<Name>.lua` following the anatomy above.
3. Test with `RenCoreDev`, then add the manifest entry.
4. In the pull request, say what the script does and which game it targets. Remove your own debug prints.
