# RenCore Modules — UNC-S v1 reference

Start with [SCRIPTING.md](../SCRIPTING.md) for the rules and workflow. This page lists what each module offers.

## Core (`Modules/Core.lua`)

| API | Purpose |
|---|---|
| `Ren.Import(path)`, `Ren.ImportAll(...)`, `Ren.Prefetch(...)` | Load modules (parallel download, disk cache) |
| `Ren.Session(name)` → `:Give(x)`, `:Set(key, x)`, `:Destroy()` | Script lifetime; re-running the script destroys the old run |
| `Ren.Profile({...})`, `profile:Extend({...})` | Game profile shared by targeting features |
| `Ren.Module(name, {Version, Defaults})` | Feature base class |
| `Ren.UI.Start(session)`, `Ren.UI.Warmup()` | RenLib loading, compiled once per game session |
| `Ren.UI.FeatureToggle / Slider / Check / Color / Choice / Group / ButtonOf / Selected` | RenLib controls bound to feature options |
| `Ren.Step(fn, {Event, Rate})`, `Ren.Every(s, fn)`, `Ren.Input.Bind / IsDown` | Shared scheduler and input |
| `Ren.Targets.Players / Folder / Cache / Merge / Make` | Target lists |
| `Ren.IsVisible`, `Ren.WorldToScreen`, `Ren.Draw`, `Ren.ScreenGui`, `Ren.FS`, `Ren.Fetch` | Helpers |

## Feature contract

Every feature instance supports `:Enable()`, `:Disable()`, `:SetEnabled(bool)`, `:Toggle()`, `:IsEnabled()`, `:Set(key, value)`, `:Set({...})`, `:Get(key)`, `:Destroy()`, `.Changed` and **`:Controls(container, spec)`**. `:Controls` builds the feature's standard RenLib UI and returns its controls (`.Toggle`, `.Group` and so on). Sub-options sit in a dependency box that only shows while the feature is on.

Common `spec` fields: `Name`, `Description`, `Keybind` (`"X"` or `{Default, Mode}`), `Flag` (prefix).

## Universal modules

| Module | `new()` highlights | `:Controls()` spec |
|---|---|---|
| ESP | `Profile`, `Modes`, `Off`, `TeamCheck`, `FriendCheck`, `Ignore`, `Filter`, `MaxDistance`, `Color`, `BoxStyle` | `Modes`, `Checks`, `Color`, `InfoName`, `Distance = {Min, Max}` |
| Aimbot | `Profile`, `FOV`, `Smoothness`, `Adaptive`, `SnapRadius`, `Sticky`, `StickyBreakMultiplier`, `SwitchThreshold`, `Prediction`, `Activation`, `Trigger`, `MouseBreak`, `GetAimPosition`, `StandbyFOV`, `OnTargetChanged` | `Parts`, `Checks = {"Wall","Team","Friend"}`, `Prediction`, `Sticky`, `Activation`, `FOV`, `MaxDistance` |
| ThreatWatch | `Profile`, `TeamCheck`, `ThreatDot`, `LookRadius`, `ExpireTime`, `GetRingRadius` | — |
| Fly | `Method` (`Velocity`/`Legacy`), `Speed`, `Acceleration`, `UpKey`, `DownKey`, `FlatForward` | `Speed = {Min, Max}` |
| Noclip, InfiniteJump, NoJumpCooldown, Invisible, ClickTeleport, Lighting, FPSBoost, AntiAFK | see each file header | toggle |
| Sprint | `Speed`, `NormalSpeed`, `Mode` (`Hold`/`Always`), `HoldKey` | speed slider + key picker |
| Humanoid | `WalkSpeed`, `JumpPower`, `HipHeight`, `Gravity`, `FieldOfView`, `Enforce` | `Stats = {...}` |
| HeadLight | `Brightness`, `Range`, `Color` | `Brightness = {Min, Max}` |
| Crosshair | `Dynamic`, `GetPredictionPoint`, `Color` | toggle, impact dot, color |
| Freecam | `Speed`, `Smoothness`, `Sensitivity`, `SinkMovement`, curve locks | speed, smoothness, sensitivity, freeze |
| Follow | `Mode` (`Follow`/`Backpack`/`Head`), `Distance` | — (set `.Target`) |
| VehicleSpeed | `Step`, `MaxSpeed`, `:SetHolding(action, bool)` | — |
| MobileButton | `Text`, `Position`, `OnPress`, `OnRelease(isTap)` | — |
| Cinematic, HideGameUI, PathRecorder | video and replay tools | — |
| Teleport, GuiSerializer | libraries (plain functions) | — |

## Special adapters

| Adapter | Exposes |
|---|---|
| OperationOne | `Profile` (characters + viewmodels), `Config` |
| CarSPM | `SetNPCVehiclesRemoved` |
| Criminality | `Profile` (roles), `VaultProfile`, `Lists`, `Palette`, `Forget` |
| Weaponary | `HitboxProfile`, `PlayerProfile`, `Config.TargetPart` |
| Masacre | `Profile` (killer), `IsKiller`, `LoadWeaponNames` |
| HollowPoint | `Profile` (HiddenTeam), `TeamOf` |
| Quickdraw | `Profile` (blacklist), `AimPoint`, `ImpactPoint`, `Config` |
| Skyven | `ItemProfile`, `WaterProfile`, `PlayerProfile`, `AutoCompleteTasks` |
| Fisch | rod / cast / shake / reel / sell automation |
| BrainrotSniper | sniper engine, `State`, `Start`, `RunAutoSnipe`, `RunAutoLock` |
