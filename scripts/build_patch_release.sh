#!/bin/bash

set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
localized_app=${1:-"$repo_root/build/EasyFind.app"}
release_name='EasyFind-6.0-zh-Hans-Patch'
staging_root="$repo_root/release/$release_name"
archive_path="$repo_root/release/$release_name.zip"

if [[ ! -d "$localized_app" ]]; then
  printf 'Localized app not found: %s\n' "$localized_app" >&2
  printf 'Run scripts/build_localized_app.sh first.\n' >&2
  exit 1
fi

rm -rf "$staging_root" "$archive_path"
mkdir -p "$staging_root"
cp "$repo_root/patch/apply.sh" "$staging_root/apply.sh"
cp "$repo_root/patch/uninstall.sh" "$staging_root/uninstall.sh"
cp "$repo_root/patch/README.txt" "$staging_root/README.txt"
cp "$repo_root/translations/EasyFind.entitlements.plist" \
  "$staging_root/EasyFind.entitlements.plist"

for relative_path in \
  'Contents/Resources/zh-Hans.lproj' \
  'Contents/Resources/EasyFind.help/Contents/Resources/zh-Hans.lproj' \
  'Contents/Frameworks/ShortcutRecorder.framework/Versions/A/Resources/zh-Hans.lproj' \
  'Contents/Frameworks/Sparkle.framework/Versions/A/Resources/zh-Hans.lproj' \
  'Contents/Frameworks/Sparkle.framework/Versions/A/Resources/Autoupdate.app/Contents/Resources/zh-Hans.lproj'; do
  mkdir -p "$(dirname "$staging_root/payload/$relative_path")"
  ditto "$localized_app/$relative_path" "$staging_root/payload/$relative_path"
done

printf '%s\n' \
  'EasyFind 6.0 中文补丁' \
  'Target: EasyFind 6.0 (Build 1034)' \
  'Payload: localization resources only, no vendor binary' \
  'Signature: ad-hoc hardened runtime' \
  > "$staging_root/BUILD-INFO.txt"

(cd "$repo_root/release" && zip -qry "$(basename "$archive_path")" "$release_name")
archive_hash=$(shasum -a 256 "$archive_path" | awk '{print $1}')
printf '%s  %s\n' "$archive_hash" "$(basename "$archive_path")" \
  > "$repo_root/release/SHA256SUMS.txt"

printf 'Built %s\nSHA-256: %s\n' "$archive_path" "$archive_hash"
