#!/usr/bin/env bash
# Headless unit/rule tests for Steppe Empires (CI + local).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
if ! command -v "$GODOT" >/dev/null 2>&1; then
  if [[ -x /tmp/Godot_v4.3-stable_linux.x86_64 ]]; then
    GODOT=/tmp/Godot_v4.3-stable_linux.x86_64
  elif [[ -x "${RUNNER_TEMP:-/tmp}/godot/Godot_v4.3-stable_linux.x86_64" ]]; then
    GODOT="${RUNNER_TEMP}/godot/Godot_v4.3-stable_linux.x86_64"
  else
    echo "Godot binary not found. Set GODOT=..."
    exit 1
  fi
fi
cd "$ROOT"

# Prefer explicit list so CI order is stable; append any new test_*.gd not listed.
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
  tests/strategy_formations_test.gd
  tests/unit_anim_state_test.gd
  tests/unit_draw_animation_test.gd
  tests/city_governance_test.gd
  tests/caravan_test.gd
  tests/tribal_ai_test.gd
  tests/phase1_building_test.gd
)

failed=0
passed=0
for t in "${TESTS[@]}"; do
  if [[ ! -f "$t" ]]; then
    echo "SKIP missing $t"
    continue
  fi
  echo "=== $t ==="
  log="$(mktemp)"
  if ! "$GODOT" --headless --path . --script "$t" >"$log" 2>&1; then
    echo "FAILED $t (exit code)"
    tail -n 30 "$log"
    failed=1
  elif grep -qiE "TESTS FAILED|TEST FAILED|REGRESSION TEST FAILED" "$log"; then
    echo "FAILED $t (assertion)"
    tail -n 30 "$log"
    failed=1
  else
    echo "OK $t"
    passed=$((passed + 1))
  fi
  rm -f "$log"
done

echo "==== unit tests passed=$passed ===="
if [[ "$failed" -ne 0 ]]; then
  echo "SOME UNIT TESTS FAILED"
  exit 1
fi
echo "ALL UNIT RULE TESTS PASSED"
