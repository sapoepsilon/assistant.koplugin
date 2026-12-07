#!/bin/sh
# Guard against hand-edited translation catalogues. The l10n/Makefile
# generator owns l10n/*/*.po and *.mo: a commit that changes them must be a
# generator commit, i.e. its subject starts with "l10n: " and it touches
# nothing outside l10n/. To fix a wrong translation, empty its msgstr in a
# generator run (see l10n/README.md); never patch the msgstr by hand.
#
# Usage: ./test/check_po_commits.sh <base-ref> [head-ref]   (checks base..head)

BASE="${1:?usage: check_po_commits.sh <base-ref> [head-ref]}"
HEAD_REF="${2:-HEAD}"

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_DIR" || exit 1

status=0
for c in $(git rev-list "$BASE..$HEAD_REF"); do
    files="$(git diff-tree --no-commit-id --name-only -r "$c")"
    echo "$files" | grep -qE '^l10n/[^/]+/[^/]+\.(po|mo)$' || continue
    subject="$(git log -1 --format=%s "$c")"
    outside="$(echo "$files" | grep -v '^l10n/')"
    if ! echo "$subject" | grep -qE '^l10n: '; then
        echo "PO CHECK FAILED: $(git log -1 --format=%h "$c") changes l10n catalogues but is not an 'l10n: ' generator commit: $subject"
        status=1
    elif [ -n "$outside" ]; then
        echo "PO CHECK FAILED: $(git log -1 --format=%h "$c") is an l10n commit that also touches non-l10n files:"
        echo "$outside" | sed 's/^/    /'
        status=1
    fi
done
[ "$status" -eq 0 ] && echo "check_po_commits: OK ($BASE..$HEAD_REF)"
exit "$status"
