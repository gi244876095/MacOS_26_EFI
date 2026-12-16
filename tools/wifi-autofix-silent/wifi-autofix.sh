#!/bin/sh
# Wi-Fi boot auto-repair (user-level, no sudo, silent: writes no logs).
# At login+WAIT1 (default 5s): if en1 is already associated, do nothing;
# otherwise power-cycle Wi-Fi once, poll, and retry once if needed.
WAIT1=${WIFI_AUTOFIX_WAIT1:-5}

is_connected() {
  LQ=$(printf 'show State:/Network/Interface/en1/LinkQuality\n' | scutil 2>/dev/null | grep LinkQuality | awk '{print $3}')
  case "$LQ" in
    ''|*[!0-9-]*) return 1 ;;
  esac
  [ "$LQ" -gt 0 ] 2>/dev/null
}

toggle_once() {
  networksetup -setairportpower en1 off >/dev/null 2>&1
  sleep 3
  networksetup -setairportpower en1 on >/dev/null 2>&1
}

poll_connected() {
  ELAPSED=0
  while [ "$ELAPSED" -lt "$1" ]; do
    sleep 3
    ELAPSED=$((ELAPSED + 3))
    if is_connected; then
      return 0
    fi
  done
  return 1
}

sleep "$WAIT1"

if is_connected; then
  exit 0
fi

toggle_once
if poll_connected 45; then
  exit 0
fi

toggle_once
poll_connected 45
exit 0
