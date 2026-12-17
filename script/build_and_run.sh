#!/usr/bin/env bash
set -euo pipefail

mode=${1:-run}
case "$mode" in
  run|--debug|--logs|--telemetry|--verify) ;;
  *) echo "Usage: $0 [run|--debug|--logs|--telemetry|--verify]" >&2; exit 2 ;;
esac

cd "$(dirname "${BASH_SOURCE[0]}")/.."
if ! xcodebuild -version >/dev/null 2>&1; then
  echo 'Full Xcode is required. Select it with DEVELOPER_DIR or xcode-select.' >&2
  exit 1
fi
python=${PHOSPHOR_PARK_PYTHON:-python3}
"$python" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 11) else "Phosphor Park needs Python 3.11 or later. Set PHOSPHOR_PARK_PYTHON to its executable.")'
"$python" scripts/build.py --configuration Debug

app="$PWD/build/Build/Products/Debug/WallpaperMachine.app"
binary="$app/Contents/MacOS/WallpaperMachine"
# The upstream app has the same executable name. Relaunch only this checkout's binary.
pkill -f -x "$binary" >/dev/null 2>&1 || true
case "$mode" in
  --debug) exec lldb -- "$binary" ;;
  *) /usr/bin/open -n "$app" ;;
esac
case "$mode" in
  --verify) sleep 1; pgrep -f -x "$binary" ;;
  --logs) exec /usr/bin/log stream --info --style compact --predicate "processImagePath == \"$binary\"" ;;
  --telemetry) exec /usr/bin/log stream --info --style compact --predicate "processImagePath == \"$binary\"" ;;
esac
