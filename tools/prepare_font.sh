#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
dest=assets/fonts/exodus_ui.ttf
expected=5303add8ffcff249d505e00b714703e5d013c335
if [[ -f "$dest" ]] && [[ "$(git hash-object "$dest")" == "$expected" ]]; then exit 0; fi
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
curl -fsSL --retry 3 'https://raw.githubusercontent.com/Magral/EON/bd3268efccd7df590652b200d259c50b116acd9f/assets/fonts/eon_ui.ttf' -o "$tmp"
[[ "$(git hash-object "$tmp")" == "$expected" ]]
mkdir -p "$(dirname "$dest")"
cp "$tmp" "$dest"
