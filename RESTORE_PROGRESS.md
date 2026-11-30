# Feature-restore progress (2026-11-29)

Goal: every script gets back ALL its original features (source of truth = GitHub commit d2d2c6b0,
downloaded to scratchpad `old/Scripts`). Original engine code is kept verbatim; only the RenLib
loader is swapped for `Ren.UI.Start(Session)` and a Session cleanup is added.

## Done (syntax-checked)
- Loaders/manifest.json restored from GitHub (placeId arrays, BloxFruit.lua).
- Loaders/MainHub: idsOf accepts one id or a list ("placeId": [..]).
- Restored unchanged: BloxFruit.lua, FischTest.lua, PositionManagementUtilitie.lua, mm2.lua.
- Criminality: engine -> Modules/Special/Criminality.lua (Game.new(RenLib)), original UI in script
  (lockpick magnifier, doors, instant interact, money, FPS booster, original ESP colors, friends/blacklist).
  DescendantAdded only connected while Instant Interact / FPS Booster is on.
- HollowPoint: engine -> Modules/Special/HollowPoint.lua (Game.new(Library, Session)), original UI in script.
- Single-file originals + session cleanup: Masacre, OperationOne, ParkourRecorder, Quickdraw-V1,
  RenU-V4 (keeps its own session system), VideoRecorder, Weaponary, CarSPM, Fish.lua.
  Filler text removed ("No Jump Cooldown always active", Anti-Death paragraphs/prints, info labels).

## Left to do (done 2026-11-30)
- Skyven, BrainrotSniper, UIDumperAlpha: originals used custom GUIs; compare features of the
  RenLib reworks with the originals and restore anything missing.
- Delete now-unused Special adapters (Masacre, OperationOne, Quickdraw, Weaponary, CarSPM, Fisch?)
  after checking nothing imports them (ScriptMaker generator / RenU).
- Update SCRIPTING.md (engine-in-adapter pattern, scripts keep original ESP styles).
- Re-run luacheck on everything, then tell the user which files to re-upload to RoScripts.

Build tools (scratchpad): split.py (build / build_single), b_*.py per script, audit.py, luacheck.py.

## Finished 2026-11-30
- Skyven, BrainrotSniper, UIDumperAlpha restored to their originals (own windows) + session cleanup.
- Unused Special adapters deleted (only Criminality + HollowPoint remain). Universal modules kept for the Script Maker / new scripts.
- SCRIPTING.md: "never remove a feature" rule, engine-in-adapter and single-body patterns.
- Audit: every original control present in all 14 scripts; 48 files pass the syntax check; all manifest links exist.

# Phase 2 (2026-11-30): improve every script, no feature loss, low-UNC support
Rules from user: never remove/worsen features; no "incalculated" technique swaps (e.g. ImageUI ESP -> Highlights,
simulated clicks instead of remotes); keep original colors/readability; better perf on weak hardware;
support low-UNC executor profiles (Xeno/Solara-like) where possible without changing techniques:
if a needed executor function is missing, disable only that feature and tell the user.
Scripts/*.lua are now the source of truth (do NOT re-run scratchpad b_*.py builds).

Done:
- Core 1.1.0: Ren.Drawing (real Drawing or GUI stand-in with same API), Ren.Has(...).
- RenLib 9.2.1 (+Bêta copy): native Library:RegisterKeybind + IsCapturingKeybind. BUG FIXED: scripts' old
  polyfill indexed KeybindList/KeybindDefaults which 9.2 lacks -> HollowPoint, Masacre, OperationOne,
  Quickdraw, RenU, Weaponary, CarSPM crashed on load.
Next: per-script full read + improvements (add `local Drawing = Ren.Drawing` to Drawing users).
Per-script pass done: Criminality (prompt scan sliced, vault highlight slots 5/s, money-pickup capability notice),
HollowPoint (Drawing fallback, live camera, bbox alloc), Masacre (friend cache, killer cache 4/s, jump-cooldown probe,
live camera), OperationOne (candidate cache per frame + dedupe, part cache, ESP leak fix, no GetDebugId, Env flag),
Weaponary (label writes only on change, raycast filter 4/s, GetPlayerByUserId, filler prints removed),
Quickdraw (friend cache, weak history, loops stop with session), RenU (ESP thread leak, invisibility restore bugs,
mobile fly via MoveDirection, live camera, filler paragraph).
Next: ParkourRecorder, VideoRecorder, CarSPM, Fish, Skyven, BrainrotSniper, UIDumper, then final pass.
Phase 2 finished (2026-11-30): also ParkourRecorder (stopRecording/stopReplay forward decl bug, VIM probe, loops end
with session), Skyven (stopFlying forward decl bug, player ESP after respawn bug, O(n) ESP lookup, auto-task double
loop bug, getconnections-aware claiming, mobile fly), BrainrotSniper (on-screen warnings, VIM probe, close -> session),
UIDumper (default-instance cache + yields, close -> session), VideoRecorder (live camera), CarSPM (label on change),
Fisch (auto-reel capability status only; technique untouched).
Verified: 20 files syntax OK, all original controls present, no use-before-define, diffs reviewed vs originals.
Not pushed: RenHubUILib RenLib.lua/RenLibBêta.lua 9.2.1 (native RegisterKeybind) must be pushed for the fix to reach players.
