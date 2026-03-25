export type HudState = {
  distance: number;
  speed: number;
  health01: number;
  stamina01: number;
  threat01: number;
  mood01: number;
  enemies: number;
  strongs: number;
  message?: string;
};

export type GameOptions = {
  canvas: HTMLCanvasElement;
  onHud?: (hud: HudState) => void;
  onReady?: (api: GameApi) => void;
};

export type GameApi = {
  setPaused(paused: boolean): void;
  setDebugMode(enabled: boolean): void;
  setThirdPerson(enabled: boolean): void;
};

export type Disposable = { dispose(): void } & GameApi;

