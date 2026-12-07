#!/bin/sh
# Run the assistant.koplugin test suite.
# Usage: ./test/run.sh          (run all tests)
#        ./test/run.sh exttools (run a single module)
set -e

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

# Static invariants (rapidjson only, ui_* settings via registries, syntax).
"$PROJECT_DIR/test/check_invariants.sh" /usr/lib/koreader/luajit

cd /usr/lib/koreader
exec /usr/lib/koreader/luajit "$PROJECT_DIR/test/run_tests.lua" "$PROJECT_DIR" "$@"