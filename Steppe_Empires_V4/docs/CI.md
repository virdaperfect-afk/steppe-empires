# CI — Godot 4.3

## Workflows

| Workflow | File | When |
|----------|------|------|
| **Godot CI** | `.github/workflows/godot-ci.yml` | PR / push to `main`, `phase3/**`, `ai/**`, `automation/**` |
| Godot cloud validation | `.github/workflows/godot-cloud-validation.yml` | legacy full suite + artifacts |
| Android build | `.github/workflows/android-build.yml` | export pipeline |

## Godot CI jobs

1. **Headless unit + regression**
   - Install Godot 4.3 stable (cached)
   - `tests/run_all_unit_tests.sh` — rule modules, diplomacy, formations, anim, …
   - `battle_regression_test.gd`
   - `strategy_formations_test.gd`
2. **Performance 300 units** (after unit job succeeds)

Logs are uploaded as artifacts (`godot-ci-logs`, `godot-ci-performance`).

## Local run

```bash
cd Steppe_Empires_V4
export GODOT=/path/to/Godot_v4.3-stable_linux.x86_64
./tests/run_all_unit_tests.sh
$GODOT --headless --path . --script tests/battle_regression_test.gd
```
