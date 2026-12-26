#!/bin/bash
# NullMoth Wi-Fi 驱动升级（方案 B）：官方 ForbiddenItlwm 0.8.0-alpha.2 + BTLEAdvFixup 0.9.15
# 只替换内置硬盘 ESP（disk0s1）里的两个 kext；不改 config.plist，不动 EFI/Microsoft。
# 用法：sudo bash "/Users/will/Applications/NullMoth ARM/build/wifi-0.8.0-alpha.2/stage/deploy-esp.sh"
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
[ -d "$STAGE/new/Kexts/ForbiddenItlwm.kext" ] || die "找不到暂存的新 kext：$STAGE/new/Kexts"
[ -d "$STAGE/new/Kexts/BTLEAdvFixup.kext" ] || die "找不到暂存的新 BTLEAdvFixup.kext"

# 0) 先校验本地暂存文件本身
[ "$(hash_of "$STAGE/new/Kexts/ForbiddenItlwm.kext/Contents/MacOS/ForbiddenItlwm")" = "$NEW_FORBIDDEN" ] || die "暂存 ForbiddenItlwm 哈希不符，中止"
[ "$(hash_of "$STAGE/new/Kexts/BTLEAdvFixup.kext/Contents/MacOS/BTLEAdvFixup")" = "$NEW_BTLE" ] || die "暂存 BTLEAdvFixup 哈希不符，中止"

# 1) 确认目标确实是内置硬盘 200MB EFI 分区
diskutil info -plist "$ESP_DISK" >/dev/null 2>&1 || die "找不到 $ESP_DISK"
NAME="$(diskutil info -plist "$ESP_DISK" | plutil -extract VolumeName raw - 2>/dev/null || true)"
SIZE="$(diskutil info -plist "$ESP_DISK" | plutil -extract TotalSize raw - 2>/dev/null || true)"
[ "$NAME" = "$EXPECT_NAME" ] || die "$ESP_DISK 卷标是 '$NAME'，不是 '$EXPECT_NAME'，中止"
[ "$SIZE" = "$EXPECT_SIZE" ] || die "$ESP_DISK 大小是 $SIZE，不是 $EXPECT_SIZE，中止"

# 2) 挂载（如已挂载则复用）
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

[ -d "$MP/EFI/OC/Kexts/ForbiddenItlwm.kext" ] || die "ESP 上找不到 $MP/EFI/OC/Kexts/ForbiddenItlwm.kext"
[ -d "$MP/EFI/OC/Kexts/BTLEAdvFixup.kext" ] || die "ESP 上找不到 $MP/EFI/OC/Kexts/BTLEAdvFixup.kext"
[ -f "$MP/EFI/OC/config.plist" ] || die "ESP 上找不到 $MP/EFI/OC/config.plist"

# 3) 校验 ESP 当前版本正是已知的旧版（0.7.0-beta.4 + 0.9.13），不是就别动
CUR_FORBIDDEN="$(hash_of "$MP/EFI/OC/Kexts/ForbiddenItlwm.kext/Contents/MacOS/ForbiddenItlwm")"
CUR_BTLE="$(hash_of "$MP/EFI/OC/Kexts/BTLEAdvFixup.kext/Contents/MacOS/BTLEAdvFixup")"
if [ "$CUR_FORBIDDEN" = "$NEW_FORBIDDEN" ] && [ "$CUR_BTLE" = "$NEW_BTLE" ]; then
  log "ESP 已是新版（ForbiddenItlwm 0.8.0-alpha.2 + BTLEAdvFixup 0.9.15），无需重复安装。"
  exit 0
fi
[ "$CUR_FORBIDDEN" = "$OLD_FORBIDDEN" ] || die "ESP ForbiddenItlwm 不是预期的 0.7.0-beta.4（实际 $CUR_FORBIDDEN），中止，未改动任何文件"
[ "$CUR_BTLE" = "$OLD_BTLE" ] || die "ESP BTLEAdvFixup 不是预期的 0.9.13（实际 $CUR_BTLE），中止，未改动任何文件"

# 4) 先做本地备份（在改 ESP 之前）
TS="$(date +%Y%m%d-%H%M%S)"
BACKUP="$STAGE/backup-$TS"
mkdir -p "$BACKUP/Kexts"
COPYFILE_DISABLE=1 cp -R "$MP/EFI/OC/Kexts/ForbiddenItlwm.kext" "$BACKUP/Kexts/"
COPYFILE_DISABLE=1 cp -R "$MP/EFI/OC/Kexts/BTLEAdvFixup.kext" "$BACKUP/Kexts/"
cp "$MP/EFI/OC/config.plist" "$BACKUP/config.plist"
CFG_BEFORE="$(hash_of "$MP/EFI/OC/config.plist")"
{
  echo "$CUR_FORBIDDEN  $MP/EFI/OC/Kexts/ForbiddenItlwm.kext/Contents/MacOS/ForbiddenItlwm"
  echo "$CUR_BTLE  $MP/EFI/OC/Kexts/BTLEAdvFixup.kext/Contents/MacOS/BTLEAdvFixup"
  echo "$CFG_BEFORE  $MP/EFI/OC/config.plist"
} > "$BACKUP/SHA256SUMS.txt"
log "已备份 ESP 旧 kext 到: $BACKUP"

# 确认剩余空间足够（FAT32 临时多放一份新 kext）
AVAIL_KB="$(df -k "$MP" | awk 'NR==2 {print $4}')"
[ "${AVAIL_KB:-0}" -gt 60000 ] || die "ESP 剩余空间 ${AVAIL_KB}KB 不足 60MB，中止"

K="$MP/EFI/OC/Kexts"
for name in ForbiddenItlwm BTLEAdvFixup; do
  rm -rf "$K/$name.kext.new" "$K/$name.kext.old"
done

# 5) 先复制到 .new 并校验，全部成功后才切换
COPYFILE_DISABLE=1 cp -R "$STAGE/new/Kexts/ForbiddenItlwm.kext" "$K/ForbiddenItlwm.kext.new"
find "$K/ForbiddenItlwm.kext.new" -name '._*' -delete 2>/dev/null || true
COPYFILE_DISABLE=1 cp -R "$STAGE/new/Kexts/BTLEAdvFixup.kext" "$K/BTLEAdvFixup.kext.new"
find "$K/BTLEAdvFixup.kext.new" -name '._*' -delete 2>/dev/null || true
sync
if [ "$(hash_of "$K/ForbiddenItlwm.kext.new/Contents/MacOS/ForbiddenItlwm")" != "$NEW_FORBIDDEN" ]; then
  rm -rf "$K/ForbiddenItlwm.kext.new" "$K/BTLEAdvFixup.kext.new"
  die "复制到 ESP 后 ForbiddenItlwm 哈希不符，已清理 .new，未改旧 kext"
fi
if [ "$(hash_of "$K/BTLEAdvFixup.kext.new/Contents/MacOS/BTLEAdvFixup")" != "$NEW_BTLE" ]; then
  rm -rf "$K/ForbiddenItlwm.kext.new" "$K/BTLEAdvFixup.kext.new"
  die "复制到 ESP 后 BTLEAdvFixup 哈希不符，已清理 .new，未改旧 kext"
fi

# 6) 原子切换（保留 .old 直到最终校验通过）
mv "$K/ForbiddenItlwm.kext" "$K/ForbiddenItlwm.kext.old"
mv "$K/ForbiddenItlwm.kext.new" "$K/ForbiddenItlwm.kext"
mv "$K/BTLEAdvFixup.kext" "$K/BTLEAdvFixup.kext.old"
mv "$K/BTLEAdvFixup.kext.new" "$K/BTLEAdvFixup.kext"
sync
FINAL_FORBIDDEN="$(hash_of "$K/ForbiddenItlwm.kext/Contents/MacOS/ForbiddenItlwm")"
FINAL_BTLE="$(hash_of "$K/BTLEAdvFixup.kext/Contents/MacOS/BTLEAdvFixup")"
CFG_AFTER="$(hash_of "$MP/EFI/OC/config.plist")"
if [ "$FINAL_FORBIDDEN" != "$NEW_FORBIDDEN" ] || [ "$FINAL_BTLE" != "$NEW_BTLE" ] || [ "$CFG_AFTER" != "$CFG_BEFORE" ]; then
  echo "最终校验失败，自动回滚 ESP kext..." >&2
  rm -rf "$K/ForbiddenItlwm.kext" "$K/BTLEAdvFixup.kext"
  mv "$K/ForbiddenItlwm.kext.old" "$K/ForbiddenItlwm.kext"
  mv "$K/BTLEAdvFixup.kext.old" "$K/BTLEAdvFixup.kext"
  sync
  die "已回滚为旧版；请检查 ESP"
fi
rm -rf "$K/ForbiddenItlwm.kext.old" "$K/BTLEAdvFixup.kext.old"
sync

# 7) 记录部署清单
{
  echo "deployed_at=$TS"
  echo "esp=$ESP_DISK mount=$MP"
  echo "old_forbidden=$CUR_FORBIDDEN"
  echo "old_btle=$CUR_BTLE"
  echo "new_forbidden=$FINAL_FORBIDDEN"
  echo "new_btle=$FINAL_BTLE"
  echo "config_sha256=$CFG_AFTER"
  echo "backup=$BACKUP"
} | tee "$STAGE/deploy-result-$TS.txt"

log "完成：ESP 已换成 ForbiddenItlwm 0.8.0-alpha.2 + BTLEAdvFixup 0.9.15。config.plist 未改动。"
log "请重启，进系统后验证 Wi-Fi 是否自动连上、蓝牙是否正常。"
