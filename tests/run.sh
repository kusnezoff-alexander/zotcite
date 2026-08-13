#!/usr/bin/env bash
# Headless regression suite for this zotcite fork.
#
#   tests/run.sh                # run every *_spec.lua
#   tests/run.sh zseek          # run tests/zseek_spec.lua only
#
# Requires: nvim >= 0.11, sqlite3, telescope.nvim (+ plenary.nvim) and a Zotero
# database. Override the defaults with:
#   ZOTCITE_TEST_SQLITE      path to zotero.sqlite (default ~/Zotero/zotero.sqlite)
#   ZOTCITE_TEST_PLUGIN_DIR  where telescope.nvim lives (default lazy.nvim's dir)
#
# A spec that cannot run (no database, no sqlite3) exits 2 and is reported as
# SKIP, not as a failure.
set -uo pipefail

cd "$(dirname "$0")/.." || exit 1
export ZOTCITE_TEST_SQLITE="${ZOTCITE_TEST_SQLITE:-$HOME/Zotero/zotero.sqlite}"

if [ $# -gt 0 ]; then
    specs=()
    for name in "$@"; do specs+=("tests/${name%_spec.lua}_spec.lua"); done
else
    mapfile -t specs < <(ls tests/*_spec.lua)
fi

failed=0
skipped=0
for spec in "${specs[@]}"; do
    echo "=============================================================="
    echo "== $spec"
    echo "=============================================================="
    # `lua/` and `tests/` are both on package.path so specs can require("helpers").
    nvim --headless -u tests/init.lua \
        --cmd "lua package.path = './tests/?.lua;' .. package.path" \
        -l "$spec"
    case $? in
        0) ;;
        2) skipped=$((skipped + 1)) ;;
        *) failed=$((failed + 1)) ;;
    esac
    echo
done

echo "=============================================================="
if [ "$failed" -gt 0 ]; then
    echo "RESULT: $failed spec(s) failed, $skipped skipped"
    exit 1
fi
echo "RESULT: all specs passed ($skipped skipped)"
