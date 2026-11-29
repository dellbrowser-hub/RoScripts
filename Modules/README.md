# RenCore Modules — UNC-S v1

UNC-S (Unified Naming Convention for Scripts) is the contract that every module in this folder and every script in `Scripts/` follows. If you keep to it, you can update any module without touching a single script.

```
Modules/
├── Core.lua          runtime: importer, scheduler, input, sessions, UI loader, helpers
├── Universal/        features that work in any game (ESP, Aimbot, Fly, Noclip, ...)
└── Special/          game adapters: paths, detection and game logic for one game
```

## How a script uses modules

Every script starts with the same three lines, then imports what it needs:

```lua
local Ren = loadstring(game:HttpGet("https://raw.githubusercontent.com/dellbrowser-hub/RoScripts/refs/heads/main/Modules/Core.lua"), "@RenCore/Core")()
local Session = Ren.Session("MyScript")      -- re-running the script cleans the previous run
local RenLib = Ren.UI.Start(Session)          -- RenLib + keybind shims, unload <-> session linked

local ESP, Aimbot = Ren.ImportAll("Universal/ESP", "Universal/Aimbot")

local PlayerESP = Session:Give(ESP.new({Modes = {"Box", "Name", "Highlight"}, Color = Color3.new(1, 0, 0)}))
Section:CreateToggle({Name = "ESP", Callback = function(v) PlayerESP:SetEnabled(v) end})
```

`Session:Give(x)` makes sure `x` is destroyed when the script unloads (window ✕, the RenLib unload, or re-executing).

Developer mode: set `getgenv().RenCoreDev = true` and `Ren.Import` will read `workspace/RenCore/Modules/<path>.lua` first, so you can test a module edit before you push it.

## Naming rules

| Thing | Rule | Example |
|---|---|---|
| Module file | PascalCase, one feature per file | `Universal/ESP.lua`, `Universal/NoJumpCooldown.lua` |
| Game adapter | `Special/<ScriptName>.lua` | `Special/Criminality.lua` |
| Import path | folder + file name, no `.lua` | `Ren.Import("Universal/Fly")` |
| Options / methods / fields | PascalCase | `MaxDistance`, `:SetEnabled()`, `.Target` |
| Booleans | a noun or adjective, never `Is…`, `Enable…` | `TeamCheck`, `WallCheck`, `Box`, `Sticky` |
| Colors | end in `Color` | `FOVColor`, `TracerColor` |
| Transparency | Roblox meaning (0 = opaque, 1 = invisible); modules convert for Drawing | `BoxTransparency = 0.3` |
| Distances | studs, named `…Distance` | `MaxDistance` |
| Screen sizes | pixels, named `…Radius` / `…Size` / `…Width` | `FOV`, `SnapRadius`, `HealthBarWidth` |
| Times | seconds | `RefreshRate`, `Interval`, `Prediction` |
| Callback options | `Get…` returns data, `On…` reacts to an event, `Filter` returns a bool | `GetTargets`, `OnTargetChanged` |
| Session names | the script file name | `Ren.Session("HollowPoint")` |

## Module kinds

**Feature module**: built with `Ren.Module(name, {Version, Defaults})`. Every instance has the same API:

| Member | Meaning |
|---|---|
| `Module.new(options)` | options override `Defaults`; `Enabled = true` starts it at once |
| `:Enable()` `:Disable()` `:SetEnabled(bool)` `:Toggle()` `:IsEnabled()` | lifecycle |
| `:Set(key, value)` / `:Set({...})` / `:Get(key)` | live option changes |
| `:Destroy()` | disables and frees everything |
| `.Changed` | signal `(key, value, old)` |
| `.Options` | current option table |

Inside a module: `OnEnable`, `OnDisable`, `OnSet(key, value, old)`, `Init`, `OnDestroy`. Anything you put in `self.Active` is cleaned on disable, and anything in `self.Maid` is cleaned on destroy.

**Library module**: returns a plain table of functions and `Name`, `Version`, `Api` fields, with no lifecycle. Examples are `Universal/Teleport`, `Universal/GuiSerializer` and every `Special/*` adapter.

## Targets (shared by ESP, Aimbot, ThreatWatch)

A target is `{Key, Model, Player, Name, Root, Humanoid, Kind, Data}`. A provider is any function that returns a list of targets:

- `Ren.Targets.Players({GetCharacter = fn})`: other players (custom character folders supported)
- `Ren.Targets.Folder(folders, {Filter, Kind})`: NPCs, items, vaults
- `Ren.Targets.Cache(provider, seconds)`: one scan per frame shared by every feature
- `Ren.Targets.Merge(a, b)`

Game adapters expose ready providers (`Game.PlayerTargets`, `Game.HitboxTargets`, ...). For game-specific aiming, set `target.Root` to the part to aim at, or use `GetAimPart` / `GetAimPosition`.

## Update rules (how to change a module without breaking scripts)

1. **Never rename or remove** a public option, method, field or callback argument inside the same `Api`.
2. **New options must default to the old behavior.** Adding `Defaults.NewThing = false` is fine. Changing what an existing default does is not.
3. **Bump `Version` on every change** (semver):
   - patch `1.0.1`: bug fix, same behavior
   - minor `1.1.0`: new option, method or mode, fully backwards compatible
   - major: a breaking change. Do not edit the file; create `<Name>V2.lua` with `Api = 2` and move scripts over one at a time. The old file stays frozen.
4. **Core.lua**: bump `CORE_VERSION` on every change. A running session reuses the cached Core only while the version string matches.
5. **Keep modules light.** Use `Ren.Step` (one shared RunService connection per event), `Ren.Every` for slow polling, and `Ren.Input.Bind` (one shared InputBegan/InputEnded pair). Never connect to every remote or every descendant of `game`/`workspace`. Listen to the specific container instead.
6. **Fail soft.** Hooks and providers are called in `pcall`. A broken hook must never stop a frame.
7. **Game paths live in `Special/`.** When a game update moves a folder, fix the adapter, not the script.
8. **Test before pushing**: `getgenv().RenCoreDev = true`, put the file in `workspace/RenCore/Modules/...`, then re-execute the script.

## Universal modules

| Module | What it does | Main options |
|---|---|---|
| ESP | Box (full/corner, dynamic/bounds/fixed/static), name, distance, health text + bar, tracer, highlight, billboard (text/card), info line, emphasis frame | `Modes`, `GetTargets`, `Filter`, `GetColor`, `GetName`, `GetInfo`, `TeamCheck`, `MaxDistance` |
| Aimbot | camera/mouse aim, FOV circle, prediction, wall check, sticky lock, snap zone, switch hysteresis, mouse break, hold trigger | `FOV`, `Smoothness`, `Adaptive`, `SnapRadius`, `Sticky`, `Prediction`, `WallCheck`, `Trigger` |
| Fly | LinearVelocity ("Velocity") or BodyVelocity ("Legacy"), touch thumbstick support | `Method`, `Speed`, `Acceleration`, `UpKey`, `DownKey` |
| Noclip | cached part list, restores collisions | `Restore` |
| Sprint | hold key / mobile engage / always | `Speed`, `NormalSpeed`, `HoldKey`, `Mode` |
| Humanoid | WalkSpeed, JumpPower, HipHeight, Gravity, FieldOfView, re-applied on respawn | `Enforce` |
| InfiniteJump, NoJumpCooldown, AntiAFK | movement helpers | — |
| Invisible | local transparency invisibility | `HideClothing` |
| ClickTeleport, Follow, Teleport | movement to points/players | `Mode` (Follow/Backpack/Head) |
| Lighting, HeadLight | Fullbright / NightVision presets, head light | `Preset`, `Brightness`, `Range` |
| Crosshair | ring + dot + prediction dot | `GetPredictionPoint` |
| ThreatWatch | detects who is aiming at you, with a vignette and arrows | `ThreatDot`, `LookRadius` |
| MobileButton | draggable round touch button | `OnPress`, `OnRelease(isTap)` |
| VehicleSpeed | seated vehicle throttle/brake/boost | `Step`, `MaxSpeed` |
| FPSBoost | reversible graphics reduction | `FPSCap` |
| Freecam, Cinematic, HideGameUI | video recording toolkit | curve locks, keyframes, ghost camera |
| PathRecorder | record and replay a run with drift correction | `MaxDrift`, `RespawnKey` |
| GuiSerializer | GUI → LocalScript generator | — |
