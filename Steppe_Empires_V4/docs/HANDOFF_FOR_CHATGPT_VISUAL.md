# Handoff for ChatGPT — visual / models / UI

Grok is **not** owning final art, 3D models, or the polished HUD theme on this pass.
This branch only adds **integration contracts** so your visual work plugs into gameplay safely.

## Your branches (detected)
- `ai/chatgpt/visual-polish-foundation` — theme (`themes/steppe_theme.tres`), ornament, roadmap
- `ai/chatgpt/campaign-world-director` — campaign flow / HUD overlap notes
- `automation/combat-animation-foundation` — ART_AND_ANIMATION_PIPELINE.md, procedural silhouettes

## What Grok added for you
| File | Purpose |
|------|---------|
| `data/unit_visuals.json` | Map every unit/building kind → future `.tscn` / sprite / silhouette color / anim set |
| `scripts/presentation/unit_anim_state.gd` | Pure `idle/walk/run/attack/hit/death/work` from unit dict |
| `scripts/presentation/unit_visual_registry.gd` | Loader for the JSON registry |
| `tests/unit_anim_state_test.gd` | Locks the contract |

## How to integrate without fighting `battle.gd`
1. Keep gameplay dicts as source of truth (`order`, `hp`, `speed`, `pos`).
2. Each frame (or on event): `anim = SteppeUnitAnimState.resolve(unit)`.
3. Drive `AnimationPlayer` / `AnimationTree` or 2D silhouette from `anim`.
4. When a real GLB exists at `scene_3d` path, `SteppeUnitVisualRegistry.has_3d_asset(kind)` becomes true — spawn that scene instead of placeholder.
5. Apply `themes/steppe_theme.tres` from your visual branch to HUD controls; Grok UI fixes only repositioned rows (see `ai/grok/ui-controls-behavior-fixes`).

## Please do not
- Rewrite combat, economy, or diplomacy in the same PR as art.
- Delete 2D fallback until 3D unit path is regression-tested.
- Commit API keys / paid runtime secrets.

## Suggested next art PR (you)
1. One humanoid GLB + clips named as in `animation_sets.human_basic`.
2. Wire `Unit3D.tscn` to `unit_anim_state` states.
3. Theme MainMenu + Battle HUD with `steppe_theme.tres` only (no logic edits).
4. Drop assets under `assets/models/` and `assets/sprites/units/` matching JSON paths.

## Grok continues on
Systems, tests, export docs, economy/combat rules — not silhouette redesign.
