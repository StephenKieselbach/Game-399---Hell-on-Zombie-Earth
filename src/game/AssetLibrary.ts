import * as THREE from "three";
import { MTLLoader } from "three/examples/jsm/loaders/MTLLoader.js";
import { OBJLoader } from "three/examples/jsm/loaders/OBJLoader.js";

type Template = any;

export class AssetLibrary {
  private cache = new Map<string, Promise<Template>>();
  private templates = new Map<string, Template>();
  private procedural = makeProceduralTextures();

  constructor(private baseUrl = "/assets/models") {}

  preload(pairs: Array<{ key: string; obj: string; mtl?: string }>) {
    return Promise.all(pairs.map((p) => this.load(p.key, p.obj, p.mtl))).then(() => undefined);
  }

  has(key: string) {
    return this.templates.has(key);
  }

  clone(key: string) {
    const t = this.templates.get(key);
    if (!t) return null;
    const c = t.clone(true);
    c.traverse((o: any) => {
      o.castShadow = true;
      o.receiveShadow = true;
    });
    return c;
  }

  pick(keys: string[], rng: () => number) {
    if (keys.length === 0) return null;
    const available = keys.filter((k) => this.templates.has(k));
    if (available.length === 0) return null;
    const k = available[Math.floor(rng() * available.length)]!;
    return this.clone(k);
  }

  fitToBox(object: any, targetSize: any) {
    const box = new THREE.Box3().setFromObject(object);
    const size = new THREE.Vector3();
    box.getSize(size);
    const safe = (v: number) => (Math.abs(v) < 1e-6 ? 1 : v);
    const s = new THREE.Vector3(targetSize.x / safe(size.x), targetSize.y / safe(size.y), targetSize.z / safe(size.z));
    const uniform = Math.min(s.x, s.y, s.z);
    object.scale.multiplyScalar(uniform);
    // re-center on its base
    const box2 = new THREE.Box3().setFromObject(object);
    const min = new THREE.Vector3();
    const center = new THREE.Vector3();
    min.copy(box2.min);
    box2.getCenter(center);
    object.position.sub(new THREE.Vector3(center.x, min.y, center.z));
  }

  private load(key: string, objPath: string, mtlPath?: string) {
    if (this.templates.has(key)) return Promise.resolve(this.templates.get(key)!);
    const existing = this.cache.get(key);
    if (existing) return existing;

    const p = (async () => {
      const mtlLoader: any = new (MTLLoader as any)();
      const objLoader: any = new (OBJLoader as any)();

      // Some MTL files reference textures that aren't present in the curated copy.
      // If MTL loading fails, we still load geometry and apply a fallback material.
      if (mtlPath) {
        try {
          const materials = await mtlLoader.loadAsync(`${this.baseUrl}/${mtlPath}`);
          materials?.preload?.();
          objLoader.setMaterials(materials);
        } catch (err) {
          // eslint-disable-next-line no-console
          console.warn(`[assets] MTL load failed for ${mtlPath}`, err);
        }
      }

      const obj = await objLoader.loadAsync(`${this.baseUrl}/${objPath}`);
      obj.traverse((o: any) => {
        if (o?.material) {
          // ensure it's lit in our scene (OBJ/MTL often uses MeshPhongMaterial)
          o.material.side = THREE.FrontSide;
        } else if (o?.isMesh) {
          o.material = this.makeFallbackMaterial(key);
        }
        if (o?.isMesh) {
          // If MTL loaded but its texture references are missing, it tends to produce untextured white.
          // Replace with our procedural material so assets still look intentional.
          if (o.material && isUnhelpfulMtlMaterial(o.material)) {
            o.material = this.makeFallbackMaterial(key);
          }
        }
      });
      obj.userData.assetKey = key;
      this.templates.set(key, obj);
      return obj;
    })();

    this.cache.set(key, p);
    return p;
  }

  private makeFallbackMaterial(key: string) {
    const p = this.procedural;
    if (key.startsWith("road_")) {
      return new THREE.MeshStandardMaterial({
        color: 0x1c222d,
        roughness: 0.98,
        metalness: 0.0,
        map: p.asphalt,
        roughnessMap: p.noise,
        metalnessMap: p.noise
      });
    }
    if (key.startsWith("prop_")) {
      return new THREE.MeshStandardMaterial({
        color: 0x3a4254,
        roughness: 0.75,
        metalness: 0.2,
        map: p.metal,
        roughnessMap: p.noise
      });
    }
    // buildings
    return new THREE.MeshStandardMaterial({
      color: 0x2a3141,
      roughness: 0.95,
      metalness: 0.02,
      map: p.concrete,
      roughnessMap: p.noise
    });
  }
}

function isUnhelpfulMtlMaterial(mat: any) {
  // Heuristic: OBJ/MTL ends up with a basic white material when its diffuse map can't load.
  const c = mat?.color;
  const isWhite = c && c.r >= 0.99 && c.g >= 0.99 && c.b >= 0.99;
  const hasNoMap = !mat?.map;
  return Boolean(isWhite && hasNoMap);
}

function makeProceduralTextures() {
  const noise = makeNoiseTexture(128);
  const asphalt = makeAsphaltTexture(256);
  const concrete = makeConcreteTexture(256);
  const metal = makeMetalTexture(256);

  for (const t of [noise, asphalt, concrete, metal]) {
    t.wrapS = THREE.RepeatWrapping;
    t.wrapT = THREE.RepeatWrapping;
    t.repeat.set(2, 2);
    t.needsUpdate = true;
    (t as any).colorSpace = THREE.SRGBColorSpace;
  }
  // noise should be linear-ish
  (noise as any).colorSpace = THREE.NoColorSpace;
  noise.repeat.set(6, 6);
  return { noise, asphalt, concrete, metal };
}

function makeNoiseTexture(size: number) {
  const data = new Uint8Array(size * size);
  let s = 1337;
  const rand = () => {
    s = (s * 1664525 + 1013904223) >>> 0;
    return s / 4294967296;
  };
  for (let i = 0; i < data.length; i++) data[i] = Math.floor(rand() * 255);
  const tex = new THREE.DataTexture(data, size, size, THREE.RedFormat);
  tex.minFilter = THREE.LinearMipmapLinearFilter;
  tex.magFilter = THREE.LinearFilter;
  tex.generateMipmaps = true;
  return tex;
}

function makeAsphaltTexture(size: number) {
  const c = document.createElement("canvas");
  c.width = size;
  c.height = size;
  const ctx = c.getContext("2d")!;
  ctx.fillStyle = "#1b222c";
  ctx.fillRect(0, 0, size, size);
  // speckle
  for (let i = 0; i < size * 6; i++) {
    const x = (Math.random() * size) | 0;
    const y = (Math.random() * size) | 0;
    const a = 0.08 + Math.random() * 0.15;
    const v = 140 + ((Math.random() * 60) | 0);
    ctx.fillStyle = `rgba(${v},${v},${v},${a})`;
    ctx.fillRect(x, y, 1, 1);
  }
  return new THREE.CanvasTexture(c);
}

function makeConcreteTexture(size: number) {
  const c = document.createElement("canvas");
  c.width = size;
  c.height = size;
  const ctx = c.getContext("2d")!;
  ctx.fillStyle = "#2a3141";
  ctx.fillRect(0, 0, size, size);
  // blotches
  for (let i = 0; i < 220; i++) {
    const x = Math.random() * size;
    const y = Math.random() * size;
    const r = 6 + Math.random() * 22;
    const a = 0.03 + Math.random() * 0.06;
    ctx.fillStyle = `rgba(255,255,255,${a})`;
    ctx.beginPath();
    ctx.arc(x, y, r, 0, Math.PI * 2);
    ctx.fill();
  }
  return new THREE.CanvasTexture(c);
}

function makeMetalTexture(size: number) {
  const c = document.createElement("canvas");
  c.width = size;
  c.height = size;
  const ctx = c.getContext("2d")!;
  ctx.fillStyle = "#3a4254";
  ctx.fillRect(0, 0, size, size);
  // subtle horizontal brushing
  for (let y = 0; y < size; y++) {
    const v = 54 + ((Math.random() * 18) | 0);
    ctx.fillStyle = `rgba(${v},${v},${v},0.08)`;
    ctx.fillRect(0, y, size, 1);
  }
  return new THREE.CanvasTexture(c);
}

