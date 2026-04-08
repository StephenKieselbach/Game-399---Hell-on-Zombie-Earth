# Godot Migration - Phase 6 Checklist (Visual Mood + Debug + Perf)

## Scope
- Port mood-driven environment shifts (fog/light/background) from distance/threat/silence inputs.
- Add background titan/set-piece proxy behavior tied to progression.
- Restore debug overlays for combat/navigation diagnostics.
- Add low-risk optimization pass for chunk visibility and enemy update cost.

## Implemented
- Added `godot/scripts/world/visual_manager.gd` and wired it in `Main.tscn` as `WorldVisuals`.
- Added `WorldEnvironment`, `DirectionalLight3D`, and `TitanProxy` node stack under `WorldVisuals`.
- Wired `bootstrap.gd` to call `set_visual_mix(mood01, threat01, silent01, time_s)` every frame.
- Added `godot/scripts/debug/debug_manager.gd` and attached to `DebugRoot`.
- Debug overlay includes:
  - player wire box
  - melee cone
  - enemy wire boxes
  - enemy aggro radius rings
  - beacon radius rings
- Extended managers for debug data:
  - `enemy_manager.gd`: `get_debug_enemies()`
  - `tool_manager.gd`: `get_debug_beacons()`
  - `player_controller.gd`: `get_yaw()`
- Perf pass:
  - `chunk_manager.gd`: visible chunk culling via `visible_ahead_chunks` / `visible_behind_chunks`.
  - `enemy_manager.gd`: half-frame enemy update throttling and far-distance sim skip (`max_sim_distance`).

## Validation
- Scene wiring updated: `Main.tscn` load steps/resources and node scripts are valid.
- Bootstrap phase text updated to Phase 6.
- Designed to remain parity-safe with existing pause/debug toggles and audio mix loop.

## Notes
- World collider line rendering from all chunk shapes can be added in a follow-up pass if needed.
- Phase 7 should focus on parity audit, regression cleanup, and cutover docs.
