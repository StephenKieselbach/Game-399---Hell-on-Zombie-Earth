import useSound from "use-sound";
import { useEffect, useMemo, useRef, useState } from "react";
import { createGame } from "./game/Game";
import type { HudState } from "./game/types";
import { useAudioUnlock } from "./hooks/useAudioUnlock";

const BEST_DISTANCE_KEY = "hoe-best-distance";

function readStoredBestDistance(): number {
  if (typeof window === "undefined") return 0;
  const raw = window.localStorage.getItem(BEST_DISTANCE_KEY);
  const n = raw == null ? NaN : Number(raw);
  return Number.isFinite(n) && n >= 0 ? n : 0;
}

export function App() {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const gameApiRef = useRef<{ setPaused(paused: boolean): void; setDebugMode(enabled: boolean): void; setThirdPerson(enabled: boolean): void } | null>(null);
  const pausedRef = useRef(false);
  const debugRef = useRef(false);
  const thirdRef = useRef(false);
  const [hud, setHud] = useState<HudState>({
    distance: 0,
    speed: 0,
    health01: 1,
    stamina01: 1,
    threat01: 0,
    mood01: 0,
    enemies: 0,
    strongs: 0
  });
  const [paused, setPaused] = useState(false);
  const [debugMode, setDebugMode] = useState(false);
  const [thirdPerson, setThirdPerson] = useState(false);
  const [bestDistance, setBestDistance] = useState(readStoredBestDistance);

  useAudioUnlock();
  const [playHudClick] = useSound("/assets/audio/sfx_ui_click.wav", { volume: 0.34, interrupt: false });

  const helpText = useMemo(
    () => [
      "Click to lock mouse",
      "WASD move • Shift sprint • Space jump/mantle",
      "Mouse or Arrow Up/Down to look",
      "E drop barricade • Q throw distraction • Mouse1 attack (weak demons only)",
      "Goal: survive and keep moving"
    ],
    []
  );

  useEffect(() => {
    pausedRef.current = paused;
  }, [paused]);
  useEffect(() => {
    debugRef.current = debugMode;
  }, [debugMode]);
  useEffect(() => {
    thirdRef.current = thirdPerson;
  }, [thirdPerson]);

  useEffect(() => {
    setBestDistance((prev) => {
      if (hud.distance <= prev) return prev;
      try {
        window.localStorage.setItem(BEST_DISTANCE_KEY, String(hud.distance));
      } catch {
        /* ignore quota / private mode */
      }
      return hud.distance;
    });
  }, [hud.distance]);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const game = createGame({
      canvas,
      onHud: (h) => setHud({ ...h }),
      onReady: (api) => {
        gameApiRef.current = api;
      }
    });
    const onKey = (e: KeyboardEvent) => {
      if (e.code === "KeyP") {
        e.preventDefault();
        const next = !pausedRef.current;
        pausedRef.current = next;
        setPaused(next);
        gameApiRef.current?.setPaused(next);
        return;
      }
      if (e.code === "F3") {
        e.preventDefault();
        const next = !debugRef.current;
        debugRef.current = next;
        setDebugMode(next);
        gameApiRef.current?.setDebugMode(next);
        return;
      }
      if (e.code === "KeyV") {
        e.preventDefault();
        const next = !thirdRef.current;
        thirdRef.current = next;
        setThirdPerson(next);
        gameApiRef.current?.setThirdPerson(next);
      }
    };
    window.addEventListener("keydown", onKey);
    return () => {
      window.removeEventListener("keydown", onKey);
      game.dispose();
    };
  }, []);

  const togglePause = () => {
    playHudClick();
    const next = !paused;
    setPaused(next);
    gameApiRef.current?.setPaused(next);
  };
  const toggleDebug = () => {
    playHudClick();
    const next = !debugMode;
    setDebugMode(next);
    gameApiRef.current?.setDebugMode(next);
  };
  const toggleCameraMode = () => {
    playHudClick();
    const next = !thirdPerson;
    setThirdPerson(next);
    gameApiRef.current?.setThirdPerson(next);
  };

  return (
    <div className="app">
      <header className="hud hudLeft">
        <div className="title">Hell on Zombie Earth</div>
        <div className="subtitle">Endless chase parkour prototype</div>
        <button
          type="button"
          className="hudButton"
          onMouseDown={(e) => e.preventDefault()}
          onClick={togglePause}
          tabIndex={-1}
        >
          {paused ? "Resume" : "Pause"}
        </button>
        <button
          type="button"
          className="hudButton"
          onMouseDown={(e) => e.preventDefault()}
          onClick={toggleDebug}
          tabIndex={-1}
        >
          {debugMode ? "Debug: ON" : "Debug: OFF"}
        </button>
        <button
          type="button"
          className="hudButton"
          onMouseDown={(e) => e.preventDefault()}
          onClick={toggleCameraMode}
          tabIndex={-1}
        >
          {thirdPerson ? "Camera: Third" : "Camera: First"}
        </button>
        <div className="hudRow">
          <div className="hudLabel">Distance</div>
          <div className="hudValue">{Math.floor(hud.distance)}m</div>
        </div>
        <div className="hudRow">
          <div className="hudLabel">Best</div>
          <div className="hudValue">{Math.floor(bestDistance)}m</div>
        </div>
        <div className="hudRow">
          <div className="hudLabel">Health</div>
          <div className="hudValue">
            <div className="bar barHealth">
              <div className="barFill" style={{ width: `${Math.floor(hud.health01 * 100)}%` }} />
            </div>
          </div>
        </div>
        <div className="hudRow">
          <div className="hudLabel">Stamina</div>
          <div className="hudValue">
            <div className="bar">
              <div className="barFill" style={{ width: `${Math.floor(hud.stamina01 * 100)}%` }} />
            </div>
          </div>
        </div>
        <div className="hudRow">
          <div className="hudLabel">Threat</div>
          <div className="hudValue">
            <div className="bar barThreat">
              <div className="barFill" style={{ width: `${Math.floor(hud.threat01 * 100)}%` }} />
            </div>
          </div>
        </div>
      </header>
      <aside className="hud hudRight">
        <div className="hudMiniTitle">Controls</div>
        {helpText.map((t) => (
          <div key={t} className="hudHint">
            {t}
          </div>
        ))}
        <div className="hudHint">F3 toggle debug hitboxes</div>
        <div className="hudHint">V toggle first/third person</div>
        <div className="hudMiniTitle">Chase</div>
        <div className="hudHint">
          Enemies: <b>{hud.enemies}</b> (strong: <b>{hud.strongs}</b>)
        </div>
        {hud.message ? <div className="hudCallout">{hud.message}</div> : null}
      </aside>
      <canvas ref={canvasRef} className="gameCanvas" />
    </div>
  );
}

