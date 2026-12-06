# RTS camera controls

The Battle scene uses a world-space 2D camera transform. Camera movement is clamped to the 4096×4096 battlefield.

## Desktop

- **WASD / arrow keys** — pan the camera.
- **Middle mouse button + drag** — pan without issuing orders or selecting units.
- **Mouse wheel** — zoom in/out around the cursor position.
- **Home** — return to the starting camera position and 1× zoom.
- **Left mouse** — select units / drag a selection rectangle.
- **Right mouse** — issue movement orders; double right-click keeps the existing attack-move behavior.

## Android / touch

- **One finger drag on empty ground** — pan the camera.
- **Tap a unit** — select it; drag from a friendly unit to box-select as before.
- **Two-finger pinch** — zoom around the pinch midpoint; moving the midpoint also moves the camera.
- **On-screen − / + buttons** — zoom out/in; **⌖** returns to the starting view.
- Camera movement remains clamped to the world bounds.

## Zoom behavior

The zoom range is 0.45× to 2.2×. Cursor-anchored and pinch-midpoint-anchored zoom preserve the world point under the chosen screen anchor, except when the world boundary clamp prevents further movement.

## Validation still required

Run the Battle scene in Godot 4.3 at desktop and mobile aspect ratios. Confirm pointer/touch coordinates remain correct with HUD overlays, verify one-finger selection gestures, and profile touch responsiveness on a physical Android device. The GitHub headless checks do not replace device testing.
