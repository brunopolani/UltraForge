#!/usr/bin/env bash

set -euo pipefail

if [[ -n "$(git status --porcelain)" ]]; then
    echo "Refusing to sync: the working tree is not clean." >&2
    exit 1
fi

if ! git remote get-url upstream >/dev/null 2>&1; then
    echo "Refusing to sync: the 'upstream' remote is not configured." >&2
    exit 1
fi

branch="upstream-sync/$(date +%F)"
if git show-ref --verify --quiet "refs/heads/${branch}"; then
    echo "Refusing to overwrite existing branch ${branch}." >&2
    exit 1
fi

git fetch origin --prune
git fetch upstream --prune
git switch -c "${branch}"

if ! git merge --no-edit upstream/main; then
    echo "Upstream merge has conflicts. Resolve them manually on ${branch}." >&2
    echo "UltraForge changes were not discarded and nothing was force-pushed." >&2
    exit 1
fi

git diff --check

echo "Upstream merge prepared on ${branch}; review and test it before merging."
echo "Firmware build command:"
echo "  cd firmware"
echo "  GNU_INSTALL_ROOT=/opt/arm/arm-gnu-toolchain-15.2.rel1-darwin-arm64-arm-none-eabi/bin/ bash build.sh"
