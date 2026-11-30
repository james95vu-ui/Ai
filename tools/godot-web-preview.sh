#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
output="${PREVIEW_OUTPUT:-$PWD/.preview/web}"
mkdir -p "$output"
output="$(cd "$output" && pwd)"
godot="${GODOT:-godot}"
python="${PREVIEW_PYTHON:-python3}"

# Fail before generating portraits and importing the project when the installed
# Godot version has no matching web export templates.
engine_version="$("$godot" --version | sed -E 's/^([0-9]+\.[0-9]+\.[0-9]+).*/\1/')"
templates_root="${GODOT_EXPORT_TEMPLATES:-${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates}"
web_template="$templates_root/$engine_version.stable/web_nothreads_release.zip"
if [[ ! -s "$web_template" ]]; then
  printf 'Missing Godot %s Web export template: %s\n' "$engine_version" "$web_template" >&2
  printf 'Install export templates matching `godot --version`, or set GODOT_EXPORT_TEMPLATES.\n' >&2
  exit 2
fi

# Generate the same assets as the native visual preview.
"$python" godot/tools/generate_display_font.py godot/ui/fonts/vozrozhdenie_display.ttf
"$python" godot/tools/prepare_portraits.py
"$python" godot/tools/prepare_stage_art.py
"$python" godot/tools/upscale_city_stage_art.py
"$godot" --headless --path godot --editor --import
"$godot" --headless --path godot --check-only --script res://main.gd
"$godot" --headless --path godot --export-release "Web Preview" "$output/index.html"

if [[ "${1:-}" == --serve ]]; then
  exec "$python" -m http.server "${PREVIEW_PORT:-8765}" --bind 127.0.0.1 --directory "$output"
fi
