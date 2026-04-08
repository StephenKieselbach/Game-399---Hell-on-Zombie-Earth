# Godot Migration - Phase 2 World Streaming Checklist

## Status
- Date: 2026-04-08
- Branch: `migration/godot`
- Result: Phase 2 baseline implemented and validated

## Deliverables
- [x] Chunk spawner/streamer in `scripts/world/chunk_manager.gd`
  - [x] Loads chunks ahead of player
  - [x] Keeps limited chunks behind player
  - [x] Despawns distant chunks
- [x] Lane boundary strategy ported
  - [x] Player `x` clamp in controller (`lane_half_width`)
  - [x] Chunk-side lane wall colliders
- [x] Placeholder/proxy world generation
  - [x] Ground meshes + colliders per chunk
  - [x] Obstacle boxes with deterministic randomization
- [x] Inside-building segment prototype
  - [x] Corridor-like chunk variant every N chunks
  - [x] `Area3D` enter/exit detection
  - [x] Runtime inside-state tracking
- [x] Deterministic seed option
  - [x] `deterministic_seed` toggle
  - [x] `world_seed` export and chunk-seed derivation
- [x] HUD status extension
  - [x] Shows chunk count / inside flag / seed

## Files Added / Updated
- `godot/scripts/world/chunk_manager.gd` (new)
- `godot/scripts/player/player_controller.gd` (lane clamp)
- `godot/scripts/core/bootstrap.gd` (world status line)
- `godot/scenes/Main.tscn` (WorldRoot now managed by chunk manager)

## Validation
- [x] Headless Godot run succeeds
- [x] MCP `run_project` succeeds
- [x] MCP debug output shows chunk bootstrap logs with no runtime errors

## Notes
- Streaming currently uses procedural proxy geometry (intentional for migration speed).
- Inside-building sections are simple corridor volumes for traversal-state parity.
- Next phase (AI/combat) can now use deterministic chunk coordinates for spawn director logic.
