# Godot Migration - Phase 4 Systems + HUD Checklist

## Status
- Date: 2026-04-08
- Branch: `migration/godot`
- Result: Phase 4 baseline implemented and validated

## Deliverables
- [x] Tool mechanics migrated
  - [x] Barricade placement (`E`) with cooldown + stamina cost
  - [x] Beacon throw (`Q`) with cooldown + stamina cost + TTL
  - [x] Tool runtime status line in HUD
- [x] Enemy interactions with tools
  - [x] Enemy slowdown in barricade zones
  - [x] Beacon distraction weighting in enemy target selection
- [x] Player stamina system
  - [x] Sprint drain
  - [x] Ground/air regen
  - [x] Tool stamina consumption API
- [x] HUD parity expansion
  - [x] Distance + best distance
  - [x] Health %
  - [x] Stamina %
  - [x] Threat %
  - [x] Enemy counts/status
  - [x] Tool counts/cooldowns
- [x] Pause + debug toggles
  - [x] Pause (`P`) halts gameplay processing
  - [x] Debug toggle (`F3`) controls `DebugRoot` visibility
- [x] Best-distance persistence
  - [x] Save/load via `ConfigFile` at `user://save.cfg`

## Files Added / Updated
- `godot/scripts/world/tool_manager.gd` (new)
- `godot/scripts/player/player_controller.gd` (stamina + utility methods)
- `godot/scripts/enemy/enemy_manager.gd` (tool-aware targeting/slow + threat getter)
- `godot/scripts/core/bootstrap.gd` (HUD, pause/debug, persistence wiring)
- `godot/scenes/Main.tscn` (ToolManager wiring + UI text update)

## Validation
- [x] Headless Godot run succeeds
- [x] MCP `run_project` succeeds
- [x] MCP `get_debug_output` reports no runtime/script errors

## Notes
- Debug visualization content is still minimal; richer overlays are scheduled for later polish/perf phase.
- Persistence currently stores best distance only, matching Phase 4 scope.
