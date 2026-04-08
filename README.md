# Hell on Zombie Earth

Primary playable build is now the **Godot 4.6** migration under `godot/`.
The original React + Three.js implementation remains in this repo as a historical prototype/reference.

## Requirements
- Godot 4.6.x

## Run (Godot - primary)
- Open `godot/project.godot` in the Godot editor and press Play.
- Or run headless validation:
```powershell
& "C:\path\to\Godot_v4.6.x_console.exe" --path ".\godot" --headless --quit
```

## Controls
- `W/A/S/D`: move
- `Shift`: sprint
- `Space`: jump
- `Mouse1`: melee attack
- `E`: place barricade
- `Q`: throw beacon
- `V`: toggle first/third person camera
- `P`: pause
- `F3`: debug overlay toggle
- `ArrowUp` / `ArrowDown`: look pitch adjust

## Migration Status
- All migration phases are complete (`MIGRATION.md`).
- Phase checklists are in `docs/` (`godot-phase0-checklist.md` through `godot-phase7-checklist.md`).
- The web client is retained as prototype reference only and is no longer the primary runtime target.

