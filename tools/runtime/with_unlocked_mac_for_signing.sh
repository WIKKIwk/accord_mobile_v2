#!/usr/bin/env bash
set -euo pipefail

if [[ $# -eq 0 ]]; then
  echo "Usage: $0 <signing-command> [args...]" >&2
  exit 64
fi

if ! console_users="$(/usr/sbin/ioreg -r -n Root -d 1 | /usr/bin/grep -F '"IOConsoleUsers" = ')" ||
  ! console_uid="$(/usr/bin/stat -f %u /dev/console)" ||
  [[ "$console_uid" != "$UID" || "$console_users" != *'"kCGSSessionOnConsoleKey"=Yes'* ]]; then
  echo "Mac ekranining holatini tekshirib bo‘lmadi. Signing boshlanmadi." >&2
  exit 1
fi

if [[ "$console_users" == *'"CGSSessionScreenIsLocked"=Yes'* ]]; then
  echo "Mac ekrani qulflangan. Ekranni qulfdan ochib, signingni qayta boshlang." >&2
  exit 1
fi

exec /usr/bin/caffeinate -di "$@"
