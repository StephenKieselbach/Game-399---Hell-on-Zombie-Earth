# Godot Migration - Phase 0 Execution Checklist

## Status
- Date: 2026-04-08
- Branch: `migration/godot`
- Owner: AI-assisted migration
- Result: Phase 0 baseline scaffolded

## Deliverables
- [x] `godot/` project root created
- [x] Godot folder layout added (`scenes`, `scripts`, `resources`, `audio`, `models`, `debug`)
- [x] `godot/project.godot` created (Godot 4.6 feature flag, main scene, physics tick)
- [x] Input map parity actions added:
  - [x] `move_forward`, `move_back`, `move_left`, `move_right`
  - [x] `sprint`, `jump`, `attack`
  - [x] `place_barricade`, `throw_beacon`
  - [x] `pause`, `debug_toggle`, `camera_toggle`
  - [x] `look_up`, `look_down`
- [x] `godot/scenes/Main.tscn` created with core placeholder nodes
- [x] `godot/scripts/core/bootstrap.gd` added for startup/input parity logging
- [x] Migration checklist/parity tracker doc added

## MCP Validation
- [x] `get_godot_version` works (4.6.2)
- [x] `create_scene` succeeded for `scenes/Main.tscn`
- [x] `run_project` succeeds on `godot/` baseline

## Notes
- This is intentionally a thin scaffold, not gameplay logic.
- Input bindings mirror the web prototype controls so Phase 1 tuning can begin immediately.
