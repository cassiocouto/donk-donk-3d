#!/usr/bin/env bash
# Headless smoke tests. Requires a Godot 4.3+ binary on PATH (or pass one as $1).
#
#   ./tests/run_headless.sh           # uses `godot`
#   ./tests/run_headless.sh /path/godot
#
# Imports the project, then runs the menu and gameplay smoke scenes. Fails
# (non-zero exit) if either smoke test reports a failure.
set -euo pipefail

GODOT="${1:-godot}"
cd "$(dirname "$0")/.."

echo "== importing project =="
"$GODOT" --headless --import >/dev/null 2>&1 || true

fail=0
for scene in tests/smoke_menus.tscn tests/smoke_play.tscn tests/smoke_map.tscn \
		tests/smoke_flow.tscn; do
	echo "== $scene =="
	if "$GODOT" --headless "res://$scene"; then
		echo "  passed"
	else
		echo "  FAILED"
		fail=1
	fi
done

exit "$fail"
