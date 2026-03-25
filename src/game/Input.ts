type Key =
  | "KeyW"
  | "KeyA"
  | "KeyS"
  | "KeyD"
  | "Space"
  | "ShiftLeft"
  | "KeyE"
  | "KeyQ"
  | "ArrowUp"
  | "ArrowDown";

export class Input {
  private keys = new Set<string>();
  private mouseDown = false;
  private pointerLocked = false;
  private dx = 0;
  private dy = 0;

  constructor(private target: HTMLElement) {
    const onKeyDown = (e: KeyboardEvent) => this.keys.add(e.code);
    const onKeyUp = (e: KeyboardEvent) => this.keys.delete(e.code);
    const onMouseDown = (e: MouseEvent) => {
      if (e.button === 0) this.mouseDown = true;
      // click-to-lock
      if (!this.pointerLocked) this.target.requestPointerLock?.();
    };
    const onMouseUp = (e: MouseEvent) => {
      if (e.button === 0) this.mouseDown = false;
    };
    const onMouseMove = (e: MouseEvent) => {
      if (!this.pointerLocked) return;
      this.dx += e.movementX;
      this.dy += e.movementY;
    };
    const onPointerLock = () => {
      this.pointerLocked = document.pointerLockElement === this.target;
    };

    window.addEventListener("keydown", onKeyDown);
    window.addEventListener("keyup", onKeyUp);
    window.addEventListener("mousemove", onMouseMove);
    window.addEventListener("mousedown", onMouseDown);
    window.addEventListener("mouseup", onMouseUp);
    document.addEventListener("pointerlockchange", onPointerLock);

    this.dispose = () => {
      window.removeEventListener("keydown", onKeyDown);
      window.removeEventListener("keyup", onKeyUp);
      window.removeEventListener("mousemove", onMouseMove);
      window.removeEventListener("mousedown", onMouseDown);
      window.removeEventListener("mouseup", onMouseUp);
      document.removeEventListener("pointerlockchange", onPointerLock);
    };
  }

  isDown(code: Key) {
    return this.keys.has(code);
  }

  consumeLook() {
    const out = { dx: this.dx, dy: this.dy, pointerLocked: this.pointerLocked };
    this.dx = 0;
    this.dy = 0;
    return out;
  }

  isAttacking() {
    return this.mouseDown;
  }

  dispose() {}
}

