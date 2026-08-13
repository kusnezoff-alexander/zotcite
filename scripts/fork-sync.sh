#!/usr/bin/env bash
# Sync this fork with jalvesaq/zotcite.
#
#   scripts/fork-sync.sh              # fetch upstream, merge into master, test
#   scripts/fork-sync.sh --check      # only report how far behind master is
#
# On conflict the merge is left in place for you to resolve; see FORK.md for
# which side to take (short version: keep this fork's generic citation-key
# patterns, take everything else from upstream).
set -euo pipefail

cd "$(dirname "$0")/.."

UPSTREAM_URL="https://github.com/jalvesaq/zotcite.git"

if ! git remote get-url upstream >/dev/null 2>&1; then
    echo "==> adding 'upstream' remote"
    git remote add upstream "$UPSTREAM_URL"
fi

echo "==> fetching upstream"
git fetch upstream master

behind=$(git rev-list --count master..upstream/master)
ahead=$(git rev-list --count upstream/master..master)
echo "==> master is $behind commit(s) behind and $ahead ahead of upstream/master"

if [ "${1:-}" = "--check" ]; then
    [ "$behind" -gt 0 ] && git log --oneline master..upstream/master
    exit 0
fi

if [ "$behind" -eq 0 ]; then
    echo "==> nothing to merge"
else
    if [ -n "$(git status --porcelain)" ]; then
        echo "!! working tree is dirty; commit or stash first" >&2
        exit 1
    fi
    current=$(git rev-parse --abbrev-ref HEAD)
    if [ "$current" != "master" ]; then
        echo "==> switching to master (was on $current)"
        git checkout master
    fi
    echo "==> tagging pre-merge state as backup/pre-upstream-merge-$(git rev-parse --short HEAD)"
    git branch "backup/pre-upstream-merge-$(git rev-parse --short HEAD)" || true
    echo "==> merging upstream/master"
    if ! git merge upstream/master; then
        echo
        echo "!! conflicts -- resolve them, then run ./tests/run.sh" >&2
        echo "!! see FORK.md > 'Merging upstream' for which side to take" >&2
        exit 1
    fi
fi

echo "==> running tests"
./tests/run.sh
