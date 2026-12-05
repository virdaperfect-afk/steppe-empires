# Mobile RTS Controls and Graphics Implementation Plan

> **For agentic workers:** Use the existing Godot 4.3 project and execute tasks sequentially. Steps use checkbox syntax for tracking.

**Goal:** Make tactical battles reliable and readable on Android while preserving desktop controls and current simulation.
**Architecture:** Keep tactical simulation in `battle.gd` initially, but isolate input/camera calculations behind small helper functions and add tests. Keep Compatibility renderer until device profiling justifies Mobile.
**Tech Stack:** Godot 4.3, GDScript, headless Godot CI, Android export workflow.
**Spec:** `docs/superpowers/specs/2026-12-05-mobile-rts-controls-graphics-design.md`

## Global Constraints
- Godot version remains 4.3.
- Android arm64 build remains supported.
- Desktop mouse/keyboard remains supported.
- Do not copy third-party proprietary assets or source.
- Do not change renderer without benchmark and fallback evidence.

## Review Focus
- Touch begins on HUD then moves onto world: must not issue world orders.
- Two-finger pinch with changing touch order: zoom remains stable.
- Pinch near screen edge: camera remains clamped.
- Portrait and landscape aspect ratios: HUD and minimap stay visible.
- Empty selection / game-over / paused state: no stale touch state.

---

### Task 1: Input and camera regression harness

**Files:**
- Create: `phase1/tests/mobile_input_regression.gd`
- Modify: `.github/workflows/phase3-check.yml`

- [ ] Instantiate tactical scene and verify initial camera, viewport transforms and touch state.
- [ ] Add tests for screen-to-world round trip, camera clamp, minimap viewport bounds and game state.
- [ ] Run new test headless; ensure failures are meaningful before implementation.
- [ ] Add it to Phase 3 validation workflow.

### Task 2: Touch input state machine

**Files:**
- Modify: `phase1/scripts/battle.gd`
- Test: `phase1/tests/mobile_input_regression.gd`

- [ ] Add HUD hit-test helper and reject world input when touch begins over HUD.
- [ ] Separate tap, pan, pinch and box-select states; clear them safely on touch cancellation/release.
- [ ] Make pinch zoom anchor around gesture midpoint instead of viewport center.
- [ ] Keep one-finger pan default and expose box-select mode clearly.
- [ ] Test tap select, move order, gather, build placement, pinch, interrupted pinch and HUD exclusion.

### Task 3: Camera and minimap correctness

**Files:**
- Modify: `phase1/scripts/battle.gd`
- Test: `phase1/tests/mobile_input_regression.gd`

- [ ] Centralize world/screen transforms and camera bounds.
- [ ] Clamp camera using viewport dimensions and zoom, including worlds smaller than viewport.
- [ ] Derive minimap world viewport from the same camera transform; clip it to minimap bounds.
- [ ] Add minimap tap-to-center only after pointer hit-testing and test it separately.

### Task 4: Responsive HUD

**Files:**
- Modify: `phase1/scripts/battle.gd`
- Modify: `phase1/scripts/main_menu.gd`

- [ ] Use viewport-aware button sizing and safe margins.
- [ ] Keep command strip scrollable and ensure selected-unit information does not overlap minimap.
- [ ] Add accessible explicit command mode for move/attack/gather/build.
- [ ] Verify portrait and landscape layouts using headless viewport tests and exported screenshots where available.

### Task 5: Tactical presentation foundation

**Files:**
- Modify: `phase1/scripts/battle.gd`
- Create: `phase1/scripts/battle_presentation.gd` only if extraction can be done without changing simulation contracts.

- [ ] Replace flat unit dots with readable procedural silhouettes, team rings, facing indicators and consistent health bars.
- [ ] Add terrain variation, riverbank/road edges, resource props and building silhouettes.
- [ ] Keep draw-call count and frame time measured; use MultiMesh only if the eventual 3D presentation requires it.
- [ ] Preserve color contrast and low-end fallbacks.

### Task 6: Renderer and performance benchmark

**Files:**
- Create: `phase1/tests/performance_benchmark.gd`
- Modify: `.github/workflows/phase3-check.yml`
- Modify renderer setting only after measurements.

- [ ] Add repeatable 150-unit and 800-unit simulation benchmark.
- [ ] Record frame/update time, draw calls where available, memory and renderer.
- [ ] Compare Compatibility and Mobile renderer in separate test exports.
- [ ] Keep Compatibility as default unless target-device measurements show Mobile is stable and materially faster/better.

### Task 7: Verification and release gate

- [ ] Run all Phase 1/2/3 tests and new mobile regression tests.
- [ ] Export Android APK and verify package metadata/signature.
- [ ] Run on actual Android device: launch, menu touch, battle, camera, minimap, selection, orders, HUD, 10-minute soak.
- [ ] Record known limitations; do not call the build release-ready until device tests pass.

