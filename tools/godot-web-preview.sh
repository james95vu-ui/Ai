#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
output="${PREVIEW_OUTPUT:-$PWD/.preview/web}"
mkdir -p "$output"
output="$(cd "$output" && pwd)"
godot="${GODOT:-godot}"
python="${PREVIEW_PYTHON:-python3}"

# Generate the same assets as the native visual preview.
"$python" godot/tools/generate_display_font.py godot/ui/fonts/vozrozhdenie_display.ttf
"$python" godot/tools/prepare_portraits.py
"$python" godot/tools/prepare_stage_art.py
"$godot" --headless --path godot --editor --import
"$godot" --headless --path godot --check-only --script res://main.gd
"$godot" --headless --path godot --export-release "Web Preview" "$output/index.html"

if [[ "${1:-}" == --serve ]]; then
  exec "$python" -m http.server "${PREVIEW_PORT:-8765}" --bind 127.0.0.1 --directory "$output"
fi
