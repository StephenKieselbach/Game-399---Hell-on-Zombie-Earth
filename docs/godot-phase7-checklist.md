# Godot Migration - Phase 7 Checklist (Cutover + Validation + Decommission)

## Objective
Officially transition the project to Godot as the source-of-truth runtime and close migration with parity validation documentation.

## Parity Validation Against Web MVP
- Core movement loop present: forward bias, strafe, sprint, jump, mantle.
- Camera parity present: first/third-person toggle.
- Combat parity present: melee cone; weak/lurker killable; strong resists melee.
- Enemy pressure parity present: rear pressure + front ambush + archetype pacing.
- Tools parity present: barricades (slow) and beacons (distraction).
- HUD parity present: distance, best distance, health, stamina, threat, camera/pause/debug state.
- Persistence parity present: best distance saved via `user://save.cfg`.
- Audio parity present: layered music + event-driven SFX + silent-zone ducking.
- Visual mood parity present: fog/light/background shifts and titan proxy behavior.
- Debug parity present: player/enemy overlays, aggro rings, melee cone, beacon radius.

## Regression Audit
- Headless runtime startup succeeds with no parse/runtime blockers.
- No linter errors on recently edited Phase 6/7 files.
- No blocking regressions found in Phase 7 documentation and startup audit.

## Cutover Actions Completed
- Updated `README.md` to make Godot runtime primary and document controls.
- Updated `MIGRATION.md` execution status and marked Phase 7 complete.
- Archived web-client role and remaining web-specific items in `docs/web-prototype-archive.md`.

## Decision Log
- Godot build is now the primary playable target.
- Web client remains in-repo as historical prototype reference only.
- Future gameplay work should land in `godot/` first.
