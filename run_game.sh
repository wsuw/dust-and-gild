#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GODOT_BIN="${GODOT_BIN:-$HOME/.local/bin/godot}"

if [[ ! -x "$GODOT_BIN" ]]; then
  GODOT_BIN="$(command -v godot || command -v godot4 || echo godot)"
fi

if grep -qi microsoft /proc/version 2>/dev/null && [[ -d /usr/lib/wsl/lib ]]; then
  export GALLIUM_DRIVER=d3d12
  export LD_LIBRARY_PATH="/usr/lib/wsl/lib:${LD_LIBRARY_PATH:-}"
  EXTRA_ARGS=(--rendering-driver opengl3)
  if [[ -S /mnt/wslg/PulseServer ]]; then
    export PULSE_SERVER="${PULSE_SERVER:-unix:/mnt/wslg/PulseServer}"
    EXTRA_ARGS+=(--audio-driver PulseAudio)
  fi
  exec "$GODOT_BIN" --path "$ROOT_DIR" "${EXTRA_ARGS[@]}" "$@"
else
  exec "$GODOT_BIN" --path "$ROOT_DIR" "$@"
fi
