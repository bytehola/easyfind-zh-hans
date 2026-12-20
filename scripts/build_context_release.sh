#!/bin/bash

set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
source_app=${1:-"$repo_root/build/EasyFind.app"}
working_app="$repo_root/build/EasyFind-ContextLines.app"
patch_dylib="$repo_root/build/EasyFindContextPatch.dylib"
release_name='EasyFind-6.0-zh-Hans-ContextLines'
staging_root="$repo_root/release/$release_name"
archive_path="$repo_root/release/$release_name.zip"

if [[ ! -d "$source_app" ]]; then
  printf 'Localized app not found: %s\n' "$source_app" >&2
  exit 1
fi

mkdir -p "$repo_root/build"
clang -dynamiclib -fobjc-arc \
  -arch arm64 -arch x86_64 \
  -mmacosx-version-min=15.0 \
  -framework AppKit -framework Foundation \
  -o "$patch_dylib" "$repo_root/sources/EasyFindContextPatch.m"
codesign --force --options runtime --sign - "$patch_dylib"

rm -rf "$working_app" "$staging_root" "$archive_path"
cp -R "$source_app" "$working_app"
cp "$patch_dylib" "$working_app/Contents/Frameworks/EasyFindContextPatch.dylib"

info_plist="$working_app/Contents/Info.plist"
plutil -remove LSEnvironment "$info_plist" >/dev/null 2>&1 || true
plutil -insert LSEnvironment -json \
  '{"DYLD_INSERT_LIBRARIES":"@executable_path/../Frameworks/EasyFindContextPatch.dylib"}' \
  "$info_plist"

codesign --force --options runtime \
  --entitlements "$repo_root/translations/EasyFind.entitlements.plist" \
  --sign - "$working_app"
codesign -v --strict --deep "$working_app"

mkdir -p "$staging_root"
ditto "$working_app" "$staging_root/EasyFind 6.0 中文版 ContextLines.app"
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
