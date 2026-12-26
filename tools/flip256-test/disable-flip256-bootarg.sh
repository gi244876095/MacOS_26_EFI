#!/bin/bash
# Roll back the ESP boot-arg change made by enable-flip256-bootarg.sh (removes only -nvrmflip256).
# Usage: sudo bash "/Users/will/Applications/NullMoth ARM/build/flip256-test/disable-flip256-bootarg.sh"
set -euo pipefail
ESP_DISK="/dev/disk0s1"
MOUNT_FALLBACK="/Volumes/ESP-NullMoth"
ROLL="/Users/will/Applications/NullMoth ARM/build/flip256-test"
KEY=":NVRAM:Add:7C436110-AB2A-4BBB-A880-FE41995C9F82:boot-args"
TOKEN="-nvrmflip256"
TS="$(date +%Y%m%d-%H%M%S)"
mkdir -p "$ROLL"; umask 022
LOG="$ROLL/disable-bootarg-$TS.log"
die() { printf 'ERROR: %s\n' "$*" | tee -a "$LOG" >&2; exit 1; }
log() { printf '%s\n' "$*" | tee -a "$LOG"; }
[ "$(id -u)" -eq 0 ] || die "请用 sudo 运行：sudo bash \"$0\""
: > "$LOG"
diskutil info -plist "$ESP_DISK" >/dev/null 2>&1 || die "找不到 $ESP_DISK"
NAME="$(diskutil info -plist "$ESP_DISK" | plutil -extract VolumeName raw - 2>/dev/null || true)"
SIZE="$(diskutil info -plist "$ESP_DISK" | plutil -extract TotalSize raw - 2>/dev/null || true)"
[ "$NAME" = "NO NAME" ] || die "$ESP_DISK 卷标是 '$NAME'，不是 'NO NAME'，中止"
[ "$SIZE" = "209715200" ] || die "$ESP_DISK 大小是 $SIZE，不是 209715200，中止"
MP="$(diskutil info -plist "$ESP_DISK" | plutil -extract MountPoint raw - 2>/dev/null || true)"
MOUNTED=0
if [ -z "$MP" ]; then
  MP="$MOUNT_FALLBACK"; mkdir -p "$MP"
  diskutil mount -mountPoint "$MP" "$ESP_DISK" >/dev/null
  MOUNTED=1
fi
cleanup() { if [ "$MOUNTED" -eq 1 ]; then sync; diskutil unmount "$MP" >/dev/null 2>&1 || diskutil unmount force "$MP" >/dev/null 2>&1 || true; fi; }
trap cleanup EXIT
CFG="$MP/EFI/OC/config.plist"
[ -f "$CFG" ] || die "ESP 上找不到 $CFG"
CUR_ARGS="$(/usr/libexec/PlistBuddy -c "Print $KEY" "$CFG" 2>/dev/null)" || die "读不到 boot-args"
log "before config sha256=$(shasum -a 256 "$CFG" | awk '{print $1}') size=$(stat -f %z "$CFG")"
log "before boot-args: $CUR_ARGS"
if ! printf '%s\n' "$CUR_ARGS" | grep -q -- "$TOKEN"; then
  log "boot-args 不含 $TOKEN，无需修改。"
  exit 0
fi
cp -p "$CFG" "$ROLL/esp-config-with-flip256-$TS.plist"
NEW_ARGS="$(printf '%s' "$CUR_ARGS" | sed -E "s/(^| )-nvrmflip256( |$)/\\1/g; s/  +/ /g; s/^ //; s/ $//")"
/usr/libexec/PlistBuddy -c "Set $KEY $NEW_ARGS" "$CFG"
plutil -lint "$CFG" >/dev/null || die "plutil -lint 失败（备份 $ROLL/esp-config-with-flip256-$TS.plist）"
READ_ARGS="$(/usr/libexec/PlistBuddy -c "Print $KEY" "$CFG")"
[ "$READ_ARGS" = "$NEW_ARGS" ] || die "回读 boot-args 不一致（$READ_ARGS）"
sync
log "after config sha256=$(shasum -a 256 "$CFG" | awk '{print $1}') size=$(stat -f %z "$CFG")"
log "after boot-args: $READ_ARGS"
log "backup: $ROLL/esp-config-with-flip256-$TS.plist"
log "OK: -nvrmflip256 removed; reboot to return to copy path (test/old NVRM without the arg also uses copy path)."
