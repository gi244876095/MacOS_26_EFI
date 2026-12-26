#!/bin/bash
# Enable the experimental boot-arg for the flip256 test driver on the internal ESP.
# Safety: verifies ESP identity + current config hash, backs up config, only appends -nvrmflip256,
# plutil -lint + readback check, unmounts ESP. Reversible with flip256-disable-bootarg.sh.
# Usage: sudo bash "/Users/will/Applications/NullMoth ARM/build/flip256-test/enable-flip256-bootarg.sh"
set -euo pipefail
ESP_DISK="/dev/disk0s1"
MOUNT_FALLBACK="/Volumes/ESP-NullMoth"
ROLL="/Users/will/Applications/NullMoth ARM/build/flip256-test"
EXPECT_HASH="67d4d77b2f0a34ff26767dfb61cd96020a734153a4bcd06a620c7c4bd8ffa50f"
KEY=":NVRAM:Add:7C436110-AB2A-4BBB-A880-FE41995C9F82:boot-args"
TOKEN="-nvrmflip256"
TS="$(date +%Y%m%d-%H%M%S)"
LOG="$ROLL/enable-bootarg-$TS.log"

die() { printf 'ERROR: %s\n' "$*" | tee -a "$LOG" >&2; exit 1; }
log() { printf '%s\n' "$*" | tee -a "$LOG"; }

[ "$(id -u)" -eq 0 ] || die "请用 sudo 运行：sudo bash \"$0\""
mkdir -p "$ROLL"; umask 022; : > "$LOG"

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
CUR_HASH="$(shasum -a 256 "$CFG" | awk '{print $1}')"
CUR_ARGS="$(/usr/libexec/PlistBuddy -c "Print $KEY" "$CFG" 2>/dev/null)" || die "读不到 boot-args"
log "before config sha256=$CUR_HASH size=$(stat -f %z "$CFG")"
log "before boot-args: $CUR_ARGS"

if printf '%s\n' "$CUR_ARGS" | grep -q -- "$TOKEN"; then
  log "boot-args 已包含 $TOKEN，无需重复修改。"
  exit 0
fi
[ "$CUR_HASH" = "$EXPECT_HASH" ] || die "ESP config 哈希不是预期的 $EXPECT_HASH（实际 $CUR_HASH），中止，未改动"
cp -p "$CFG" "$ROLL/esp-config-before-flip256-$TS.plist"
NEW_ARGS="$CUR_ARGS $TOKEN"
/usr/libexec/PlistBuddy -c "Set $KEY $NEW_ARGS" "$CFG"
plutil -lint "$CFG" >/dev/null || die "plutil -lint 失败，中止（原备份在 $ROLL/esp-config-before-flip256-$TS.plist）"
READ_ARGS="$(/usr/libexec/PlistBuddy -c "Print $KEY" "$CFG")"
[ "$READ_ARGS" = "$NEW_ARGS" ] || die "回读 boot-args 不一致（$READ_ARGS），中止"
sync
NEW_HASH="$(shasum -a 256 "$CFG" | awk '{print $1}')"
log "after config sha256=$NEW_HASH size=$(stat -f %z "$CFG")"
log "after boot-args: $READ_ARGS"
log "config backup: $ROLL/esp-config-before-flip256-$TS.plist"
log "OK: -nvrmflip256 added to ESP boot-args; reboot to load the test NVRM and enable flip from boot."
