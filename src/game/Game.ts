import * as THREE from "three";
import { FBXLoader } from "three/examples/jsm/loaders/FBXLoader.js";
import { Input } from "./Input";
import { GameAudio } from "./Audio";
import type { Disposable, GameOptions, HudState } from "./types";
import { AssetLibrary } from "./AssetLibrary";

type Aabb = { min: any; max: any; type: "obstacle" | "barricade" | "building" };
type EnemyKind = "weak" | "strong" | "lurker";
type Enemy = { kind: EnemyKind; pos: any; vel: any; mesh: any; hp: number };
type Beacon = { pos: any; t0: number; ttl: number; mesh: any; debugRing?: THREE.LineLoop };

export function createGame(opts: GameOptions): Disposable {
  const { canvas } = opts;

  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: "high-performance" });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio ?? 1, 2));
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;

  const scene = new THREE.Scene();
  scene.fog = new THREE.FogExp2(0x0a0d12, 0.018);

  const camera = new THREE.PerspectiveCamera(70, 1, 0.05, 900);
  camera.position.set(0, 1.7, 0);
  scene.add(camera);

  const input = new Input(canvas);
  const audio = new GameAudio();

  // Lighting
  const sun = new THREE.DirectionalLight(0xdbe6ff, 1.0);
  sun.position.set(8, 18, -6);
  sun.castShadow = true;
  sun.shadow.mapSize.set(1024, 1024);
  sun.shadow.camera.near = 1;
  sun.shadow.camera.far = 80;
  sun.shadow.camera.left = -25;
  sun.shadow.camera.right = 25;
  sun.shadow.camera.top = 25;
  sun.shadow.camera.bottom = -25;
  scene.add(sun);
  scene.add(new THREE.AmbientLight(0x6a6f7a, 0.4));

  // Ground + road
  const groundMat = new THREE.MeshStandardMaterial({ color: 0x12161e, roughness: 1, metalness: 0 });
  const ground = new THREE.Mesh(new THREE.PlaneGeometry(200, 2000), groundMat);
  ground.rotation.x = -Math.PI / 2;
  ground.receiveShadow = true;
  scene.add(ground);

  const roadMat = new THREE.MeshStandardMaterial({ color: 0x1a1f2a, roughness: 0.95 });
  const road = new THREE.Mesh(new THREE.PlaneGeometry(10, 2000), roadMat);
  road.position.y = 0.002;
  road.rotation.x = -Math.PI / 2;
  road.receiveShadow = true;
  scene.add(road);

  // Lane markers are now handled by road tile assets (fallback: none)

  // City blocks / buildings
  const worldGroup = new THREE.Group();
  scene.add(worldGroup);

  const colliders: Aabb[] = [];
  const debugGroup = new THREE.Group();
  scene.add(debugGroup);
  let debugMode = false;
  debugGroup.visible = debugMode;
  const staticDebugBoxes: THREE.LineSegments[] = [];
  const enemyDebugBoxes: THREE.LineSegments[] = [];
  const enemyAggroRings: THREE.LineLoop[] = [];
  const debugMatBuilding = new THREE.LineBasicMaterial({ color: 0x69d2ff });
  const debugMatObstacle = new THREE.LineBasicMaterial({ color: 0xffb347 });
  const debugMatBarricade = new THREE.LineBasicMaterial({ color: 0xff4d6d });
  const debugMatEnemy = new THREE.LineBasicMaterial({ color: 0xff2d7a });
  const debugMatPlayer = new THREE.LineBasicMaterial({ color: 0x2eff99 });
  const debugMatAggro = new THREE.LineBasicMaterial({ color: 0x8f7bff });
  const debugMatBeacon = new THREE.LineBasicMaterial({ color: 0x39ffd1 });
  const debugMatMeleeCone = new THREE.LineBasicMaterial({ color: 0xfff06b });
  const playerDebugBox = new THREE.LineSegments(new THREE.EdgesGeometry(new THREE.BoxGeometry(0.8, 1.8, 0.8)), debugMatPlayer);
  debugGroup.add(playerDebugBox);
  const meleeConePivot = new THREE.Group();
  const meleeCone = new THREE.LineSegments(new THREE.EdgesGeometry(new THREE.ConeGeometry(1.0, 2.0, 18, 1, true)), debugMatMeleeCone);
  meleeCone.rotation.x = Math.PI * 0.5;
  meleeCone.position.set(0, 1.0, 1.2);
  meleeConePivot.add(meleeCone);
  debugGroup.add(meleeConePivot);
  const buildingMatA = new THREE.MeshStandardMaterial({ color: 0x202838, roughness: 0.95 });
  const buildingMatB = new THREE.MeshStandardMaterial({ color: 0x1b2030, roughness: 0.98 });
  const debrisMat = new THREE.MeshStandardMaterial({ color: 0x2a2f3b, roughness: 1.0 });

  const assets = new AssetLibrary("/assets/models");
  const buildingKeys = [
    "bld_low_a",
    "bld_low_b",
    "bld_low_c",
    "bld_low_d",
    "bld_low_e",
    "bld_low_f",
    "bld_low_g",
    "bld_low_h",
    "bld_low_i",
    "bld_low_j",
    "bld_low_k",
    "bld_low_l",
    "bld_low_m",
    "bld_low_n",
    "bld_wide_a",
    "bld_wide_b",
    "bld_tower_a",
    "bld_tower_b",
    "bld_tower_c",
    "bld_tower_d",
    "bld_tower_e"
  ];
  const propKeys = ["prop_cone", "prop_barrier", "prop_light", "prop_sign"];
  const roadKeys = ["road_straight", "road_straight_half"];

  const rng = mulberry32(1337);

  function addColliderBox(center: any, size: any, type: Aabb["type"]) {
    const half = size.clone().multiplyScalar(0.5);
    colliders.push({ min: center.clone().sub(half), max: center.clone().add(half), type });
    const g = new THREE.EdgesGeometry(new THREE.BoxGeometry(size.x, size.y, size.z));
    const m = type === "building" ? debugMatBuilding : type === "obstacle" ? debugMatObstacle : debugMatBarricade;
    const lines = new THREE.LineSegments(g, m);
    lines.position.copy(center);
    debugGroup.add(lines);
    staticDebugBoxes.push(lines);
  }

  let worldBuilt = false;
  let assetsReady = false;

  async function loadAssets() {
    setHud({ message: "Loading assets…" });
    await assets.preload([
      // buildings (Kenney City Kit Commercial)
      { key: "bld_low_a", obj: "kenney_city/low-detail-building-a.obj", mtl: "kenney_city/low-detail-building-a.mtl" },
      { key: "bld_low_b", obj: "kenney_city/low-detail-building-b.obj", mtl: "kenney_city/low-detail-building-b.mtl" },
      { key: "bld_low_c", obj: "kenney_city/low-detail-building-c.obj", mtl: "kenney_city/low-detail-building-c.mtl" },
      { key: "bld_low_d", obj: "kenney_city/low-detail-building-d.obj", mtl: "kenney_city/low-detail-building-d.mtl" },
      { key: "bld_low_e", obj: "kenney_city/low-detail-building-e.obj", mtl: "kenney_city/low-detail-building-e.mtl" },
      { key: "bld_low_f", obj: "kenney_city/low-detail-building-f.obj", mtl: "kenney_city/low-detail-building-f.mtl" },
      { key: "bld_low_g", obj: "kenney_city/low-detail-building-g.obj", mtl: "kenney_city/low-detail-building-g.mtl" },
      { key: "bld_low_h", obj: "kenney_city/low-detail-building-h.obj", mtl: "kenney_city/low-detail-building-h.mtl" },
      { key: "bld_low_i", obj: "kenney_city/low-detail-building-i.obj", mtl: "kenney_city/low-detail-building-i.mtl" },
      { key: "bld_low_j", obj: "kenney_city/low-detail-building-j.obj", mtl: "kenney_city/low-detail-building-j.mtl" },
      { key: "bld_low_k", obj: "kenney_city/low-detail-building-k.obj", mtl: "kenney_city/low-detail-building-k.mtl" },
      { key: "bld_low_l", obj: "kenney_city/low-detail-building-l.obj", mtl: "kenney_city/low-detail-building-l.mtl" },
      { key: "bld_low_m", obj: "kenney_city/low-detail-building-m.obj", mtl: "kenney_city/low-detail-building-m.mtl" },
      { key: "bld_low_n", obj: "kenney_city/low-detail-building-n.obj", mtl: "kenney_city/low-detail-building-n.mtl" },
      { key: "bld_wide_a", obj: "kenney_city/low-detail-building-wide-a.obj", mtl: "kenney_city/low-detail-building-wide-a.mtl" },
      { key: "bld_wide_b", obj: "kenney_city/low-detail-building-wide-b.obj", mtl: "kenney_city/low-detail-building-wide-b.mtl" },
      { key: "bld_tower_a", obj: "kenney_city/building-skyscraper-a.obj", mtl: "kenney_city/building-skyscraper-a.mtl" },
      { key: "bld_tower_b", obj: "kenney_city/building-skyscraper-b.obj", mtl: "kenney_city/building-skyscraper-b.mtl" },
      { key: "bld_tower_c", obj: "kenney_city/building-skyscraper-c.obj", mtl: "kenney_city/building-skyscraper-c.mtl" },
      { key: "bld_tower_d", obj: "kenney_city/building-skyscraper-d.obj", mtl: "kenney_city/building-skyscraper-d.mtl" },
      { key: "bld_tower_e", obj: "kenney_city/building-skyscraper-e.obj", mtl: "kenney_city/building-skyscraper-e.mtl" },

      // roads + props (Kenney City Kit Roads)
      { key: "road_straight", obj: "kenney_roads/road-straight.obj", mtl: "kenney_roads/road-straight.mtl" },
      { key: "road_straight_half", obj: "kenney_roads/road-straight-half.obj", mtl: "kenney_roads/road-straight-half.mtl" },
      { key: "prop_cone", obj: "kenney_roads/construction-cone.obj", mtl: "kenney_roads/construction-cone.mtl" },
      { key: "prop_barrier", obj: "kenney_roads/construction-barrier.obj", mtl: "kenney_roads/construction-barrier.mtl" },
      { key: "prop_light", obj: "kenney_roads/light-square.obj", mtl: "kenney_roads/light-square.mtl" },
      { key: "prop_sign", obj: "kenney_roads/sign-highway.obj", mtl: "kenney_roads/sign-highway.mtl" }
    ]);

    assetsReady = true;
    setHud({ message: undefined });
  }

  function clearWorld() {
    while (worldGroup.children.length) worldGroup.remove(worldGroup.children[0]!);
    colliders.length = 0;
    for (const b of staticDebugBoxes) debugGroup.remove(b);
    staticDebugBoxes.length = 0;
  }

  function spawnBuildingWithAsset(targetSize: THREE.Vector3, x: number, z: number) {
    const obj = assets.pick(buildingKeys, rng);
    if (!obj) return null;
    assets.fitToBox(obj, targetSize);
    obj.position.add(new THREE.Vector3(x, 0, z));
    obj.traverse((o: any) => {
      o.castShadow = true;
      o.receiveShadow = true;
    });
    worldGroup.add(obj);
    // collider approximate using target size
    addColliderBox(new THREE.Vector3(x, targetSize.y * 0.5, z), targetSize, "building");
    return obj;
  }

  function spawnPropWithAsset(key: string, size: THREE.Vector3, x: number, z: number, type: Aabb["type"]) {
    const obj = assets.clone(key);
    if (!obj) return null;
    assets.fitToBox(obj, size);
    obj.position.add(new THREE.Vector3(x, 0, z));
    obj.traverse((o: any) => {
      o.castShadow = true;
      o.receiveShadow = true;
    });
    worldGroup.add(obj);
    addColliderBox(new THREE.Vector3(x, size.y * 0.5, z), size, type);
    return obj;
  }

  function buildWorldWithAssets() {
    clearWorld();

    // road: lay out repeated straight segments down the center
    const roadTemplate = assets.pick(roadKeys, rng);
    if (roadTemplate) {
      const segLen = 8;
      for (let i = 0; i < 360; i++) {
        const seg = roadTemplate.clone(true);
        seg.position.set(0, 0, i * segLen);
        seg.traverse((o: any) => {
          o.castShadow = true;
          o.receiveShadow = true;
        });
        worldGroup.add(seg);
      }
    }

    for (let i = 0; i < 90; i++) spawnBlock(i * 32);
    worldBuilt = true;
  }

  function spawnBlock(z0: number) {
    const blockLen = 32;
    // side buildings
    for (const side of [-1, 1] as const) {
      const count = 2 + Math.floor(rng() * 3);
      for (let i = 0; i < count; i++) {
        const w = 6 + rng() * 8;
        const d = 8 + rng() * 10;
        const h = 6 + rng() * 22;
        const x = side * (8 + w * 0.5 + rng() * 6);
        const z = z0 + rng() * blockLen;
        const target = new THREE.Vector3(w, h, d);
        if (assetsReady) {
          spawnBuildingWithAsset(target, x, z);
        } else {
          const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), rng() < 0.5 ? buildingMatA : buildingMatB);
          mesh.position.set(x, h * 0.5, z);
          mesh.castShadow = true;
          mesh.receiveShadow = true;
          worldGroup.add(mesh);
          addColliderBox(mesh.position, new THREE.Vector3(w, h, d), "building");
        }
      }
    }

    // road debris obstacles
    const debrisCount = 2 + Math.floor(rng() * 3);
    for (let i = 0; i < debrisCount; i++) {
      const w = 0.7 + rng() * 1.8;
      const h = 0.6 + rng() * 1.6;
      const d = 0.7 + rng() * 1.8;
      const x = (rng() * 2 - 1) * 3.4;
      const z = z0 + 6 + rng() * (blockLen - 10);
      const size = new THREE.Vector3(w, h, d);
      if (assetsReady) {
        const pick = rng() < 0.5 ? "prop_cone" : "prop_barrier";
        spawnPropWithAsset(pick, size, x, z, "obstacle");
      } else {
        const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), debrisMat);
        mesh.position.set(x, h * 0.5, z);
        mesh.castShadow = true;
        mesh.receiveShadow = true;
        worldGroup.add(mesh);
        addColliderBox(mesh.position, new THREE.Vector3(w, h, d), "obstacle");
      }
    }

    // occasional enclosed overpass / interior-feeling segment across the road
    if (z0 > 80 && rng() < 0.25) {
      const ceilH = 4.2 + rng() * 0.5;
      if (assetsReady) {
        // approximate ceiling with a very wide building piece
        spawnBuildingWithAsset(new THREE.Vector3(12, 2.2, blockLen), 0, z0 + blockLen * 0.5);
      } else {
        const ceiling = new THREE.Mesh(new THREE.BoxGeometry(12, 1, blockLen), buildingMatB);
        ceiling.position.set(0, ceilH, z0 + blockLen * 0.5);
        ceiling.castShadow = true;
        ceiling.receiveShadow = true;
        worldGroup.add(ceiling);
        addColliderBox(ceiling.position, new THREE.Vector3(12, 1, blockLen), "building");
      }

      // interior support pillars near the road edges
      for (const side of [-1, 1] as const) {
        const w = 1;
        const d = 1.6;
        const h = ceilH;
        const x = side * 5.3;
        const z = z0 + blockLen * 0.5;
        if (assetsReady) {
          spawnPropWithAsset("prop_light", new THREE.Vector3(w, h, d), x, z, "building");
        } else {
          const pillar = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), buildingMatA);
          pillar.position.set(x, h * 0.5, z);
          pillar.castShadow = true;
          pillar.receiveShadow = true;
          worldGroup.add(pillar);
          addColliderBox(pillar.position, new THREE.Vector3(w, h, d), "building");
        }
      }
    }
  }

  // Start with primitives, rebuild with assets once loaded.
  for (let i = 0; i < 30; i++) spawnBlock(i * 32);
  loadAssets().then(() => buildWorldWithAssets());

  // Background titans (purely visual)
  const titanGroup = new THREE.Group();
  scene.add(titanGroup);
  const titanMat = new THREE.MeshStandardMaterial({ color: 0x0a0b0e, roughness: 1 });
  for (let i = 0; i < 6; i++) {
    const body = new THREE.Mesh(new THREE.CapsuleGeometry(2.2, 7.5, 8, 14), titanMat);
    body.position.set((rng() * 2 - 1) * 60, 6, 160 + i * 120 + rng() * 40);
    titanGroup.add(body);
  }

  // Player
  const player = {
    pos: new THREE.Vector3(0, 1.2, 6),
    vel: new THREE.Vector3(0, 0, 0),
    yaw: 0,
    pitch: 0,
    radius: 0.35,
    height: 1.7,
    grounded: false,
    stamina: 1,
    health: 100,
    maxHealth: 100,
    distance: 0,
    alive: true,
    mantleT: 0,
    mantleFrom: new THREE.Vector3(),
    mantleTo: new THREE.Vector3()
  };
  let thirdPerson = false;
  const thirdCamPos = new THREE.Vector3();

  // Third-person player avatar
  const playerAvatar = new THREE.Group();
  const playerFallbackBody = new THREE.Mesh(
    new THREE.CapsuleGeometry(0.35, 1.0, 6, 10),
    new THREE.MeshStandardMaterial({ color: 0x4fb4ff, roughness: 0.6, metalness: 0.1, emissive: 0x07111c, emissiveIntensity: 0.5 })
  );
  playerFallbackBody.castShadow = true;
  playerAvatar.add(playerFallbackBody);
  playerAvatar.visible = false;
  scene.add(playerAvatar);
  let bossThirdPersonModel: THREE.Object3D | null = null;
  const bossThirdBaseLocalPos = new THREE.Vector3();
  const thirdPersonBossScale = 0.01;
  const useBossEmbeddedAnimations = false;
  let bossMixer: THREE.AnimationMixer | null = null;
  let bossActionIdle: THREE.AnimationAction | null = null;
  let bossActionRun: THREE.AnimationAction | null = null;
  let bossActionAttack: THREE.AnimationAction | null = null;
  let bossActionCurrent = "";

  // Enemies + tools
  const enemies: Enemy[] = [];
  const enemyGroup = new THREE.Group();
  scene.add(enemyGroup);

  const weakMat = new THREE.MeshStandardMaterial({ color: 0x6b0f0f, roughness: 0.85 });
  const strongMat = new THREE.MeshStandardMaterial({ color: 0x1b0a22, roughness: 0.6, metalness: 0.1 });
  const lurkerMat = new THREE.MeshStandardMaterial({ color: 0x301041, roughness: 0.7, metalness: 0.05 });

  function spawnEnemy(kind: EnemyKind, zBehind = 26) {
    const geom =
      kind === "weak"
        ? new THREE.CapsuleGeometry(0.35, 1.0, 6, 10)
        : kind === "strong"
        ? new THREE.CapsuleGeometry(0.55, 1.6, 8, 12)
        : new THREE.CapsuleGeometry(0.4, 1.3, 8, 12);
    const mat = kind === "weak" ? weakMat : kind === "strong" ? strongMat : lurkerMat;
    const mesh = new THREE.Mesh(geom, mat);
    mesh.castShadow = true;
    const baseX = (rng() * 2 - 1) * 2.8;
    const x = kind === "lurker" ? baseX * 1.6 : baseX;
    const y = kind === "weak" ? 0.95 : kind === "strong" ? 1.35 : 1.1;
    mesh.position.set(x, y, player.pos.z - zBehind - rng() * 10);
    enemyGroup.add(mesh);
    enemies.push({
      kind,
      pos: mesh.position.clone(),
      vel: new THREE.Vector3(),
      mesh,
      hp: kind === "weak" ? 2 : kind === "lurker" ? 4 : 10
    });
    const dbgSize = kind === "strong" ? new THREE.Vector3(1.1, 2.1, 1.1) : kind === "lurker" ? new THREE.Vector3(0.9, 1.8, 0.9) : new THREE.Vector3(0.75, 1.5, 0.75);
    const dbg = new THREE.LineSegments(new THREE.EdgesGeometry(new THREE.BoxGeometry(dbgSize.x, dbgSize.y, dbgSize.z)), debugMatEnemy);
    dbg.position.copy(mesh.position);
    debugGroup.add(dbg);
    enemyDebugBoxes.push(dbg);
    const aggroRadius = kind === "strong" ? 20 : kind === "lurker" ? 17 : 15;
    const aggroRing = makeXZRing(aggroRadius, debugMatAggro);
    aggroRing.position.set(mesh.position.x, 0.05, mesh.position.z);
    debugGroup.add(aggroRing);
    enemyAggroRings.push(aggroRing);
  }

  function spawnEnemyAhead(kind: EnemyKind, zAhead = 18) {
    const geom =
      kind === "weak"
        ? new THREE.CapsuleGeometry(0.35, 1.0, 6, 10)
        : kind === "strong"
        ? new THREE.CapsuleGeometry(0.55, 1.6, 8, 12)
        : new THREE.CapsuleGeometry(0.4, 1.3, 8, 12);
    const mat = kind === "weak" ? weakMat : kind === "strong" ? strongMat : lurkerMat;
    const mesh = new THREE.Mesh(geom, mat);
    mesh.castShadow = true;
    // Front ambushes are lane-biased so dodging left/right is meaningful.
    const lane = rng() < 0.5 ? -1 : 1;
    const x = lane * (1.2 + rng() * 2.2);
    const y = kind === "weak" ? 0.95 : kind === "strong" ? 1.35 : 1.1;
    mesh.position.set(x, y, player.pos.z + zAhead + rng() * 10);
    enemyGroup.add(mesh);
    enemies.push({
      kind,
      pos: mesh.position.clone(),
      vel: new THREE.Vector3(),
      mesh,
      hp: kind === "weak" ? 2 : kind === "lurker" ? 4 : 10
    });
    const dbgSize = kind === "strong" ? new THREE.Vector3(1.1, 2.1, 1.1) : kind === "lurker" ? new THREE.Vector3(0.9, 1.8, 0.9) : new THREE.Vector3(0.75, 1.5, 0.75);
    const dbg = new THREE.LineSegments(new THREE.EdgesGeometry(new THREE.BoxGeometry(dbgSize.x, dbgSize.y, dbgSize.z)), debugMatEnemy);
    dbg.position.copy(mesh.position);
    debugGroup.add(dbg);
    enemyDebugBoxes.push(dbg);
    const aggroRadius = kind === "strong" ? 20 : kind === "lurker" ? 17 : 15;
    const aggroRing = makeXZRing(aggroRadius, debugMatAggro);
    aggroRing.position.set(mesh.position.x, 0.05, mesh.position.z);
    debugGroup.add(aggroRing);
    enemyAggroRings.push(aggroRing);
  }
  for (let i = 0; i < 3; i++) spawnEnemy("weak", 30 + i * 10);

  const beacons: Beacon[] = [];
  const beaconMat = new THREE.MeshStandardMaterial({ color: 0x2ee8c6, emissive: 0x0f6b5d, emissiveIntensity: 1.0, roughness: 0.2 });
  const barricadeMat = new THREE.MeshStandardMaterial({ color: 0x3a3f4c, roughness: 1.0 });

  // First-person melee weapon (pipe + blade)
  const weaponPivot = new THREE.Group();
  const weaponFallback = new THREE.Group();
  const weaponHandle = new THREE.Mesh(
    new THREE.CylinderGeometry(0.03, 0.03, 0.46, 10),
    new THREE.MeshStandardMaterial({ color: 0x2f3036, roughness: 0.85, metalness: 0.15, emissive: 0x101010, emissiveIntensity: 0.8, fog: false })
  );
  weaponHandle.frustumCulled = false;
  (weaponHandle.material as THREE.MeshStandardMaterial).depthTest = false;
  (weaponHandle.material as THREE.MeshStandardMaterial).depthWrite = false;
  weaponHandle.renderOrder = 999;
  weaponHandle.rotation.z = Math.PI * 0.5;
  weaponHandle.position.set(0.18, -0.08, -0.04);
  const weaponBlade = new THREE.Mesh(
    new THREE.BoxGeometry(0.56, 0.07, 0.04),
    new THREE.MeshStandardMaterial({ color: 0xd8e3ff, roughness: 0.25, metalness: 0.85, emissive: 0x6633ff, emissiveIntensity: 1.2, fog: false })
  );
  weaponBlade.frustumCulled = false;
  (weaponBlade.material as THREE.MeshStandardMaterial).depthTest = false;
  (weaponBlade.material as THREE.MeshStandardMaterial).depthWrite = false;
  weaponBlade.renderOrder = 999;
  weaponBlade.position.set(0.48, -0.08, -0.04);
  const weaponGuard = new THREE.Mesh(
    new THREE.BoxGeometry(0.07, 0.12, 0.05),
    new THREE.MeshStandardMaterial({ color: 0x8df1ff, emissive: 0x1a7a88, emissiveIntensity: 1.4, metalness: 0.5, roughness: 0.35, fog: false })
  );
  (weaponGuard.material as THREE.MeshStandardMaterial).depthTest = false;
  (weaponGuard.material as THREE.MeshStandardMaterial).depthWrite = false;
  weaponGuard.frustumCulled = false;
  weaponGuard.renderOrder = 999;
  weaponGuard.position.set(0.26, -0.08, -0.04);
  weaponFallback.add(weaponHandle, weaponBlade, weaponGuard);
  weaponPivot.add(weaponFallback);
  camera.add(weaponPivot);

  // Optional external player model (expected path: public/assets/models/The Boss.fbx).
  // If available, we render it as the held first-person model and hide primitive fallback.
  const bossLoader: any = new (FBXLoader as any)();
  bossLoader
    .loadAsync("/assets/models/The Boss.fbx")
    .then((fbx: THREE.Object3D) => {
      fbx.traverse((o: any) => {
        if (o?.isMesh) {
          o.castShadow = true;
          o.receiveShadow = true;
          if (o.material) {
            o.material.depthTest = false;
            o.material.depthWrite = false;
            o.material.fog = false;
          }
          o.renderOrder = 999;
          o.frustumCulled = false;
        }
      });
      // Use model as third-person avatar only (not as first-person weapon).
      const avatarFbx = fbx.clone(true);
      avatarFbx.traverse((o: any) => {
        if (o?.isMesh) {
          o.castShadow = true;
          o.receiveShadow = true;
          // In third person we want normal depth/fog
          if (o.material) {
            o.material.depthTest = true;
            o.material.depthWrite = true;
            o.material.fog = true;
          }
          o.renderOrder = 0;
          o.frustumCulled = false;
        }
      });
      // Match capsule-ish player scale in-world and center origin at feet.
      // "The Boss.fbx" imports with very different authoring units; force sane avatar scale.
      // Then recenter feet to ground and preserve baseline local offset.
      avatarFbx.scale.setScalar(thirdPersonBossScale);
      centerModelFeetAtOrigin(avatarFbx);
      bossThirdBaseLocalPos.copy(avatarFbx.position);
      playerFallbackBody.visible = false;
      playerAvatar.add(avatarFbx);
      bossThirdPersonModel = avatarFbx;

      // Use embedded FBX animation clips only when explicitly enabled.
      const clips = ((fbx as any).animations as THREE.AnimationClip[] | undefined) ?? [];
      if (useBossEmbeddedAnimations && clips.length > 0) {
        bossMixer = new THREE.AnimationMixer(avatarFbx);
        const pickClip = (names: string[]) =>
          clips.find((c) => names.some((n) => c.name.toLowerCase().includes(n))) ?? null;
        const idleClip = pickClip(["idle", "stand"]);
        const runClip = pickClip(["run", "walk", "jog"]);
        const attackClip = pickClip(["attack", "hit", "punch", "slash"]);

        if (idleClip) {
          bossActionIdle = bossMixer.clipAction(idleClip);
          bossActionIdle.play();
          bossActionCurrent = "idle";
        }
        if (runClip) bossActionRun = bossMixer.clipAction(runClip);
        if (attackClip) {
          bossActionAttack = bossMixer.clipAction(attackClip);
          bossActionAttack.setLoop(THREE.LoopOnce, 1);
          bossActionAttack.clampWhenFinished = true;
        }
      }
    })
    .catch(() => {
      // Keep primitive fallback weapon if FBX is missing/unreadable.
    });

  // Mood zones (silent -> strong enemy)
  let silentUntil = -1;
  let inSilent = false;
  let nextSilentAt = 20 + rng() * 18;
  let forcedStrong = false;

  // HUD
  const hud: HudState = { distance: 0, speed: 0, health01: 1, stamina01: 1, threat01: 0, mood01: 0, enemies: 0, strongs: 0 };
  const setHud = (partial: Partial<HudState>) => {
    Object.assign(hud, partial);
    opts.onHud?.(hud);
  };

  // Combat cooldown
  let attackCooldown = 0;
  let attackAnim = 0;
  let barricadeCooldown = 0;
  let beaconCooldown = 0;
  let lurkerSpawnCooldown = 6;
  let frontSpawnCooldown = 8;
  let playerDamageCooldown = 0;

  // Resize
  function resize() {
    const parent = canvas.parentElement;
    const width = parent?.clientWidth ?? window.innerWidth;
    const height = parent?.clientHeight ?? window.innerHeight;
    renderer.setSize(width, height, false);
    camera.aspect = width / height;
    camera.updateProjectionMatrix();
  }
  resize();
  window.addEventListener("resize", resize);

  const clock = new THREE.Clock();
  let raf = 0;
  let paused = false;

  function update(dt: number, t: number) {
    // Input + pointer lock -> audio activation
    const look = input.consumeLook();
    audio.ensureMusic();

    // Look
    if (look.pointerLocked && player.alive) {
      player.yaw -= look.dx * 0.0022;
      player.pitch -= look.dy * 0.0022;
      player.pitch = THREE.MathUtils.clamp(player.pitch, -1.15, 1.15);
    }
    // Optional keyboard look controls (works in both first and third person)
    if (player.alive) {
      const keyLookSpeed = 1.7 * dt;
      if (input.isDown("ArrowUp")) player.pitch += keyLookSpeed;
      if (input.isDown("ArrowDown")) player.pitch -= keyLookSpeed;
      player.pitch = THREE.MathUtils.clamp(player.pitch, -1.15, 1.15);
    }

    // Movement (player is intended to keep moving forward; you can strafe and jump/mantle)
    const forward = new THREE.Vector3(Math.sin(player.yaw), 0, Math.cos(player.yaw)).normalize();
    const right = new THREE.Vector3(forward.z, 0, -forward.x);

    const wish = new THREE.Vector3();
    if (player.alive) {
      if (input.isDown("KeyW")) wish.add(forward);
      if (input.isDown("KeyS")) wish.sub(forward);
      if (input.isDown("KeyD")) wish.add(right);
      if (input.isDown("KeyA")) wish.sub(right);
    }
    if (wish.lengthSq() > 0) wish.normalize();

    const sprint = input.isDown("ShiftLeft") && player.stamina > 0.08 && player.alive;
    const baseSpeed = 7.5;
    const sprintMul = 1.38;
    const targetSpeed = baseSpeed * (sprint ? sprintMul : 1);
    const accel = player.grounded ? 34 : 14;

    // Endless push forward if no input
    const alwaysForward = forward.clone().multiplyScalar(0.3);
    const moveDir = wish.clone().add(alwaysForward).normalize();

    const targetVel = moveDir.multiplyScalar(targetSpeed);
    player.vel.x = damp(player.vel.x, targetVel.x, accel, dt);
    player.vel.z = damp(player.vel.z, targetVel.z, accel, dt);

    // stamina
    const staminaDrain = sprint ? 0.32 : 0.06;
    const staminaRegen = player.grounded ? 0.18 : 0.08;
    player.stamina = THREE.MathUtils.clamp(player.stamina - staminaDrain * dt + (sprint ? 0 : staminaRegen * dt), 0, 1);

    // jump
    const jumpPressed = input.isDown("Space");
    if (jumpPressed && player.grounded && player.alive && player.mantleT <= 0) {
      audio.playJump();
      player.vel.y = 6.8;
      player.grounded = false;
    }

    // gravity
    player.vel.y -= 18.0 * dt;

    // mantle anim
    if (player.mantleT > 0) {
      player.mantleT = Math.max(0, player.mantleT - dt);
      const k = 1 - player.mantleT / 0.22;
      player.pos.lerpVectors(player.mantleFrom, player.mantleTo, smoothstep(k));
      player.vel.set(0, 0, 0);
    } else {
      // integrate
      player.pos.addScaledVector(player.vel, dt);
      if (player.pos.y < 0) {
        player.pos.y = 0;
        player.vel.y = 0;
        player.grounded = true;
      }
      resolvePlayerCollisions();
    }

    // Tools & combat
    attackCooldown = Math.max(0, attackCooldown - dt);
    attackAnim = Math.max(0, attackAnim - dt * 6.5);
    barricadeCooldown = Math.max(0, barricadeCooldown - dt);
    beaconCooldown = Math.max(0, beaconCooldown - dt);
    lurkerSpawnCooldown = Math.max(0, lurkerSpawnCooldown - dt);
    frontSpawnCooldown = Math.max(0, frontSpawnCooldown - dt);
    playerDamageCooldown = Math.max(0, playerDamageCooldown - dt);

    if (player.alive && look.pointerLocked) {
      if (input.isAttacking() && attackCooldown <= 0) {
        attackCooldown = 0.14;
        attackAnim = 1;
        audio.playMeleeSwing();
        const hit = tryMeleeHit();
        if (hit) audio.playHit(0.18);
      }
      if (input.isDown("KeyE") && barricadeCooldown <= 0 && player.stamina > 0.18) {
        barricadeCooldown = 0.35;
        player.stamina = Math.max(0, player.stamina - 0.2);
        audio.playBarricade();
        dropBarricade();
      }
      if (input.isDown("KeyQ") && beaconCooldown <= 0 && player.stamina > 0.14) {
        beaconCooldown = 0.6;
        player.stamina = Math.max(0, player.stamina - 0.15);
        audio.playBeacon();
        throwBeacon();
      }
    }

    // Update beacons
    for (let i = beacons.length - 1; i >= 0; i--) {
      const b = beacons[i];
      if (t - b.t0 > b.ttl) {
        worldGroup.remove(b.mesh);
        if (b.debugRing) debugGroup.remove(b.debugRing);
        beacons.splice(i, 1);
        continue;
      }
      b.mesh.rotation.y += dt * 2.3;
    }

    // Spawn pacing
    if (player.alive) {
      if (enemies.length < 9 && rng() < dt * 0.35) spawnEnemy("weak", 28 + rng() * 18);
      if (hud.distance > 380 && rng() < dt * 0.04) spawnEnemy("strong", 40 + rng() * 20);
      if (hud.distance > 160 && lurkerSpawnCooldown <= 0 && rng() < dt * 0.35) {
        lurkerSpawnCooldown = 5 + rng() * 4;
        // spawn lurker slightly off the road, then let it cut across
        spawnEnemy("lurker", 30 + rng() * 14);
      }
      // Front ambush spawns create dodge-or-fight moments.
      if (hud.distance > 70 && frontSpawnCooldown <= 0 && enemies.length < 11) {
        const roll = rng();
        if (roll < 0.62) {
          spawnEnemyAhead("weak", 16 + rng() * 10);
        } else if (roll < 0.9) {
          spawnEnemyAhead("lurker", 18 + rng() * 12);
        } else {
          spawnEnemyAhead("strong", 22 + rng() * 14);
        }
        frontSpawnCooldown = 3.6 + rng() * 2.2;
      }
    }

    // Silent zone scheduling
    if (t > nextSilentAt && !inSilent) {
      inSilent = true;
      silentUntil = t + 7.5 + rng() * 4.0;
      nextSilentAt = t + 32 + rng() * 24;
      forcedStrong = false;
      audio.playSilentZone();
      setHud({ message: "…too quiet." });
    }
    if (inSilent && t > silentUntil) {
      inSilent = false;
      audio.playRunSting();
      setHud({ message: "RUN." });
      if (!forcedStrong) {
        spawnEnemy("strong", 18);
        spawnEnemy("lurker", 22);
        forcedStrong = true;
      }
    }

    // Enemy AI
    let closest = Infinity;
    let strongCount = 0;
    for (let i = enemies.length - 1; i >= 0; i--) {
      const e = enemies[i];
      if (e.kind === "strong") strongCount++;

      const target = chooseEnemyTarget(e);
      const to = target.clone().sub(e.pos);
      to.y = 0;
      const dist = Math.max(0.001, to.length());
      closest = Math.min(closest, dist);
      const dir = to.multiplyScalar(1 / dist);

      const speed =
        e.kind === "weak"
          ? THREE.MathUtils.lerp(5.9, 9.6, hud.mood01)
          : e.kind === "strong"
          ? THREE.MathUtils.lerp(7.2, 11.4, hud.mood01)
          : THREE.MathUtils.lerp(8.4, 12.2, hud.mood01);
      // simple steering and lane bias
      const laneBias = THREE.MathUtils.clamp(player.pos.x - e.pos.x, -2.5, 2.5) * (e.kind === "lurker" ? 0.9 : 0.6);
      dir.x += laneBias * 0.08;
      dir.normalize();

      e.vel.x = damp(e.vel.x, dir.x * speed, 10, dt);
      e.vel.z = damp(e.vel.z, dir.z * speed, 10, dt);
      e.vel.y -= 18.0 * dt;
      e.pos.addScaledVector(e.vel, dt);
      if (e.pos.y < 0) {
        e.pos.y = 0;
        e.vel.y = 0;
      }

      // collide with barricades/obstacles lightly: slow them
      const slow = enemySlowFactor(e.pos, e.kind);
      e.vel.multiplyScalar(slow);

      // lurkers occasionally perform a wide, fast cross-street dash, making them feel like ambushers
      if (e.kind === "lurker" && dist > 6 && dist < 18 && rng() < dt * 0.8) {
        const side = player.pos.x > 0 ? -1 : 1;
        e.vel.x += side * 16;
      }

      e.mesh.position.copy(e.pos);
      if (enemyDebugBoxes[i]) enemyDebugBoxes[i].position.copy(e.pos);
      if (enemyAggroRings[i]) enemyAggroRings[i].position.set(e.pos.x, 0.05, e.pos.z);

      // cleanup far behind
      if (e.pos.z < player.pos.z - 80) {
        enemyGroup.remove(e.mesh);
        if (enemyDebugBoxes[i]) {
          debugGroup.remove(enemyDebugBoxes[i]);
          enemyDebugBoxes.splice(i, 1);
        }
        if (enemyAggroRings[i]) {
          debugGroup.remove(enemyAggroRings[i]);
          enemyAggroRings.splice(i, 1);
        }
        enemies.splice(i, 1);
        continue;
      }

      // catch player
      if (player.alive) {
        const dCatch = horizontalDist(e.pos, player.pos);
        const catchRadius = e.kind === "strong" ? 0.9 : e.kind === "lurker" ? 0.85 : 0.75;
        if (dCatch < catchRadius && Math.abs(e.pos.y - player.pos.y) < 1.3) {
          if (playerDamageCooldown <= 0) {
            const damage = e.kind === "strong" ? 20 : e.kind === "weak" ? 10 : 12;
            player.health = Math.max(0, player.health - damage);
            playerDamageCooldown = 0.45;
            if (player.health <= 0) {
              player.alive = false;
              audio.playDeath();
              setHud({ message: "You died. Click to restart." });
            } else {
              audio.playHurt(0.5 + damage * 0.012);
            }
          }
        }
      }
    }

    // Mood + visuals
    player.distance = Math.max(player.distance, player.pos.z - 6);
    const mood01 = THREE.MathUtils.clamp(player.distance / 900, 0, 1);
    const threat01 = THREE.MathUtils.clamp(1 - closest / 18, 0, 1);
    const silent01 = inSilent ? THREE.MathUtils.clamp((silentUntil - t) / 2.5, 0, 1) : 0;

    const sky = new THREE.Color().lerpColors(new THREE.Color(0x101a2a), new THREE.Color(0x08030a), mood01);
    scene.background = sky;
    (scene.fog as any).color.copy(new THREE.Color().lerpColors(new THREE.Color(0x0f121a), new THREE.Color(0x07060a), mood01));
    (scene.fog as any).density = THREE.MathUtils.lerp(0.014, 0.042, mood01) * (1 + silent01 * 0.25);
    sun.intensity = THREE.MathUtils.lerp(1.05, 0.55, mood01);
    sun.color.lerpColors(new THREE.Color(0xdbe6ff), new THREE.Color(0xff8a5a), THREE.MathUtils.smootherstep(mood01, 0.35, 1));

    titanGroup.position.z = player.pos.z + 140;
    titanGroup.position.x = THREE.MathUtils.lerp(0, 18, mood01);
    titanGroup.rotation.y = Math.sin(t * 0.05) * 0.1;

    // Camera follow (first/third person)
    const camOffset = new THREE.Vector3(0, 1.7, 0);
    const forwardDir = new THREE.Vector3(Math.sin(player.yaw), 0, Math.cos(player.yaw)).normalize();
    const aim = player.pos.clone().add(camOffset).add(new THREE.Vector3(Math.sin(player.yaw) * 5, Math.tan(player.pitch) * 3, Math.cos(player.yaw) * 5));
    if (!thirdPerson) {
      camera.position.copy(player.pos).add(camOffset);
      camera.lookAt(aim);
    } else {
      const focus = player.pos.clone().add(new THREE.Vector3(0, 1.15, 0));
      const upOffset = THREE.MathUtils.clamp(1.2 + player.pitch * 0.8, 0.5, 2.2);
      const desired = focus.clone().add(new THREE.Vector3(0, upOffset, 0)).addScaledVector(forwardDir, -4.6);
      if (thirdCamPos.lengthSq() < 0.001) thirdCamPos.copy(desired);
      thirdCamPos.lerp(desired, 1 - Math.exp(-10 * dt));
      camera.position.copy(thirdCamPos);
      camera.lookAt(focus);
    }

    // weapon bob + swing
    const speed01 = THREE.MathUtils.clamp(Math.sqrt(player.vel.x * player.vel.x + player.vel.z * player.vel.z) / 10, 0, 1);
    const bob = Math.sin(t * 10.5) * 0.012 * speed01;
    const swing = 1 - Math.pow(1 - attackAnim, 2);
    weaponPivot.visible = !thirdPerson;
    if (!thirdPerson) {
      weaponPivot.position.set(0.62 + bob, -0.48 + Math.abs(bob) * 0.6, -0.86);
      weaponPivot.scale.set(1.25, 1.25, 1.25);
      weaponPivot.rotation.set(-0.2 + swing * 0.95, -0.48 - swing * 1.15, -0.04 + swing * 0.5);
      weaponBlade.material.emissiveIntensity = 0.8 + swing * 2.2;
    }

    // Third-person avatar follow
    playerAvatar.visible = thirdPerson;
    playerAvatar.position.set(player.pos.x, player.pos.y, player.pos.z);
    playerAvatar.rotation.y = player.yaw + Math.PI;
    if (bossThirdPersonModel) {
      // Hard-lock transform so weird FBX root/scaling data cannot override visibility/size.
      bossThirdPersonModel.scale.setScalar(thirdPersonBossScale);
      const speed = Math.sqrt(player.vel.x * player.vel.x + player.vel.z * player.vel.z);
      const isMoving = speed > 0.7;
      const isAttacking = attackAnim > 0.2;

      if (bossMixer) {
        bossMixer.update(dt);
        let target = isAttacking ? "attack" : isMoving ? "run" : "idle";
        if (target === "attack" && !bossActionAttack) target = isMoving ? "run" : "idle";
        if (target === "run" && !bossActionRun) target = "idle";
        if (target === "idle" && !bossActionIdle && bossActionRun) target = "run";

        if (target !== bossActionCurrent) {
          const current =
            bossActionCurrent === "idle"
              ? bossActionIdle
              : bossActionCurrent === "run"
              ? bossActionRun
              : bossActionAttack;
          const next = target === "idle" ? bossActionIdle : target === "run" ? bossActionRun : bossActionAttack;
          current?.fadeOut(0.12);
          if (next) {
            if (target === "attack") {
              next.reset();
              next.setLoop(THREE.LoopOnce, 1);
              next.clampWhenFinished = true;
            }
            next.fadeIn(0.12).play();
          }
          bossActionCurrent = target;
        }
      } else {
        // Fallback procedural "animation" if file has no rig/clips.
        const runPhase = t * 10.0;
        const runAmp = THREE.MathUtils.clamp(speed / 7.5, 0, 1);
        const runBob = Math.sin(runPhase) * 0.1 * runAmp;
        const attackKick = (1 - Math.pow(1 - attackAnim, 2)) * 0.35;
        bossThirdPersonModel.position.y = bossThirdBaseLocalPos.y + runBob;
        bossThirdPersonModel.rotation.x = -attackKick + Math.sin(runPhase) * 0.12 * runAmp;
        bossThirdPersonModel.rotation.z = Math.sin(runPhase * 0.6) * 0.1 * runAmp;
        bossThirdPersonModel.rotation.y = Math.sin(runPhase * 0.5) * 0.06 * runAmp;
      }
      // Prevent animation/root-motion drift from detaching the avatar from the player.
      bossThirdPersonModel.position.x = bossThirdBaseLocalPos.x;
      bossThirdPersonModel.position.z = bossThirdBaseLocalPos.z;
      // Prevent runaway scale animation channels.
      normalizeScaleHeuristic(bossThirdPersonModel, 0.6, 3.0);
    }

    // World wrap (keep ground under player)
    ground.position.z = player.pos.z + 700;
    road.position.z = player.pos.z + 700;
    worldGroup.position.z = 0;
    playerDebugBox.position.set(player.pos.x, player.pos.y + player.height * 0.5, player.pos.z);
    meleeConePivot.position.set(player.pos.x, player.pos.y, player.pos.z);
    meleeConePivot.rotation.set(0, player.yaw, 0);

    // Audio mix + light run foley when grounded
    const runSpeed = Math.sqrt(player.vel.x * player.vel.x + player.vel.z * player.vel.z);
    const footstep01 =
      player.alive && player.grounded && player.mantleT <= 0
        ? THREE.MathUtils.clamp(runSpeed / 8.5, 0, 1) * (input.isDown("ShiftLeft") ? 1.12 : 1)
        : 0;
    audio.setMix({ mood01, threat01, silent01 });
    audio.update(t, threat01, silent01, footstep01, dt);

    // Restart on click when dead
    if (!player.alive && input.isAttacking()) {
      restart();
    }

    // HUD update
    setHud({
      distance: player.distance,
      speed: Math.sqrt(player.vel.x * player.vel.x + player.vel.z * player.vel.z),
      health01: player.health / player.maxHealth,
      stamina01: player.stamina,
      mood01,
      threat01,
      enemies: enemies.length,
      strongs: strongCount
    });
  }

  function resolvePlayerCollisions() {
    // capsule-ish: resolve in XZ against AABBs near player
    player.grounded = player.pos.y <= 0.0001 && player.vel.y <= 0;

    // clamp lateral boundaries (keep near street)
    player.pos.x = THREE.MathUtils.clamp(player.pos.x, -8.5, 8.5);

    const p = player.pos;
    const radius = player.radius;
    const feetY = p.y;
    const headY = p.y + player.height;

    for (const c of colliders) {
      // ignore far colliders
      if (c.max.z < p.z - 10 || c.min.z > p.z + 14) continue;
      if (c.max.x < p.x - 3 || c.min.x > p.x + 3) continue;

      // vertical overlap with capsule segment
      if (headY < c.min.y || feetY > c.max.y) continue;

      const closestX = THREE.MathUtils.clamp(p.x, c.min.x, c.max.x);
      const closestZ = THREE.MathUtils.clamp(p.z, c.min.z, c.max.z);
      const dx = p.x - closestX;
      const dz = p.z - closestZ;
      const d2 = dx * dx + dz * dz;
      if (d2 > radius * radius) continue;

      const d = Math.sqrt(Math.max(1e-6, d2));
      const push = radius - d + 0.001;
      const nx = dx / d;
      const nz = dz / d;
      p.x += nx * push;
      p.z += nz * push;

      // mantle attempt: jump pressed while moving into low obstacle
      if (input.isDown("Space") && !player.grounded && player.vel.y > -2.5 && c.type !== "building") {
        const top = c.max.y;
        if (top <= 2.0 && p.y < top - 0.1) {
          player.mantleFrom.copy(player.pos);
          player.mantleTo.set(p.x, top, p.z + 0.2);
          player.mantleT = 0.22;
          player.vel.set(0, 0, 0);
          audio.playMantle();
          return;
        }
      }
    }
  }

  function tryMeleeHit(): boolean {
    // discouraged: only affects weak enemies in very close range and high threat makes it harder
    let hit = false;
    const reach = 3.2;
    const forward = new THREE.Vector3(Math.sin(player.yaw), 0, Math.cos(player.yaw)).normalize();
    for (const e of enemies) {
      const toEnemy = e.pos.clone().sub(player.pos);
      const d = Math.sqrt(toEnemy.x * toEnemy.x + toEnemy.z * toEnemy.z);
      toEnemy.y = 0;
      toEnemy.normalize();
      const inFront = forward.dot(toEnemy) > -0.2;
      if (inFront && d < reach && Math.abs(e.pos.y - player.pos.y) < 2.2) {
        // knockback
        const away = e.pos.clone().sub(player.pos);
        away.y = 0;
        away.normalize();
        e.vel.addScaledVector(away, e.kind === "strong" ? 6.5 : 9.0);
        e.vel.y = e.kind === "strong" ? 3.0 : 5.0;
        const damage = e.kind === "strong" ? 2 : e.kind === "lurker" ? 2 : 3;
        e.hp -= damage;
        hit = true;
      }
    }
    // remove dead enemies
    for (let i = enemies.length - 1; i >= 0; i--) {
      const e = enemies[i];
      if (e.hp <= 0) {
        enemyGroup.remove(e.mesh);
        if (enemyDebugBoxes[i]) {
          debugGroup.remove(enemyDebugBoxes[i]);
          enemyDebugBoxes.splice(i, 1);
        }
        if (enemyAggroRings[i]) {
          debugGroup.remove(enemyAggroRings[i]);
          enemyAggroRings.splice(i, 1);
        }
        enemies.splice(i, 1);
      }
    }
    return hit;
  }

  function dropBarricade() {
    const w = 1.6;
    const h = 1.1;
    const d = 0.55;
    const back = new THREE.Vector3(0, 0, -1).applyAxisAngle(new THREE.Vector3(0, 1, 0), player.yaw);
    const pos = player.pos.clone().addScaledVector(back, -2.3);
    pos.x = THREE.MathUtils.clamp(pos.x, -3.8, 3.8);
    const size = new THREE.Vector3(w, h, d);
    const z = pos.z;
    const x = pos.x;
    if (assetsReady) {
      spawnPropWithAsset("prop_barrier", size, x, z, "barricade");
    } else {
      const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), barricadeMat);
      mesh.castShadow = true;
      mesh.receiveShadow = true;
      pos.y = h * 0.5;
      mesh.position.copy(pos);
      worldGroup.add(mesh);
      addColliderBox(mesh.position, new THREE.Vector3(w, h, d), "barricade");
    }
  }

  function throwBeacon() {
    const mesh = new THREE.Mesh(new THREE.SphereGeometry(0.18, 14, 14), beaconMat);
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    const fwd = new THREE.Vector3(0, 0, 1).applyAxisAngle(new THREE.Vector3(0, 1, 0), player.yaw);
    const pos = player.pos.clone().add(new THREE.Vector3(0, 1.2, 0)).addScaledVector(fwd, 5.5);
    pos.x = THREE.MathUtils.clamp(pos.x, -4.0, 4.0);
    pos.y = 0.2;
    mesh.position.copy(pos);
    worldGroup.add(mesh);
    const ring = makeXZRing(8.0, debugMatBeacon);
    ring.position.set(pos.x, 0.03, pos.z);
    debugGroup.add(ring);
    beacons.push({ pos: mesh.position.clone(), t0: clock.getElapsedTime(), ttl: 7.5, mesh, debugRing: ring });
  }

  function chooseEnemyTarget(e: Enemy): any {
    // beacons distract weak enemies more strongly
    if (beacons.length === 0) return player.pos;
    let best: Beacon | null = null;
    let bestScore = -Infinity;
    for (const b of beacons) {
      const d = horizontalDist(e.pos, b.pos);
      const score = -d + (e.kind === "weak" ? 6 : 1.5);
      if (score > bestScore) {
        bestScore = score;
        best = b;
      }
    }
    if (!best) return player.pos;
    const pull = e.kind === "weak" ? 1.0 : 0.2;
    return player.pos.clone().lerp(best.pos, pull);
  }

  function enemySlowFactor(pos: any, kind: EnemyKind) {
    // crude: if inside barricade/obstacle aabb, slow. strong/lurker are less affected.
    const slow = kind === "strong" || kind === "lurker" ? 0.94 : 0.86;
    for (const c of colliders) {
      if (c.type !== "barricade" && c.type !== "obstacle") continue;
      if (pos.x < c.min.x || pos.x > c.max.x) continue;
      if (pos.z < c.min.z || pos.z > c.max.z) continue;
      if (pos.y < c.min.y - 0.2 || pos.y > c.max.y + 1.6) continue;
      return slow;
    }
    return 0.995;
  }

  function restart() {
    audio.playRestart();
    player.alive = true;
    player.pos.set(0, 1.2, 6);
    player.vel.set(0, 0, 0);
    player.distance = 0;
    player.health = player.maxHealth;
    player.stamina = 1;
    player.mantleT = 0;
    playerDamageCooldown = 0;
    setHud({ message: undefined });

    for (const e of enemies) enemyGroup.remove(e.mesh);
    enemies.length = 0;
    for (const dbg of enemyDebugBoxes) debugGroup.remove(dbg);
    enemyDebugBoxes.length = 0;
    for (const ring of enemyAggroRings) debugGroup.remove(ring);
    enemyAggroRings.length = 0;
    for (const b of beacons) {
      worldGroup.remove(b.mesh);
      if (b.debugRing) debugGroup.remove(b.debugRing);
    }
    beacons.length = 0;
    for (let i = 0; i < 3; i++) spawnEnemy("weak", 30 + i * 10);
  }

  function frame() {
    const dt = Math.min(0.033, clock.getDelta());
    const t = clock.getElapsedTime();
    if (!paused) {
      update(dt, t);
    }
    renderer.render(scene, camera);
    raf = window.requestAnimationFrame(frame);
  }

  frame();

  const api: Disposable = {
    setPaused(next) {
      paused = next;
      if (next) {
        audio.suspend();
        setHud({ message: "Paused" });
      } else {
        audio.resume();
        setHud({ message: undefined });
      }
    },
    setDebugMode(enabled) {
      debugMode = enabled;
      debugGroup.visible = enabled;
      if (enabled) {
        setHud({ message: "Debug hitboxes ON" });
      } else {
        setHud({ message: undefined });
      }
    },
    setThirdPerson(enabled) {
      thirdPerson = enabled;
      if (enabled) {
        setHud({ message: "Third-person camera" });
      } else {
        setHud({ message: "First-person camera" });
      }
    },
    dispose() {
      window.cancelAnimationFrame(raf);
      window.removeEventListener("resize", resize);
      input.dispose();
      audio.dispose();
      renderer.dispose();
      scene.traverse((obj: any) => {
        const mesh = obj as any;
        if (mesh.geometry) mesh.geometry.dispose?.();
        const mat = (mesh as any).material as unknown;
        if (Array.isArray(mat)) mat.forEach((m) => m.dispose?.());
        else (mat as { dispose?: () => void })?.dispose?.();
      });
    }
  };

  opts.onReady?.(api);
  return api;
}

function damp(current: number, target: number, lambda: number, dt: number) {
  return THREE.MathUtils.damp(current, target, lambda, dt);
}

function horizontalDist(a: any, b: any) {
  const dx = a.x - b.x;
  const dz = a.z - b.z;
  return Math.sqrt(dx * dx + dz * dz);
}

function smoothstep(x: number) {
  x = THREE.MathUtils.clamp(x, 0, 1);
  return x * x * (3 - 2 * x);
}

function makeXZRing(radius: number, material: THREE.LineBasicMaterial) {
  const points: THREE.Vector3[] = [];
  const steps = 40;
  for (let i = 0; i < steps; i++) {
    const a = (i / steps) * Math.PI * 2;
    points.push(new THREE.Vector3(Math.cos(a) * radius, 0, Math.sin(a) * radius));
  }
  const geom = new THREE.BufferGeometry().setFromPoints(points);
  return new THREE.LineLoop(geom, material);
}

function normalizeModelToGround(model: THREE.Object3D, targetHeight: number) {
  model.updateMatrixWorld(true);
  const box = new THREE.Box3().setFromObject(model);
  const size = new THREE.Vector3();
  box.getSize(size);
  const rawHeight = size.y;
  const currentHeight = Number.isFinite(rawHeight) && rawHeight > 1e-4 ? rawHeight : 1;
  // Clamp scale to avoid invisible/astronomical transforms from broken bounds.
  const scale = THREE.MathUtils.clamp(targetHeight / currentHeight, 0.005, 25);
  model.scale.setScalar(scale);

  model.updateMatrixWorld(true);
  const box2 = new THREE.Box3().setFromObject(model);
  const center = new THREE.Vector3();
  if (!Number.isFinite(box2.min.y) || !Number.isFinite(box2.max.y)) {
    model.position.set(0, 0, 0);
    return;
  }
  box2.getCenter(center);
  // Center X/Z and place feet at y=0
  model.position.sub(new THREE.Vector3(center.x, box2.min.y, center.z));
}

function centerModelFeetAtOrigin(model: THREE.Object3D) {
  model.updateMatrixWorld(true);
  const box = new THREE.Box3().setFromObject(model);
  if (!Number.isFinite(box.min.x) || !Number.isFinite(box.min.y) || !Number.isFinite(box.min.z)) {
    model.position.set(0, 0, 0);
    return;
  }
  const center = new THREE.Vector3();
  box.getCenter(center);
  model.position.sub(new THREE.Vector3(center.x, box.min.y, center.z));
}

function normalizeScaleHeuristic(model: THREE.Object3D, minHeight: number, maxHeight: number) {
  model.updateMatrixWorld(true);
  const box = new THREE.Box3().setFromObject(model);
  const size = new THREE.Vector3();
  box.getSize(size);
  const h = size.y;
  if (!Number.isFinite(h) || h <= 1e-4) return;
  if (h > maxHeight) {
    const s = maxHeight / h;
    model.scale.multiplyScalar(s);
  } else if (h < minHeight) {
    const s = minHeight / h;
    model.scale.multiplyScalar(s);
  }
}

function mulberry32(seed: number) {
  let t = seed >>> 0;
  return function () {
    t += 0x6d2b79f5;
    let r = Math.imul(t ^ (t >>> 15), 1 | t);
    r ^= r + Math.imul(r ^ (r >>> 7), 61 | r);
    return ((r ^ (r >>> 14)) >>> 0) / 4294967296;
  };
}

