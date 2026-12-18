#!/bin/bash

set -euo pipefail

patch_root=$(cd "$(dirname "$0")" && pwd)
target_app=${1:-/Applications/EasyFind.app}

if [[ ! -d "$target_app" ]]; then
  printf 'EasyFind.app not found: %s\n' "$target_app" >&2
  exit 1
fi

bundle_id=$(plutil -extract CFBundleIdentifier raw -o - "$target_app/Contents/Info.plist")
version=$(plutil -extract CFBundleShortVersionString raw -o - "$target_app/Contents/Info.plist")
build_number=$(plutil -extract CFBundleVersion raw -o - "$target_app/Contents/Info.plist")

if [[ "$bundle_id" != "org.grunenberg.EasyFind" ]]; then
  printf 'Unsupported bundle identifier: %s\n' "$bundle_id" >&2
  exit 1
fi

if [[ "$version" != "6.0" || "$build_number" != "1034" ]]; then
  printf 'This patch targets EasyFind 6.0 (1034), found %s (%s).\n' \
    "$version" "$build_number" >&2
  if [[ "${ALLOW_UNSUPPORTED:-0}" != "1" ]]; then
    printf 'Set ALLOW_UNSUPPORTED=1 to continue anyway.\n' >&2
    exit 1
  fi
fi

if [[ $(id -u) -ne 0 && ! -w "$target_app" ]]; then
  exec sudo -E "$0" "$@"
fi

real_user=${SUDO_USER:-$USER}
if [[ -n "${SUDO_USER:-}" ]]; then
  user_home=$(dscl . -read "/Users/$real_user" NFSHomeDirectory 2>/dev/null | awk '{print $2}' || true)
  user_home=${user_home:-"/Users/$real_user"}
else
  user_home=$HOME
fi
backup_root=${BACKUP_ROOT:-"$user_home/Library/Application Support/EasyFind-zh-Hans/Backups"}
backup_app="$backup_root/EasyFind-6.0-1034-original.app"
mkdir -p "$backup_root"

if [[ ! -d "$backup_app" ]]; then
  ditto "$target_app" "$backup_app"
fi
codesign -v --strict --deep "$backup_app"

if pgrep -x EasyFind >/dev/null 2>&1; then
  osascript -e 'tell application id "org.grunenberg.EasyFind" to quit' >/dev/null 2>&1 || true
  sleep 2
  pkill -x EasyFind >/dev/null 2>&1 || true
fi

restore_backup() {
  rm -rf "$target_app"
  ditto "$backup_app" "$target_app"
  printf 'Patch failed; original app restored from %s\n' "$backup_app" >&2
}
trap restore_backup ERR

for relative_path in \
  'Contents/Resources/zh-Hans.lproj' \
  'Contents/Resources/EasyFind.help/Contents/Resources/zh-Hans.lproj' \
  'Contents/Frameworks/ShortcutRecorder.framework/Versions/A/Resources/zh-Hans.lproj' \
  'Contents/Frameworks/Sparkle.framework/Versions/A/Resources/zh-Hans.lproj' \
  'Contents/Frameworks/Sparkle.framework/Versions/A/Resources/Autoupdate.app/Contents/Resources/zh-Hans.lproj'; do
  rm -rf "$target_app/$relative_path"
  mkdir -p "$(dirname "$target_app/$relative_path")"
  ditto "$patch_root/payload/$relative_path" "$target_app/$relative_path"
done

info_plist="$target_app/Contents/Info.plist"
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
plutil -replace HPDBookTitle -string "EasyFind 帮助" \
  "$target_app/Contents/Resources/EasyFind.help/Contents/Info.plist"

rm -f "$target_app/Contents/embedded.provisionprofile"
codesign --force --deep --options runtime --sign - \
  "$target_app/Contents/Frameworks/ShortcutRecorder.framework"
codesign --force --deep --options runtime --sign - \
  "$target_app/Contents/Frameworks/Sparkle.framework"
codesign --force --options runtime \
  --entitlements "$patch_root/EasyFind.entitlements.plist" \
  --sign - "$target_app"

xattr -dr com.apple.quarantine "$target_app" 2>/dev/null || true
codesign -v --strict --deep "$target_app"
trap - ERR

printf 'EasyFind 6.0 中文补丁已安装。\n'
printf 'Original backup: %s\n' "$backup_app"
