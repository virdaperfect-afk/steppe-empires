# AI test runner

Pure rule modules added by AI contributors are covered by:

```bash
cd Steppe_Empires_V4
./tests/run_all_unit_tests.sh
# or GODOT=/path/to/godot4.3 ./tests/run_all_unit_tests.sh
```

Scene-level regressions (slower):

```bash
godot --headless --path . --script tests/battle_regression_test.gd
godot --headless --path . --script tests/caravan_test.gd
godot --headless --path . --script tests/tribal_ai_test.gd
godot --headless --path . --script tests/performance_300_units_test.gd
```

Feature flags in `data/features.json` gate Phase 3 systems so incomplete UI wiring cannot break Phase 1.
