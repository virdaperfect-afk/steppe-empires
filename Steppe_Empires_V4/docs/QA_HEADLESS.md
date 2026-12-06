# QA Headless Baseline (Role D)

Godot version used for validation: **4.3.stable**

## Required smoke checks

Run from `Steppe_Empires_V4/`:

```bash
# 1. Editor import / parse (should exit cleanly)
godot --headless --editor --quit-after 1

# 2. New comprehensive smoke (scene + seasons + tribes + UI hooks)
godot --headless --path . --script tests/qa_headless_smoke_test.gd

# 3. Existing system tests
godot --headless --path . --script tests/world_systems_test.gd
godot --headless --path . --script tests/diplomacy_test.gd
godot --headless --path . --script tests/trade_systems_test.gd
godot --headless --path . --script tests/caravan_test.gd
godot --headless --path . --script tests/tribal_ai_test.gd
godot --headless --path . --script tests/city_governance_test.gd
godot --headless --path . --script tests/battle_regression_test.gd

# 4. Performance baseline (300 units)
godot --headless --path . --script tests/performance_300_units_test.gd
```

## Expected results

- All listed tests print `PASSED` / `PASS` and exit code 0.
- `qa_headless_smoke_test.gd` must report Godot version, 6 tribes, season name, and finish with `QA_HEADLESS_SMOKE: PASSED`.
- Performance test currently measures ~5 s for 2 simulation frames with 300 units on a typical CI CPU; treat large regressions as failures.

## Android / touch

This PR only establishes the headless baseline. Real-device Android validation and touch-control checks remain future work under issue #20 and must not be claimed until run on a physical device.

## Notes for CI

Prefer the exact commands above. Do not mark a test as passed unless the command was executed and the output captured.
