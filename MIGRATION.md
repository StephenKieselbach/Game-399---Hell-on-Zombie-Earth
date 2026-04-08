# Hell on Zombie Earth - Migration Plan to Godot

## Goal
Migrate the playable MVP from React + Three.js to Godot (4.6.x), preserving current gameplay feel while improving long-term maintainability, iteration speed, and engine-native tooling.

---

## Migration Principles
- Preserve gameplay first, polish second.
- Ship in thin vertical slices (playable each phase).
- Keep old project as reference; do not attempt a one-shot rewrite.
- Treat this as feature parity + selective upgrades.
- Use data-driven configs (enemy stats, spawn pacing, audio mix) early.

---

## Current Feature Inventory (to carry over)
- Endless-runner movement: forward momentum, strafe, sprint, jump, mantle/climb.
- First/third-person camera toggle.
- Melee attack with weak-enemy damage rules.
- Enemy types: weak, strong, lurker; spawning ahead and behind.
- Barricade + beacon tools and enemy distraction/slow logic.
- Health, stamina, distance, best-distance HUD.
- Pause/debug toggles, basic debug visualization.
- Dynamic mood/threat systems for visuals and audio.
- Layered audio: orchestral + symphonic metal beds + SFX.
- Asset usage from `public/assets` plus source packs/licensing docs.

---

## Target Godot Architecture

### Scene Tree (high-level)
- `Main.tscn`
  - `WorldRoot` (streamed chunks)
  - `Player` (CharacterBody3D)
  - `CameraRig` (first/third switch)
  - `EnemyManager`
  - `ToolManager` (barricade/beacon)
  - `AudioManager`
  - `UIRoot` (HUD + menus)
  - `DebugRoot`

### Script Layout
- `scripts/core/` - game state, event bus, config
- `scripts/player/` - movement, combat, camera
- `scripts/enemy/` - AI states, steering, spawn logic
- `scripts/world/` - chunk generation and colliders
- `scripts/audio/` - music layers, SFX routing
- `scripts/ui/` - HUD + pause + debug UI
- `scripts/debug/` - overlays/gizmos

### Data
- `resources/config/*.tres` for tunables:
  - player stats
  - enemy archetypes
  - spawn pacing curves
  - audio mix curves

---

## Multi-Phase Migration Plan

## Execution Status
- [x] Phase 0 complete on branch `migration/godot` (Godot scaffold + input parity + MCP run verification).
- [x] Phase 1 baseline complete (player movement + camera toggle + test map + HUD diagnostics).
- [x] Phase 2 baseline complete (chunk streaming + lane bounds + inside segment prototype + deterministic seed).
- [x] Phase 3 baseline complete (enemy archetypes + spawn director + melee/contact damage + death/restart loop).
- [x] Phase 4 baseline complete (tools + stamina/health HUD + pause/debug toggles + best-distance persistence).
- [x] Phase 5 baseline complete (Godot audio buses + layered music + SFX event mapping + dynamic mix).
- [x] Phase 6 baseline complete (mood visuals + titan proxy + debug overlays + perf throttles).
- [x] Phase 7 complete (parity validation + cutover docs + web backlog archive).

## Phase 0 - Foundation and Repo Setup
Objective: Establish a clean Godot workspace with migration guardrails.

Tasks:
- Create `godot/` project root (or dedicated branch root if preferred).
- Configure Godot 4.6 project settings (physics tick, input map, default environment).
- Add folder structure: scenes/scripts/resources/audio/models/debug.
- Define input actions equivalent to current controls:
  - move, sprint, jump, attack, place_barricade, throw_beacon, pause, debug_toggle, camera_toggle, look_up/down.
- Add migration checklist and parity tracker in docs.

Acceptance criteria:
- Godot project opens and runs empty scene reliably.
- Input map complete and tested with print-debug.
- Team can launch from MCP (`launch_editor`, `run_project`).

---

## Phase 1 - Core Player Controller Vertical Slice
Objective: Recreate movement and camera feel in Godot without enemies.

Tasks:
- Implement `CharacterBody3D` controller:
  - forward bias/endless motion
  - strafe + sprint
  - jump + gravity
  - mantle prototype (raycasts + ledge checks)
- Implement camera rig:
  - first person
  - third person follow with smoothing
  - key toggle parity (`V`)
- Add simple test map and collision blocks.
- Add HUD readouts for speed, grounded, mantle state.

Acceptance criteria:
- Movement feel approximately matches current MVP.
- No clipping through basic geometry.
- First/third-person toggle stable.

---

## Phase 2 - World Chunking and Traversal Space
Objective: Replace static test map with endless chunked urban lanes.

Tasks:
- Build chunk spawner/streamer (forward load, rear unload).
- Port lane boundaries and collider strategy.
- Instantiate placeholder/proxy level geometry first, then model instances.
- Add inside-building traversal segments (simple portals/volumes).
- Add deterministic seed option for reproducible test runs.

Acceptance criteria:
- World streams without stutter for several minutes.
- Colliders remain stable across chunk spawn/despawn.
- Inside/outside transitions playable.

---

## Phase 3 - Enemy AI and Combat Rules
Objective: Restore chase loop and combat constraints.

Tasks:
- Implement enemy archetypes (weak, strong, lurker) as scenes + config resources.
- Add spawn director with rear pressure + front ambush logic.
- Port target-selection behavior (player/beacon weighting).
- Implement melee hit cone and damage rules:
  - weak dies from melee
  - strong largely resists/ignores melee (per design)
- Add contact damage and cooldown.

Acceptance criteria:
- Enemy pressure curve feels like current game.
- Weak/strong/lurker behavior distinctions are obvious.
- Death/restart loop functions.

---

## Phase 4 - Tools, Stamina, Health, and HUD Parity
Objective: Restore all key player systems and UI parity.

Tasks:
- Port barricade placement and beacon throw mechanics.
- Port stamina drain/regen rules.
- Port health system and death conditions.
- Build HUD (distance, best distance, health, stamina, threat, enemy counts).
- Persist best distance (Godot `ConfigFile` or JSON save).
- Re-add pause menu + debug toggles.

Acceptance criteria:
- Core loop playable end-to-end with full HUD.
- Best-distance persists across sessions.
- Pause/debug/camera toggles work as in MVP.

---

## Phase 5 - Audio System Migration (Godot-native)
Objective: Rebuild music/SFX layering with Godot audio buses.

Tasks:
- Create audio buses: Master, Music, SFX, UI.
- Import current licensed audio assets and map to events.
- Implement dynamic mix driver from mood/threat/silent-zone values.
- Restore key cues:
  - jump/mantle/attack/hit/hurt/death/restart
  - beacon/barricade
  - distant impacts/stomps
  - layered music (orchestral + symphonic metal)
- Add ducking behavior for silent zones.

Acceptance criteria:
- Music always active during run and reacts to gameplay.
- SFX event coverage matches MVP feature set.
- No clipping or runaway volume spikes.

---

## Phase 6 - Visual Mood, Debugging, and Performance Pass
Objective: Reintroduce style and ensure performance headroom.

Tasks:
- Port mood-driven fog/lighting/environment transitions.
- Add titan/background set-piece proxy behavior.
- Recreate debug overlays:
  - player/enemy/world colliders
  - aggro radii
  - melee cone
  - beacon radius
- Profile and optimize:
  - enemy updates
  - chunk streaming
  - draw calls/material batching

Acceptance criteria:
- Visual tone shift over distance is evident.
- Debug tools equivalent to current implementation.
- Stable target FPS on your dev machine for long runs.

---

## Phase 7 - Cutover, Validation, and Decommission
Objective: Officially transition to Godot as source-of-truth.

Tasks:
- [x] Run parity checklist against web MVP.
- [x] Fix highest-impact regressions (none blocking found in Phase 7 audit).
- [x] Update README and setup docs for Godot workflow.
- [x] Archive web-specific backlog and note web client status.
- [x] Decide web client role: keep as historical prototype reference only.

Acceptance criteria:
- [x] Godot build is the primary playable version.
- [x] Migration doc checklist is complete.
- [x] Team onboarding can happen from docs only.

---

## Suggested Branch Strategy
- `migration/godot` (integration branch)
- `migration/godot-phase1-player`
- `migration/godot-phase2-world`
- `migration/godot-phase3-enemies`
- etc., merge each phase into `migration/godot` after playtest signoff.

---

## Risk Register + Mitigations
- Feel mismatch (movement/combat):
  - Mitigation: tune from recorded baseline metrics (speed, jump arc, TTK, spawn density).
- Asset import friction (formats/materials):
  - Mitigation: proxy-first scenes; defer art polish until gameplay stable.
- Scope creep during migration:
  - Mitigation: strict parity gate before net-new features.
- Audio loudness inconsistency:
  - Mitigation: bus-level compression/limiter and per-event normalization.

---

## MCP-assisted Workflow (Godot)
Planned MCP usage per phase:
- `get_godot_version` - verify environment consistency.
- `list_projects` / `get_project_info` - confirm project registration and paths.
- `launch_editor` - open Godot editor for scene/script iteration.
- `run_project` / `stop_project` - quick playtest loops.
- `get_debug_output` - collect runtime errors and warnings.
- `create_scene`, `add_node`, `save_scene` - scaffold common scene structures quickly.

---

## First Execution Sprint (recommended next 3 tasks)
1. Create Godot project skeleton + input map (Phase 0 complete).
2. Implement and tune `CharacterBody3D` movement + camera toggle (Phase 1 baseline).
3. Stand up chunked lane prototype with placeholder geometry (start Phase 2).

Once these are done, we can start parity playtests and lock movement values before AI migration.
