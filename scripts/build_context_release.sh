#!/bin/bash

set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
source_app=${1:-"$repo_root/build/EasyFind.app"}
working_app="$repo_root/build/EasyFind-Context640.app"
release_name='EasyFind-6.0-zh-Hans-Context640'
staging_root="$repo_root/release/$release_name"
archive_path="$repo_root/release/$release_name.zip"

if [[ ! -d "$source_app" ]]; then
  printf 'Localized app not found: %s\n' "$source_app" >&2
  exit 1
fi

rm -rf "$working_app" "$staging_root" "$archive_path"
cp -R "$source_app" "$working_app"
"$repo_root/.venv/bin/python" "$repo_root/tools/patch_content_context.py" "$working_app"
codesign -v --strict --deep "$working_app"

mkdir -p "$staging_root"
ditto "$working_app" "$staging_root/EasyFind 6.0 中文版 Context640.app"
cp "$repo_root/patch/CONTEXT-README.txt" "$staging_root/README.txt"

(cd "$repo_root/release" && zip -qry "$(basename "$archive_path")" "$release_name")

context_hash=$(shasum -a 256 "$archive_path" | awk '{print $1}')
direct_archive="$repo_root/release/EasyFind-6.0-zh-Hans-Direct.zip"
patch_archive="$repo_root/release/EasyFind-6.0-zh-Hans-Patch.zip"
{
  if [[ -f "$direct_archive" ]]; then
    direct_hash=$(shasum -a 256 "$direct_archive" | awk '{print $1}')
    printf '%s  %s\n' "$direct_hash" "$(basename "$direct_archive")"
  fi
  printf '%s  %s\n' "$context_hash" "$(basename "$archive_path")"
  if [[ -f "$patch_archive" ]]; then
    patch_hash=$(shasum -a 256 "$patch_archive" | awk '{print $1}')
    printf '%s  %s\n' "$patch_hash" "$(basename "$patch_archive")"
  fi
} > "$repo_root/release/SHA256SUMS.txt"

printf 'Built %s\nSHA-256: %s\n' "$archive_path" "$context_hash"
