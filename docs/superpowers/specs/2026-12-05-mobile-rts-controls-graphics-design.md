# Mobile RTS Controls and Graphics Design

## Intent
Make Steppe Empires a reliable, readable RTS on Android first, while preserving desktop mouse/keyboard support and the existing Godot 4.3 project.

## Current findings
- Tactical battle is currently a single `Node2D` script drawing terrain, buildings, units, projectiles, selection and minimap with CanvasItem draw calls. It is not a 3D tactical battlefield.
- The Phase 3 campaign is a separate `Node3D` scene with primitive 3D terrain and settlements.
- Tactical input is implemented in one `_unhandled_input` handler. It mixes mouse selection, right-click orders, pinch zoom, one-finger camera pan, optional touch-drag box selection and keyboard groups.
- Touch selection defaults off. With it off, a one-finger drag pans the camera; a tap selects or issues an order. This avoids accidental box selection but is not discoverable.
- HUD buttons are fixed at 112x76 and a horizontal scrolling command strip is used. The minimap is anchored top-right and drawn separately.
- Project currently uses Godot 4.3 GL Compatibility for both desktop and mobile, a sensible broad-compatibility baseline but not yet benchmarked against Mobile renderer on the target device.

## Goals
- Predictable Android controls: tap select, tap ground to move, explicit command mode, one-finger pan, pinch zoom, optional box select, no accidental orders from UI touches.
- Desktop RTS controls remain supported.
- Camera and minimap stay within viewport at portrait, landscape, and varied aspect ratios.
- Improve visual clarity and battlefield readability without sacrificing frame time.
- Establish reproducible performance and interaction tests before replacing the renderer or core architecture.

## Non-goals
- Do not copy proprietary assets or source code from commercial RTS games.
- Do not switch renderer or rewrite tactical battle as 3D in one unmeasured change.
- Do not promise phone GPU performance from headless CI.
- Do not replace current gameplay systems while fixing input and presentation.

## Approaches
1. Keep the current 2D tactical renderer, improve input state machine, responsive HUD, camera/minimap math, and art layers. Lowest risk; quickest path to usable Android controls.
2. Rewrite tactical battle in 3D immediately. Highest visual ceiling but would destabilize combat, economy, pathfinding and save compatibility; rejected for the current stabilization pass.
3. Build a hybrid 2.5D tactical renderer after controls and performance baselines are stable. Recommended long-term path: retain simulation and orders, replace presentation incrementally.

## Decisions
- Immediate target is Android usability and stability, with desktop parity.
- Keep Compatibility renderer as baseline until the same benchmark scene is measured on Compatibility and Mobile renderer on target Android hardware.
- Implement touch controls as explicit states, with UI hit-testing and camera-anchored zoom; retain box selection as an opt-in mode initially.
- Keep tactical simulation separate from rendering so future 2.5D/3D presentation does not rewrite gameplay.

## Implementation ownership / calls
- Builder may choose exact control dimensions and touch thresholds based on viewport tests.
- Builder may choose visual palette, unit silhouettes, terrain texture and LOD after profiling.
- Any renderer change must be backed by device or representative GPU benchmark and fallback testing.

## Acceptance
- No touch starting on HUD triggers world selection or movement.
- Pinch zoom keeps the world point under the pinch midpoint stable.
- Camera pan and minimap viewport rectangle remain clamped to world bounds.
- Box selection, tap selection, move, attack, gather, build and recruit work on touch.
- Test landscape and portrait viewports and desktop mouse/keyboard.
- Headless tests pass; Android APK installs and runs on a real device before release claims.
- Performance is measured with 150 and 800 units; target 30 FPS minimum on declared target device, with adaptive quality settings.
