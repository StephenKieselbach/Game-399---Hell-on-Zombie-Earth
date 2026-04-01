import { Howl, Howler } from "howler";
import * as THREE from "three";

const ASSETS = {
  /** Epic orchestral chase (strings, horns, drums) — CC0 */
  music: "/assets/audio/music_orchestral_chase.wav",
  /** Orchestral dungeon / emotional weight — CC0 OGG */
  musicPassages: "/assets/audio/music_orchestral_dungeon.ogg",
  /** Symphonic metal loop (guitars + orchestra) — CC0; pack note: use “opening” file as seamless loop */
  musicChaseBeat: "/assets/audio/music_symphonic_metal.wav",
  distantImpact: "/assets/audio/sfx_distant_impact.ogg",
  distantImpactB: "/assets/audio/sfx_distant_impact_b.ogg",
  stomp: "/assets/audio/sfx_stomp.ogg",
  meleeHit: "/assets/audio/sfx_melee_hit.ogg",
  swing: "/assets/audio/sfx_swing.ogg",
  jump: "/assets/audio/sfx_jump.ogg",
  barricade: "/assets/audio/sfx_barricade.ogg",
  beacon: "/assets/audio/sfx_beacon.ogg",
  hurt: "/assets/audio/sfx_hurt.ogg",
  footstep: "/assets/audio/sfx_footstep.ogg",
  mantle: "/assets/audio/sfx_mantle.ogg",
  stingRun: "/assets/audio/sfx_sting_run.ogg",
  stingGameOver: "/assets/audio/sfx_sting_gameover.ogg",
  restart: "/assets/audio/sfx_restart.wav",
  silentDread: "/assets/audio/sfx_silent_dread.ogg"
} as const;

function sfx(src: string, pool = 6) {
  return new Howl({ src: [src], preload: true, pool, html5: false });
}

export type GameAudioMix = { mood01: number; threat01: number; silent01: number };

/**
 * Game mix: orchestral chase + orchestral layer + symphonic metal loops + SFX.
 */
export class GameAudio {
  private music: Howl;
  private musicPassages: Howl;
  private musicChaseBeat: Howl;
  private distantImpact: Howl;
  private distantImpactB: Howl;
  private stomp: Howl;
  private meleeHit: Howl;
  private swing: Howl;
  private jump: Howl;
  private barricade: Howl;
  private beacon: Howl;
  private hurt: Howl;
  private footstep: Howl;
  private mantle: Howl;
  private stingRun: Howl;
  private stingGameOver: Howl;
  private restart: Howl;
  private silentDread: Howl;

  private nextExplosionAt = 0;
  private nextStompAt = 0;
  private nextFootstepAt = 0;
  private footIx = 0;

  constructor() {
    this.music = new Howl({
      src: [ASSETS.music],
      loop: true,
      volume: 0,
      preload: true,
      html5: false
    });
    this.musicPassages = new Howl({
      src: [ASSETS.musicPassages],
      loop: true,
      volume: 0,
      preload: true,
      html5: false
    });
    this.musicChaseBeat = new Howl({
      src: [ASSETS.musicChaseBeat],
      loop: true,
      volume: 0,
      preload: true,
      html5: false
    });
    this.distantImpact = sfx(ASSETS.distantImpact);
    this.distantImpactB = sfx(ASSETS.distantImpactB);
    this.stomp = sfx(ASSETS.stomp);
    this.meleeHit = sfx(ASSETS.meleeHit, 4);
    this.swing = sfx(ASSETS.swing, 4);
    this.jump = sfx(ASSETS.jump);
    this.barricade = sfx(ASSETS.barricade);
    this.beacon = sfx(ASSETS.beacon);
    this.hurt = sfx(ASSETS.hurt, 4);
    this.footstep = sfx(ASSETS.footstep, 4);
    this.mantle = sfx(ASSETS.mantle);
    this.stingRun = sfx(ASSETS.stingRun);
    this.stingGameOver = sfx(ASSETS.stingGameOver);
    this.restart = sfx(ASSETS.restart, 3);
    this.silentDread = sfx(ASSETS.silentDread, 2);
  }

  /**
   * Keep all music loops running once the audio context is allowed (call every frame early in the game loop).
   */
  ensureMusic() {
    if (!this.music.playing()) this.music.play();
    if (!this.musicPassages.playing()) this.musicPassages.play();
    if (!this.musicChaseBeat.playing()) this.musicChaseBeat.play();
  }

  /** @deprecated use ensureMusic */
  startIfNeeded() {
    this.ensureMusic();
  }

  suspend() {
    void Howler.ctx?.suspend();
  }

  resume() {
    void Howler.ctx?.resume();
    this.ensureMusic();
  }

  setMix({ mood01, threat01, silent01 }: GameAudioMix) {
    const masterTarget = THREE.MathUtils.lerp(0.55, 0.92, threat01) * (1 - 0.92 * silent01);
    Howler.volume(masterTarget);

    const duck = 1 - 0.9 * silent01;
    // Dense mastered sources — keep peaks sane; still loud enough to read as “soundtrack”
    const primary =
      THREE.MathUtils.lerp(0.26, 0.48, mood01) * THREE.MathUtils.lerp(0.82, 1.0, threat01) * duck;
    this.music.volume(Math.min(primary, 1));

    const secondary =
      THREE.MathUtils.lerp(0.14, 0.34, mood01) * THREE.MathUtils.lerp(0.42, 1.0, threat01) * duck;
    this.musicPassages.volume(Math.min(secondary, 1));

    const beat =
      THREE.MathUtils.lerp(0.14, 0.38, mood01) * THREE.MathUtils.lerp(0.65, 1.0, threat01) * duck;
    this.musicChaseBeat.volume(Math.min(beat, 1));

    const rate = THREE.MathUtils.lerp(0.94, 1.05, threat01 * 0.55 + mood01 * 0.45) * (1 - 0.05 * silent01);
    this.music.rate(THREE.MathUtils.clamp(rate, 0.9, 1.1));
    // Slightly offset second loop rhythm so beds don’t “phase” as one
    this.musicPassages.rate(THREE.MathUtils.clamp(rate * 0.985, 0.88, 1.06));
    const beatRate =
      THREE.MathUtils.lerp(0.96, 1.06, threat01 * 0.6 + mood01 * 0.4) * (1 - 0.03 * silent01);
    this.musicChaseBeat.rate(THREE.MathUtils.clamp(beatRate, 0.92, 1.1));
  }

  update(t: number, threat01: number, silent01: number, footstep01: number, dt: number) {
    if (!Howler.ctx) return;
    if (silent01 > 0.8) return;

    // Distant city war: muffled structural collapses / slams (not bright metal hits)
    if (t >= this.nextExplosionAt) {
      const spacing = THREE.MathUtils.lerp(5.0, 1.6, Math.min(1, threat01 * 0.8 + t * 0.003));
      this.nextExplosionAt = t + spacing + Math.random() * spacing;
      const vol = 0.07 + threat01 * 0.2;
      const v = vol * (0.85 + Math.random() * 0.35);
      const r = 0.52 + Math.random() * 0.28;
      if (Math.random() < 0.45) {
        this.distantImpact.volume(v * 1.05);
        this.distantImpact.rate(r);
        this.distantImpact.play();
      } else {
        this.distantImpactB.volume(v);
        this.distantImpactB.rate(r * 0.9);
        this.distantImpactB.play();
      }
    }

    if (t >= this.nextStompAt) {
      const spacing = THREE.MathUtils.lerp(6.0, 2.5, Math.min(1, t * 0.002));
      this.nextStompAt = t + spacing + Math.random() * spacing;
      this.stomp.volume(0.12 + threat01 * 0.15);
      this.stomp.rate(0.48 + Math.random() * 0.14);
      this.stomp.play();
    }

    if (silent01 < 0.85 && footstep01 > 0.15 && t >= this.nextFootstepAt) {
      this.nextFootstepAt = t + THREE.MathUtils.lerp(0.38, 0.22, footstep01);
      const fVol = 0.18 * footstep01 * (0.88 + (this.footIx % 3) * 0.06);
      this.footIx++;
      this.footstep.volume(fVol);
      this.footstep.rate(0.88 + Math.random() * 0.1);
      this.footstep.play();
    }
  }

  playMeleeSwing(vol = 0.32) {
    this.swing.volume(vol);
    this.swing.rate(0.88 + Math.random() * 0.12);
    this.swing.play();
  }

  playHit(strength = 0.25) {
    this.meleeHit.volume(strength * 2.0);
    this.meleeHit.rate(0.85 + Math.random() * 0.1);
    this.meleeHit.play();
  }

  playJump(vol = 0.42) {
    this.jump.volume(vol);
    this.jump.rate(0.9 + Math.random() * 0.08);
    this.jump.play();
  }

  playBarricade(vol = 0.58) {
    this.barricade.volume(vol);
    this.barricade.rate(0.86 + Math.random() * 0.1);
    this.barricade.play();
  }

  playBeacon(vol = 0.46) {
    this.beacon.volume(vol);
    this.beacon.rate(0.82 + Math.random() * 0.08);
    this.beacon.play();
  }

  playHurt(vol = 0.55) {
    this.hurt.volume(vol);
    this.hurt.rate(0.82 + Math.random() * 0.08);
    this.hurt.play();
  }

  playDeath() {
    this.hurt.volume(0.82);
    this.hurt.rate(0.68);
    this.hurt.play();
    this.stingGameOver.volume(0.48);
    this.stingGameOver.rate(0.72);
    this.stingGameOver.play();
    this.distantImpact.volume(0.4);
    this.distantImpact.rate(0.48);
    this.distantImpact.play();
  }

  /** Ruined-building stress when “too quiet” begins — not a combat swing */
  playSilentZone(vol = 0.22) {
    this.silentDread.volume(vol);
    this.silentDread.rate(0.62 + Math.random() * 0.08);
    this.silentDread.play();
  }

  /** After silent zone — sharp “move now” slice */
  playRunSting(vol = 0.52) {
    this.stingRun.volume(vol);
    this.stingRun.rate(0.92 + Math.random() * 0.06);
    this.stingRun.play();
  }

  playMantle(vol = 0.52) {
    this.mantle.volume(vol);
    this.mantle.rate(0.88 + Math.random() * 0.08);
    this.mantle.play();
  }

  playRestart(vol = 0.38) {
    this.restart.volume(vol);
    this.restart.rate(0.92);
    this.restart.play();
  }

  dispose() {
    this.music.unload();
    this.musicPassages.unload();
    this.musicChaseBeat.unload();
    this.distantImpact.unload();
    this.distantImpactB.unload();
    this.stomp.unload();
    this.meleeHit.unload();
    this.swing.unload();
    this.jump.unload();
    this.barricade.unload();
    this.beacon.unload();
    this.hurt.unload();
    this.footstep.unload();
    this.mantle.unload();
    this.stingRun.unload();
    this.stingGameOver.unload();
    this.restart.unload();
    this.silentDread.unload();
  }
}
