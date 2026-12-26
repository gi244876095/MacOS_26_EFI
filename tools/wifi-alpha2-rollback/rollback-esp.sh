#!/bin/bash
# 回滚 ESP 里的 Wi-Fi 相关 kext 到 0.7.0-beta.4 + BTLEAdvFixup 0.9.13（方案 B 的官方回滚）
# 用法：sudo bash "/Users/will/Applications/NullMoth ARM/build/wifi-0.8.0-alpha.2/stage/rollback-esp.sh"
set -euo pipefail

ESP_DISK="${ESP_DISK:-/dev/disk0s1}"
STAGE="/Users/will/Applications/NullMoth ARM/build/wifi-0.8.0-alpha.2/stage"
MOUNT_FALLBACK="/Volumes/ESP-NullMoth"
EXPECT_NAME="NO NAME"
EXPECT_SIZE="209715200"

OLD_FORBIDDEN="5a39e88aa9ae14c3de60e950735dc83cbdd022126f02d603e3704252b9d21451"
OLD_BTLE="6b51add393c1bc7714af52ffc98890681d47f6b4ca28ff4ead7935b89cfd1a86"
NEW_FORBIDDEN="e3837702665406cc9725c483ee27e1833a8177cc61d9f948a28325bf744813f3"
NEW_BTLE="a0a3a495699a504fc020c64b1bcd7bb64bdb18a8f0261021d22ed26034b4dc2e"

log() { printf '%s\n' "$*"; }
die() { printf '错误: %s\n' "$*" >&2; exit 1; }
hash_of() { shasum -a 256 "$1" | awk '{print $1}'; }

[ "$(id -u)" -eq 0 ] || die "请用 sudo 运行：sudo bash \"$0\""
[ -d "$STAGE/rollback/Kexts/ForbiddenItlwm.kext" ] || die "找不到回滚 kext：$STAGE/rollback/Kexts"
[ -d "$STAGE/rollback/Kexts/BTLEAdvFixup.kext" ] || die "找不到回滚 BTLEAdvFixup.kext"
[ "$(hash_of "$STAGE/rollback/Kexts/ForbiddenItlwm.kext/Contents/MacOS/ForbiddenItlwm")" = "$OLD_FORBIDDEN" ] || die "回滚 ForbiddenItlwm 哈希不符，中止"
[ "$(hash_of "$STAGE/rollback/Kexts/BTLEAdvFixup.kext/Contents/MacOS/BTLEAdvFixup")" = "$OLD_BTLE" ] || die "回滚 BTLEAdvFixup 哈希不符，中止"

diskutil info -plist "$ESP_DISK" >/dev/null 2>&1 || die "找不到 $ESP_DISK"
NAME="$(diskutil info -plist "$ESP_DISK" | plutil -extract VolumeName raw - 2>/dev/null || true)"
SIZE="$(diskutil info -plist "$ESP_DISK" | plutil -extract TotalSize raw - 2>/dev/null || true)"
[ "$NAME" = "$EXPECT_NAME" ] || die "$ESP_DISK 卷标是 '$NAME'，不是 '$EXPECT_NAME'，中止"
[ "$SIZE" = "$EXPECT_SIZE" ] || die "$ESP_DISK 大小是 $SIZE，不是 $EXPECT_SIZE，中止"

MP="$(diskutil info -plist "$ESP_DISK" | plutil -extract MountPoint raw - 2>/dev/null || true)"
MOUNTED_BY_SCRIPT=0
if [ -z "$MP" ]; then
  MP="$MOUNT_FALLBACK"
  mkdir -p "$MP"
  diskutil mount -mountPoint "$MP" "$ESP_DISK" >/dev/null
  MOUNTED_BY_SCRIPT=1
fi
cleanup() {
  if [ "$MOUNTED_BY_SCRIPT" -eq 1 ]; then
    sync
    diskutil unmount "$MP" >/dev/null 2>&1 || diskutil unmount force "$MP" >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT

K="$MP/EFI/OC/Kexts"
[ -d "$K/ForbiddenItlwm.kext" ] || die "ESP 上找不到 $K/ForbiddenItlwm.kext"
[ -d "$K/BTLEAdvFixup.kext" ] || die "ESP 上找不到 $K/BTLEAdvFixup.kext"

CUR_FORBIDDEN="$(hash_of "$K/ForbiddenItlwm.kext/Contents/MacOS/ForbiddenItlwm")"
CUR_BTLE="$(hash_of "$K/BTLEAdvFixup.kext/Contents/MacOS/BTLEAdvFixup")"
if [ "$CUR_FORBIDDEN" = "$OLD_FORBIDDEN" ] && [ "$CUR_BTLE" = "$OLD_BTLE" ]; then
  log "ESP 已经是旧版（0.7.0-beta.4 + 0.9.13），无需回滚。"
  exit 0
fi
[ "$CUR_FORBIDDEN" = "$NEW_FORBIDDEN" ] || [ "$CUR_FORBIDDEN" = "$OLD_FORBIDDEN" ] || die "ESP ForbiddenItlwm 既不是新版也不是旧版（实际 $CUR_FORBIDDEN），中止"
[ "$CUR_BTLE" = "$NEW_BTLE" ] || [ "$CUR_BTLE" = "$OLD_BTLE" ] || die "ESP BTLEAdvFixup 既不是新版也不是旧版（实际 $CUR_BTLE），中止"

TS="$(date +%Y%m%d-%H%M%S)"
BACKUP="$STAGE/backup-rollback-$TS"
mkdir -p "$BACKUP/Kexts"
COPYFILE_DISABLE=1 cp -R "$K/ForbiddenItlwm.kext" "$BACKUP/Kexts/"
COPYFILE_DISABLE=1 cp -R "$K/BTLEAdvFixup.kext" "$BACKUP/Kexts/"
log "已备份回滚前的 ESP kext 到: $BACKUP"

AVAIL_KB="$(df -k "$MP" | awk 'NR==2 {print $4}')"
[ "${AVAIL_KB:-0}" -gt 60000 ] || die "ESP 剩余空间 ${AVAIL_KB}KB 不足 60MB，中止"

for name in ForbiddenItlwm BTLEAdvFixup; do
  rm -rf "$K/$name.kext.restore" "$K/$name.kext.old"
done
COPYFILE_DISABLE=1 cp -R "$STAGE/rollback/Kexts/ForbiddenItlwm.kext" "$K/ForbiddenItlwm.kext.restore"
find "$K/ForbiddenItlwm.kext.restore" -name '._*' -delete 2>/dev/null || true
COPYFILE_DISABLE=1 cp -R "$STAGE/rollback/Kexts/BTLEAdvFixup.kext" "$K/BTLEAdvFixup.kext.restore"
find "$K/BTLEAdvFixup.kext.restore" -name '._*' -delete 2>/dev/null || true
sync
if [ "$(hash_of "$K/ForbiddenItlwm.kext.restore/Contents/MacOS/ForbiddenItlwm")" != "$OLD_FORBIDDEN" ] || [ "$(hash_of "$K/BTLEAdvFixup.kext.restore/Contents/MacOS/BTLEAdvFixup")" != "$OLD_BTLE" ]; then
  rm -rf "$K/ForbiddenItlwm.kext.restore" "$K/BTLEAdvFixup.kext.restore"
  die "复制回滚 kext 后哈希不符，已清理 .restore，未改旧 kext"
fi

mv "$K/ForbiddenItlwm.kext" "$K/ForbiddenItlwm.kext.old"
mv "$K/ForbiddenItlwm.kext.restore" "$K/ForbiddenItlwm.kext"
mv "$K/BTLEAdvFixup.kext" "$K/BTLEAdvFixup.kext.old"
mv "$K/BTLEAdvFixup.kext.restore" "$K/BTLEAdvFixup.kext"
sync
FINAL_FORBIDDEN="$(hash_of "$K/ForbiddenItlwm.kext/Contents/MacOS/ForbiddenItlwm")"
FINAL_BTLE="$(hash_of "$K/BTLEAdvFixup.kext/Contents/MacOS/BTLEAdvFixup")"
if [ "$FINAL_FORBIDDEN" != "$OLD_FORBIDDEN" ] || [ "$FINAL_BTLE" != "$OLD_BTLE" ]; then
  echo "最终校验失败，恢复回滚前的 ESP kext..." >&2
  rm -rf "$K/ForbiddenItlwm.kext" "$K/BTLEAdvFixup.kext"
  mv "$K/ForbiddenItlwm.kext.old" "$K/ForbiddenItlwm.kext"
  mv "$K/BTLEAdvFixup.kext.old" "$K/BTLEAdvFixup.kext"
  sync
  die "已恢复回滚前状态；请检查 ESP"
fi
rm -rf "$K/ForbiddenItlwm.kext.old" "$K/BTLEAdvFixup.kext.old"
sync
log "完成：ESP 已回滚为 ForbiddenItlwm 0.7.0-beta.4 + BTLEAdvFixup 0.9.13。"
log "请重启，进系统后确认 Wi-Fi/蓝牙恢复。"
