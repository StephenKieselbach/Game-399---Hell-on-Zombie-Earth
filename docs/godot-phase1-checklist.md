# Godot Migration - Phase 1 Vertical Slice Checklist

## Status
- Date: 2026-04-08
- Branch: `migration/godot`
- Result: Phase 1 baseline implemented and runnable

## Deliverables
- [x] `CharacterBody3D` player controller
  - [x] Forward bias endless movement
  - [x] Strafe + sprint multiplier
  - [x] Jump + gravity
  - [x] Prototype mantle probe (ray-based)
- [x] Camera rig
  - [x] First-person mode
  - [x] Third-person follow with smoothing
  - [x] Toggle parity on `camera_toggle` (`V`)
  - [x] Arrow up/down pitch controls
- [x] Simple traversal test map
  - [x] Ground collider + visible mesh
  - [x] Two obstacle blocks with colliders + visible mesh
- [x] HUD readouts
  - [x] Speed
  - [x] Grounded
  - [x] Mantle state
  - [x] Camera mode

## Files Added / Updated
- `godot/scripts/player/player_controller.gd`
- `godot/scripts/player/camera_rig.gd`
- `godot/scripts/core/bootstrap.gd`
- `godot/scenes/Main.tscn`

## MCP / Runtime Verification
- [x] `run_project` launches successfully
- [x] `get_debug_output` shows bootstrap logs and no parser/runtime errors
- [x] Headless parse test succeeds via Godot console executable

## Notes
- Mantle is currently a prototype assist and will be refined in Phase 2 with full obstacle/chunk context.
- Visuals are intentionally placeholder geometry for tuning movement feel before content migration.
