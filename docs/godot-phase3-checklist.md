# Godot Migration - Phase 3 Enemy + Combat Checklist

## Status
- Date: 2026-04-08
- Branch: `migration/godot`
- Result: Phase 3 baseline implemented and validated

## Deliverables
- [x] Enemy archetypes implemented
  - [x] weak
  - [x] strong
  - [x] lurker
- [x] Spawn director implemented
  - [x] rear pressure spawns
  - [x] front ambush spawns
  - [x] distance-gated strong/lurker ramp
- [x] Chase steering behavior
  - [x] lane bias toward player
  - [x] lurker dash behavior
- [x] Melee rules implemented
  - [x] melee cone check from player forward
  - [x] weak enemies die from melee
  - [x] strong enemies largely ignore melee
  - [x] lurker takes multi-hit damage
- [x] Contact damage + death loop
  - [x] weak = 10
  - [x] strong = 20
  - [x] lurker = 12
  - [x] cooldown-based contact hits
  - [x] death message + click-to-restart

## Files Added / Updated
- `godot/scripts/enemy/enemy_manager.gd` (new)
- `godot/scripts/player/player_controller.gd` (health/alive/damage/revive)
- `godot/scripts/core/bootstrap.gd` (attack dispatch + HUD/death handling)
- `godot/scenes/Main.tscn` (EnemyManager wiring)

## Validation
- [x] Headless Godot run succeeds
- [x] MCP `run_project` succeeds
- [x] MCP `get_debug_output` shows no parser/runtime errors
- [x] Runtime logs show Phase 3 bootstrap + input parity

## Notes
- This is gameplay parity baseline, not final combat polish.
- Beacon-distraction weighting hook is deferred to Phase 4 tool migration where beacon entities are introduced.
