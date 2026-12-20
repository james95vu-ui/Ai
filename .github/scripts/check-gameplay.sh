#!/usr/bin/env bash
# Safe, isolated Godot tests. This script never builds or signs an APK.
set -euo pipefail

engine=${GODOT_BIN:-godot}
logs=$(mktemp -d "${RUNNER_TEMP:-/tmp}/voz-gameplay.XXXXXX")
printf 'Gameplay smoke test logs: %s\n' "$logs"

run_check() {
  local scenario=$1 expected=$2
  local output="$logs/$scenario.log"
  timeout 60s "$engine" --headless --path godot --script "res://tools/$scenario.gd" 2>&1 | tee "$output"
  # Godot can report script errors with exit 0. Require a positive receipt too.
  # Only the existing headless resource cleanup diagnostic may follow a pass.
  awk -v marker="$expected" '
    { sub(/\r$/, "") }
    index($0, marker) { passed=1 }
    /^ERROR: [0-9]+ resources still in use at exit \(run with --verbose for details\)\.$/ && passed { next }
    /^ERROR:|SCRIPT ERROR|Parse Error|Failed to load script/ { print; bad=1 }
    END { exit (bad || !passed) }
  ' "$output"
}

run_check onboarding_first_tap_test 'PASS fresh Google account'
run_check arcade_integration_test 'PASS arcade hub:'
run_check player_city_ranking_test 'PASS player city ranking UI:'
run_check android_cutout_layout_test 'PASS Android top safe area:'
run_check tap_chest_page_test 'PASS tap chest page:'
