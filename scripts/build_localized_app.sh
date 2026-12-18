#!/bin/bash

set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
source_app=${1:-/Applications/EasyFind.app}
output_app=${2:-"$repo_root/build/EasyFind.app"}
python_bin=${PYTHON_BIN:-"$repo_root/.venv/bin/python"}
entitlements_file="$repo_root/translations/EasyFind.entitlements.plist"

if [[ ! -d "$source_app" ]]; then
  printf 'Source app not found: %s\n' "$source_app" >&2
  exit 1
fi

if [[ ! -x "$python_bin" ]]; then
  printf 'Python environment not found: %s\n' "$python_bin" >&2
  printf 'Create it with: uv venv --python 3.13 .venv\n' >&2
  exit 1
fi

bundle_id=$(plutil -extract CFBundleIdentifier raw -o - "$source_app/Contents/Info.plist")
version=$(plutil -extract CFBundleShortVersionString raw -o - "$source_app/Contents/Info.plist")
build_number=$(plutil -extract CFBundleVersion raw -o - "$source_app/Contents/Info.plist")

if [[ "$bundle_id" != "org.grunenberg.EasyFind" ]]; then
  printf 'Unsupported bundle identifier: %s\n' "$bundle_id" >&2
  exit 1
fi

if [[ "$version" != "6.0" || "$build_number" != "1034" ]]; then
  printf 'Warning: tested with EasyFind 6.0 (1034), found %s (%s).\n' \
    "$version" "$build_number" >&2
fi

rm -rf "$output_app"
mkdir -p "$(dirname "$output_app")"
cp -R "$source_app" "$output_app"
rm -f "$output_app/Contents/embedded.provisionprofile"

info_plist="$output_app/Contents/Info.plist"
for key in CFBundleLocalizations CFBundleAllowMixedLocalizations CFBundleDisplayName; do
  plutil -remove "$key" "$info_plist" >/dev/null 2>&1 || true
done
plutil -insert CFBundleLocalizations -json '["en", "de", "zh-Hans"]' "$info_plist"
plutil -insert CFBundleAllowMixedLocalizations -bool true "$info_plist"
plutil -insert CFBundleDisplayName -string "EasyFind" "$info_plist"
plutil -replace NSAppleEventsUsageDescription -string \
  "EasyFind 会向 Finder 询问最前方窗口所在的文件夹，以便搜索“当前 Finder 窗口”；当您选择“帮助”▸“报告问题”时，也会向邮件应用请求开始撰写问题报告。" \
  "$info_plist"
plutil -replace NSHumanReadableCopyright -string \
  "© 2001–2026 Christian Grunenberg，DEVONtechnologies, LLC。保留所有权利。" \
  "$info_plist"
plutil -replace 'NSServices.0.NSMenuItem.default' -string "使用 EasyFind 查找" "$info_plist"
plutil -replace 'NSServices.1.NSMenuItem.default' -string "使用 EasyFind 搜索文件夹" "$info_plist"

"$python_bin" "$repo_root/scripts/build_localization.py" "$output_app"
plutil -replace HPDBookTitle -string "EasyFind 帮助" \
  "$output_app/Contents/Resources/EasyFind.help/Contents/Info.plist"

codesign --force --deep --options runtime --sign - \
  "$output_app/Contents/Frameworks/ShortcutRecorder.framework"
codesign --force --deep --options runtime --sign - \
  "$output_app/Contents/Frameworks/Sparkle.framework"
codesign --force --options runtime \
  --entitlements "$entitlements_file" \
  --sign - "$output_app"

xattr -dr com.apple.quarantine "$output_app" 2>/dev/null || true
codesign -v --strict --deep "$output_app"

printf 'Built %s\n' "$output_app"
