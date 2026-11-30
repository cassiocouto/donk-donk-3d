#!/usr/bin/env bash
# Headless smoke tests. Requires a Godot 4.3+ binary on PATH (or pass one as $1).
#
#   ./tests/run_headless.sh           # uses `godot`
#   ./tests/run_headless.sh /path/godot
#
# Imports the project, then runs every smoke scene. Fails (non-zero exit) if
# any smoke test reports a failure or hangs.
set -euo pipefail

GODOT="${1:-godot}"
cd "$(dirname "$0")/.."

echo "== importing project =="
"$GODOT" --headless --import >/dev/null 2>&1 || true

# A script parse error leaves a test scene running forever (it never reaches
# quit()), so cap each scene. `timeout` is GNU coreutils; skip it if absent.
TIMEOUT=()
if command -v timeout >/dev/null 2>&1; then
	TIMEOUT=(timeout 300)
fi

fail=0
for scene in tests/smoke_menus.tscn tests/smoke_play.tscn tests/smoke_map.tscn \
		tests/smoke_flow.tscn tests/smoke_gate.tscn tests/smoke_save.tscn; do
	echo "== $scene =="
	if "${TIMEOUT[@]}" "$GODOT" --headless "res://$scene"; then
		echo "  passed"
	else
		echo "  FAILED"
		fail=1
	fi
done

exit "$fail"
