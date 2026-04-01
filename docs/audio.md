# Audio plan — Hell on Zombie Earth

Stack: **Howler.js** in `src/game/Audio.ts` (`GameAudio`), **use-sound** + **`useAudioUnlock`** in `src/App.tsx` for UI clicks and browser unlock.

## Music / beds (always looping while playing)

| Asset | Role | When / how |
|-------|------|------------|
| `music_orchestral_chase.wav` | Epic orchestral chase ([Emma_MA CC0](https://opengameart.org/content/determined-pursuit-epic-orchestra-loop)) | Primary bed — strings/horns/drive; `setMix` scales with mood & threat |
| `music_orchestral_dungeon.ogg` | Orchestral dungeon ([MintoDog CC0](https://opengameart.org/content/great-labyrinthorchestral-dungeon-music)) | Second layer — weight / emotion |
| `music_symphonic_metal.wav` | Symphonic metal ([nene CC0](https://opengameart.org/content/boss-battle-2-symphonic-metal)) | Guitars + orchestra; loop file per pack readme |

## World / atmosphere (background)

| Asset | Role | When / how |
|-------|------|------------|
| `sfx_distant_impact.ogg`, `sfx_distant_impact_b.ogg` | Distant collapses / battle rumble | Two heavy `doorClose` variants, played slower so they read as far-off city destruction (not metal-pot pings) |
| `sfx_stomp.ogg` | Titan / mega-demon footfall | Heaviest `doorClose` variant, low playback rate, separate timer |

## Foley (player)

| Asset | Role | When / how |
|-------|------|------------|
| `sfx_footstep.ogg` | Run steps | When grounded, moving; cadence from speed; quieter in silent zones |
| `sfx_jump.ogg` | Vault / push off | Athletic exertion, not cartoon boing |
| `sfx_mantle.ogg` | Climb ruined geometry | Stressed wood/metal when mantle starts |
| `sfx_swing.ogg` | Melee whoosh | Fast blade air |
| `sfx_silent_dread.ogg` | “Too quiet” | Longer creak when silent ambush window starts (not recycled swing) |
| `sfx_sting_run.ogg` | Sharp “go” sting | When silent zone ends (`knifeSlice` layer) |
| `sfx_sting_gameover.ogg` | Death accent | Layered in `playDeath()` |
| `sfx_restart.wav` | Run reset | Start of `restart()` (after death) |

## Combat / tools

| Asset | Role | When / how |
|-------|------|------------|
| `sfx_melee_hit.ogg` | Blade connect | After `tryMeleeHit()` succeeds (slice, not “loot” FX) |
| `sfx_barricade.ogg` | Drop barricade | On **E** when barricade is placed |
| `sfx_beacon.ogg` | Throw lure | Industrial latch/magnet toss — **not** coin/RPG jingle |

## Damage / death

| Asset | Role | When / how |
|-------|------|------------|
| `sfx_hurt.ogg` | Body blow / claw | Heavy chop when you take damage; distinct from blade hit |
| Death combo | Lethal | `playDeath()`: hurt-like + distant impact |

## Special beats (design)

| Cue | Implementation |
|-----|----------------|
| Silent “…too quiet.” stretch | `playSilentZone()` → `sfx_silent_dread`; `setMix` ducks bed; `update()` skips distant/stomp when `silent01` is high |
| Pause | `AudioContext` **suspend** / **resume** with game pause |

## UI

| Asset | Role |
|-------|------|
| `sfx_ui_click.wav` | Pause, Debug, Camera HUD buttons (`use-sound`) |

## Future ideas (not wired)

- Per-enemy vocals or layer by enemy count
- 3D positional audio (e.g. beacons, barricades) via Three.js `Audio` + Howler buffers or a small bridge module

## File map

| File | Responsibility |
|------|----------------|
| `src/game/Audio.ts` | All in-world Howls, mix, footstep/distant/stomp logic |
| `src/game/Game.ts` | Calls `GameAudio` on jump, attack, barricade, beacon, damage, death, silent zone |
| `src/hooks/useAudioUnlock.ts` | Resume Howler context on first user gesture |
| `src/App.tsx` | `useSound` for HUD; mounts unlock hook |

Browsers may block audio until a user gesture; `useAudioUnlock` + repeated `ensureMusic()` make all three beds start as soon as the context runs.

## Credits

See `public/assets/LICENSES.md` for links and licenses (CC0 sources).
