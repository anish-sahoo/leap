#!/usr/bin/env bash
# Print the next release tag from the latest vX.Y.Z tag and a SemVer bump.
#   Scripts/next-version.sh minor   # v1.0.0 -> v1.1.0
# Used by the Changelog and Release workflows so they always agree.
set -euo pipefail

BUMP="${1:?usage: next-version.sh patch|minor|major}"
LATEST=$(git tag --list 'v*.*.*' --sort=-v:refname | head -n1)
LATEST=${LATEST:-v0.0.0}
IFS=. read -r MA MI PA <<< "${LATEST#v}"
case "$BUMP" in
    major) MA=$((MA + 1)); MI=0; PA=0 ;;
    minor) MI=$((MI + 1)); PA=0 ;;
    patch) PA=$((PA + 1)) ;;
    *) echo "unknown bump '$BUMP'" >&2; exit 1 ;;
esac
echo "v$MA.$MI.$PA"
