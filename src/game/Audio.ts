import * as THREE from "three";

type Layer = { gain: GainNode; stop: () => void };

export class GameAudio {
  private ctx: AudioContext | null = null;
  private master: GainNode | null = null;
  private layers: Layer[] = [];
  private started = false;
  private nextExplosionAt = 0;
  private nextStompAt = 0;

  constructor() {}

  startIfNeeded() {
    if (this.started) return;
    this.started = true;
    const Ctx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
    this.ctx = new Ctx();
    this.master = this.ctx.createGain();
    this.master.gain.value = 0.6;
    this.master.connect(this.ctx.destination);

    this.layers.push(this.makeRumbleLayer());
    this.layers.push(this.makeWindLayer());
    this.layers.push(this.makeChoirPadLayer());
  }

  setMix(params: { mood01: number; threat01: number; silent01: number }) {
    if (!this.ctx || !this.master) return;
    const { mood01, threat01, silent01 } = params;
    const masterTarget = THREE.MathUtils.lerp(0.55, 0.9, threat01) * (1 - 0.92 * silent01);
    this.master.gain.setTargetAtTime(masterTarget, this.ctx.currentTime, 0.12);

    // layer balances: rumble, wind, choir
    if (this.layers[0]) this.layers[0].gain.gain.setTargetAtTime(THREE.MathUtils.lerp(0.08, 0.28, mood01) * (1 - 0.95 * silent01), this.ctx.currentTime, 0.15);
    if (this.layers[1]) this.layers[1].gain.gain.setTargetAtTime(THREE.MathUtils.lerp(0.06, 0.18, mood01) * (1 - 0.95 * silent01), this.ctx.currentTime, 0.15);
    if (this.layers[2]) this.layers[2].gain.gain.setTargetAtTime(THREE.MathUtils.lerp(0.0, 0.22, mood01) * THREE.MathUtils.lerp(0.2, 1.0, threat01) * (1 - 0.98 * silent01), this.ctx.currentTime, 0.2);
  }

  update(t: number, threat01: number, silent01: number) {
    if (!this.ctx || !this.master) return;
    if (silent01 > 0.8) return;
    const ct = this.ctx.currentTime;

    // explosions in the far distance, more frequent later / higher threat
    if (t >= this.nextExplosionAt) {
      const spacing = THREE.MathUtils.lerp(5.0, 1.6, Math.min(1, threat01 * 0.8 + t * 0.003));
      this.nextExplosionAt = t + spacing + Math.random() * spacing;
      this.playExplosion(ct, 0.12 + threat01 * 0.2);
    }

    // stomps: imply large demons in background
    if (t >= this.nextStompAt) {
      const spacing = THREE.MathUtils.lerp(6.0, 2.5, Math.min(1, t * 0.002));
      this.nextStompAt = t + spacing + Math.random() * spacing;
      this.playStomp(ct, 0.16);
    }
  }

  playHit(strength = 0.25) {
    if (!this.ctx || !this.master) return;
    const ct = this.ctx.currentTime;
    const osc = this.ctx.createOscillator();
    const gain = this.ctx.createGain();
    osc.type = "square";
    osc.frequency.setValueAtTime(180, ct);
    osc.frequency.exponentialRampToValueAtTime(90, ct + 0.08);
    gain.gain.setValueAtTime(strength, ct);
    gain.gain.exponentialRampToValueAtTime(0.001, ct + 0.12);
    osc.connect(gain);
    gain.connect(this.master);
    osc.start(ct);
    osc.stop(ct + 0.13);
  }

  dispose() {
    for (const l of this.layers) l.stop();
    this.layers = [];
    this.master?.disconnect();
    this.ctx?.close();
    this.master = null;
    this.ctx = null;
  }

  private makeRumbleLayer(): Layer {
    const ctx = this.ctx!;
    const master = this.master!;

    const osc = ctx.createOscillator();
    const lfo = ctx.createOscillator();
    const lfoGain = ctx.createGain();
    const gain = ctx.createGain();
    osc.type = "sawtooth";
    osc.frequency.value = 42;
    lfo.type = "sine";
    lfo.frequency.value = 0.12;
    lfoGain.gain.value = 6.5;
    gain.gain.value = 0.12;
    lfo.connect(lfoGain);
    lfoGain.connect(osc.frequency);
    osc.connect(gain);
    gain.connect(master);
    osc.start();
    lfo.start();

    return {
      gain,
      stop: () => {
        osc.stop();
        lfo.stop();
        osc.disconnect();
        lfo.disconnect();
        lfoGain.disconnect();
        gain.disconnect();
      }
    };
  }

  private makeWindLayer(): Layer {
    const ctx = this.ctx!;
    const master = this.master!;

    // cheap filtered noise via buffer looping
    const bufferSize = 2 * ctx.sampleRate;
    const buffer = ctx.createBuffer(1, bufferSize, ctx.sampleRate);
    const data = buffer.getChannelData(0);
    for (let i = 0; i < bufferSize; i++) data[i] = (Math.random() * 2 - 1) * 0.35;
    const src = ctx.createBufferSource();
    src.buffer = buffer;
    src.loop = true;

    const filter = ctx.createBiquadFilter();
    filter.type = "bandpass";
    filter.frequency.value = 260;
    filter.Q.value = 0.8;

    const gain = ctx.createGain();
    gain.gain.value = 0.08;

    src.connect(filter);
    filter.connect(gain);
    gain.connect(master);
    src.start();

    return {
      gain,
      stop: () => {
        src.stop();
        src.disconnect();
        filter.disconnect();
        gain.disconnect();
      }
    };
  }

  private makeChoirPadLayer(): Layer {
    const ctx = this.ctx!;
    const master = this.master!;

    const gain = ctx.createGain();
    gain.gain.value = 0.0;

    const freqs = [196, 246.94, 293.66]; // G3, B3, D4
    const oscs = freqs.map((f) => {
      const o = ctx.createOscillator();
      o.type = "triangle";
      o.frequency.value = f;
      return o;
    });
    const detune = ctx.createOscillator();
    detune.type = "sine";
    detune.frequency.value = 0.18;
    const detuneGain = ctx.createGain();
    detuneGain.gain.value = 8;
    detune.connect(detuneGain);

    for (const o of oscs) {
      detuneGain.connect(o.detune);
      o.connect(gain);
      o.start();
    }
    detune.start();
    gain.connect(master);

    return {
      gain,
      stop: () => {
        detune.stop();
        detune.disconnect();
        detuneGain.disconnect();
        for (const o of oscs) {
          o.stop();
          o.disconnect();
        }
        gain.disconnect();
      }
    };
  }

  private playExplosion(t: number, strength: number) {
    const ctx = this.ctx!;
    const master = this.master!;
    const bufferSize = Math.floor(ctx.sampleRate * 0.25);
    const buffer = ctx.createBuffer(1, bufferSize, ctx.sampleRate);
    const data = buffer.getChannelData(0);
    for (let i = 0; i < bufferSize; i++) {
      const x = i / bufferSize;
      const env = Math.pow(1 - x, 2.6);
      data[i] = (Math.random() * 2 - 1) * env;
    }
    const src = ctx.createBufferSource();
    src.buffer = buffer;
    const filter = ctx.createBiquadFilter();
    filter.type = "lowpass";
    filter.frequency.value = 240;
    const gain = ctx.createGain();
    gain.gain.value = strength;
    src.connect(filter);
    filter.connect(gain);
    gain.connect(master);
    src.start(t);
    src.stop(t + 0.26);
  }

  private playStomp(t: number, strength: number) {
    const ctx = this.ctx!;
    const master = this.master!;
    const osc = ctx.createOscillator();
    osc.type = "sine";
    const gain = ctx.createGain();
    osc.frequency.setValueAtTime(70, t);
    osc.frequency.exponentialRampToValueAtTime(40, t + 0.12);
    gain.gain.setValueAtTime(strength, t);
    gain.gain.exponentialRampToValueAtTime(0.001, t + 0.18);
    osc.connect(gain);
    gain.connect(master);
    osc.start(t);
    osc.stop(t + 0.2);
  }
}

