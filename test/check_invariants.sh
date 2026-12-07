#!/bin/sh
# Static invariant checks for assistant.koplugin. Needs only POSIX sh, git and
# grep (plus luajit for the syntax pass), so it runs without a KOReader
# install. ./test/run.sh calls it before the LuaJIT suite; CI runs it as its
# own step.
#
# Scope: tracked *.lua outside l10n/ and lib/ (vendored upstream code).
#
# Usage: ./test/check_invariants.sh [luajit]
#        luajit defaults to /usr/lib/koreader/luajit, then `luajit` on PATH;
#        the syntax pass is skipped when neither exists.

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_DIR" || exit 1

LUA_FILES="$(git ls-files '*.lua' | grep -vE '^(l10n|lib)/')"
status=0

fail() {
    echo "INVARIANT FAILED: $1"
    echo "$2" | sed 's/^/    /'
    status=1
}

# 1. JSON goes through rapidjson only.
hits="$(echo "$LUA_FILES" | xargs grep -nE \
    "require[[:space:]]*\(?[[:space:]]*[\"'](dkjson|cjson|cjson\.safe|json)[\"']" 2>/dev/null)"
[ -n "$hits" ] && fail "require rapidjson only, never dkjson/cjson/json" "$hits"

# 2. The ui_providers / ui_search_tools settings are written only by the
#    registries (core/*_registry.lua). Tests may seed them directly.
hits="$(echo "$LUA_FILES" | grep -vE '^(core/[a-z_]+_registry\.lua|test/.*)$' \
    | xargs grep -nE "(saveSetting|delSetting)[[:space:]]*\([[:space:]]*[\"']ui_" 2>/dev/null)"
[ -n "$hits" ] && fail "ui_* settings are saved only via core/*_registry.lua (Registry/SearchRegistry)" "$hits"

# 3. Every Lua file parses (loadfile only; never `luajit -bl`).
LUAJIT="${1:-}"
if [ -z "$LUAJIT" ]; then
    if [ -x /usr/lib/koreader/luajit ]; then
        LUAJIT=/usr/lib/koreader/luajit
    elif command -v luajit >/dev/null 2>&1; then
        LUAJIT=luajit
    fi
fi
if [ -n "$LUAJIT" ]; then
    bad=""
    for f in $LUA_FILES; do
        err="$("$LUAJIT" -e "local ok, e = loadfile('$f') if not ok then io.stderr:write(e) os.exit(1) end" 2>&1)" \
            || bad="$bad$err
"
    done
    [ -n "$bad" ] && fail "Lua syntax (loadfile)" "$bad"
else
    echo "check_invariants: no luajit found, syntax pass skipped"
fi

if [ "$status" -eq 0 ]; then
    echo "check_invariants: OK ($(echo "$LUA_FILES" | wc -l | tr -d ' ') files)"
fi
exit "$status"
