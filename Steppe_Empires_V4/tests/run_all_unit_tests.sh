#!/usr/bin/env bash
# Headless unit/rule tests for Steppe Empires (no full scene regression).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
if ! command -v "$GODOT" >/dev/null 2>&1; then
  if [[ -x /tmp/Godot_v4.3-stable_linux.x86_64 ]]; then
    GODOT=/tmp/Godot_v4.3-stable_linux.x86_64
  else
    echo "Godot binary not found. Set GODOT=..."
    exit 1
  fi
fi
cd "$ROOT"
TESTS=(
  tests/world_systems_test.gd
  tests/diplomacy_test.gd
  tests/trade_systems_test.gd
  tests/combat_rules_test.gd
  tests/siege_scenario_test.gd
  tests/prisoners_test.gd
  tests/ambush_test.gd
  tests/fame_test.gd
  tests/spies_night_disease_test.gd
  tests/coalitions_test.gd
  tests/fertility_slaves_test.gd
  tests/events_experience_test.gd
  tests/fatigue_test.gd
  tests/fog_horses_test.gd
  tests/world_map_test.gd
  tests/campaign_director_test.gd
  tests/campaign_runtime_test.gd
  tests/building_assets_test.gd
  tests/save_load_test.gd
  tests/unit_anim_state_test.gd
  tests/unit_draw_animation_test.gd
  tests/strategy_formations_test.gd
  tests/world3d_buildings_test.gd
  tests/world3d_smoke_test.gd
)
failed=0
TEST_TIMEOUT_SECONDS="${TEST_TIMEOUT_SECONDS:-120}"
if ! command -v timeout >/dev/null 2>&1; then
  echo "ERROR: GNU timeout is required to prevent a test from hanging indefinitely."
  exit 1
fi
for t in "${TESTS[@]}"; do
  echo "=== START $t (timeout: ${TEST_TIMEOUT_SECONDS}s) ==="
  if timeout --signal=TERM --kill-after=10s "${TEST_TIMEOUT_SECONDS}s" "$GODOT" --headless --path . --script "$t"; then
    echo "=== PASS $t ==="
  else
    status=$?
    if [[ "$status" -eq 124 || "$status" -eq 137 ]]; then
      echo "=== TIMEOUT $t after ${TEST_TIMEOUT_SECONDS}s ==="
    else
      echo "=== FAILED $t (exit: $status) ==="
    fi
    failed=1
  fi
done
if [[ "$failed" -ne 0 ]]; then
  echo "SOME UNIT TESTS FAILED"
  exit 1
fi
echo "ALL UNIT RULE TESTS PASSED"
