# Godot Migration - Phase 5 Audio System Checklist

## Status
- Date: 2026-04-08
- Branch: `migration/godot`
- Result: Phase 5 baseline implemented and validated

## Deliverables
- [x] Godot-native audio manager added (`scripts/audio/audio_manager.gd`)
- [x] Audio buses configured at runtime
  - [x] `Music`
  - [x] `SFX`
  - [x] `UI` (reserved for UI hooks)
- [x] Layered music beds restored
  - [x] `music_orchestral_chase.wav`
  - [x] `music_orchestral_dungeon.ogg`
  - [x] `music_symphonic_metal.wav`
- [x] Dynamic mix driver implemented
  - [x] mood/threat-driven volume curves
  - [x] silent-zone ducking support
  - [x] pitch/rate tension scaling
- [x] SFX event mapping restored
  - [x] jump / mantle / swing / melee-hit
  - [x] hurt / death / restart
  - [x] beacon / barricade
  - [x] distant impacts / stomps / footsteps
  - [x] sting + silent cues
- [x] Gameplay-to-audio signal wiring in bootstrap
  - [x] player signals
  - [x] enemy signals
  - [x] tool-triggered SFX
- [x] Audio pause integration
  - [x] bus mute/unmute tied to pause state

## Asset Migration
- [x] Copied audio assets from web project into `godot/audio/`
- [x] Ran Godot import pipeline (`--import`) for new assets

## Files Added / Updated
- `godot/scripts/audio/audio_manager.gd` (new)
- `godot/scripts/core/bootstrap.gd` (audio event/mix wiring)
- `godot/scripts/player/player_controller.gd` (jump/mantle signals)
- `godot/scripts/enemy/enemy_manager.gd` (hurt/death/hit signals)
- `godot/scripts/world/tool_manager.gd` (barricade/beacon signals)
- `godot/scenes/Main.tscn` (AudioManager script wiring)

## Validation
- [x] Headless project run succeeds after imports
- [x] MCP `run_project` succeeds
- [x] MCP `get_debug_output` reports no script/runtime errors
- [x] Phase 5 bootstrap logs appear in runtime output

## Notes
- UI click sounds are available in the audio bank, but full menu/UI bus routing can be expanded in later polish.
- Current mixer mirrors web behavior while using Godot-native buses and stream players.
