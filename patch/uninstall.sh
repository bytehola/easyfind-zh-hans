#!/bin/bash

set -euo pipefail

target_app=${1:-/Applications/EasyFind.app}
real_user=${SUDO_USER:-$USER}
if [[ -n "${SUDO_USER:-}" ]]; then
  user_home=$(dscl . -read "/Users/$real_user" NFSHomeDirectory 2>/dev/null | awk '{print $2}' || true)
  user_home=${user_home:-"/Users/$real_user"}
else
  user_home=$HOME
fi
backup_root=${BACKUP_ROOT:-"$user_home/Library/Application Support/EasyFind-zh-Hans/Backups"}
backup_app="$backup_root/EasyFind-6.0-1034-original.app"

if [[ ! -d "$backup_app" ]]; then
  printf 'Original backup not found: %s\n' "$backup_app" >&2
  exit 1
fi

if [[ $(id -u) -ne 0 && ! -w "$(dirname "$target_app")" ]]; then
  exec sudo -E "$0" "$@"
fi

if pgrep -x EasyFind >/dev/null 2>&1; then
  osascript -e 'tell application id "org.grunenberg.EasyFind" to quit' >/dev/null 2>&1 || true
  sleep 2
  pkill -x EasyFind >/dev/null 2>&1 || true
fi

rm -rf "$target_app"
ditto "$backup_app" "$target_app"
codesign -v --strict --deep "$target_app"

printf 'EasyFind 原版已恢复：%s\n' "$target_app"
