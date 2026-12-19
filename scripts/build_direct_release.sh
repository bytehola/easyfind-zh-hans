#!/bin/bash

set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
localized_app=${1:-"$repo_root/build/EasyFind.app"}
release_name='EasyFind-6.0-zh-Hans-Direct'
staging_root="$repo_root/release/$release_name"
archive_path="$repo_root/release/$release_name.zip"

if [[ ! -d "$localized_app" ]]; then
  printf 'Localized app not found: %s\n' "$localized_app" >&2
  exit 1
fi

rm -rf "$staging_root" "$archive_path"
mkdir -p "$staging_root"
ditto "$localized_app" "$staging_root/EasyFind 6.0 中文版.app"
cp "$repo_root/patch/DIRECT-README.txt" "$staging_root/README.txt"
codesign -v --strict --deep "$staging_root/EasyFind 6.0 中文版.app"

(cd "$repo_root/release" && zip -qry "$(basename "$archive_path")" "$release_name")

direct_hash=$(shasum -a 256 "$archive_path" | awk '{print $1}')
patch_archive="$repo_root/release/EasyFind-6.0-zh-Hans-Patch.zip"
{
  printf '%s  %s\n' "$direct_hash" "$(basename "$archive_path")"
  if [[ -f "$patch_archive" ]]; then
    patch_hash=$(shasum -a 256 "$patch_archive" | awk '{print $1}')
    printf '%s  %s\n' "$patch_hash" "$(basename "$patch_archive")"
  fi
} > "$repo_root/release/SHA256SUMS.txt"

printf 'Built %s\nSHA-256: %s\n' "$archive_path" "$direct_hash"
