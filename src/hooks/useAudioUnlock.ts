import { Howler } from "howler";
import { useEffect } from "react";

/** Resume Web Audio after a user gesture (required by many browsers before Howler playback). */
export function useAudioUnlock() {
  useEffect(() => {
    const unlock = () => {
      if (Howler.ctx?.state === "suspended") void Howler.ctx.resume();
    };
    window.addEventListener("pointerdown", unlock);
    window.addEventListener("keydown", unlock);
    return () => {
      window.removeEventListener("pointerdown", unlock);
      window.removeEventListener("keydown", unlock);
    };
  }, []);
}
