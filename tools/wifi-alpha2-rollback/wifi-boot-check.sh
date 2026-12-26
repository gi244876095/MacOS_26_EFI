#!/bin/bash
# NullMoth Wi-Fi 开机诊断脚本（只读，不会开关 Wi-Fi、不会重启、不需要 sudo）
# 用途：重启进 macOS 后运行，抓取驱动版本、固件启动计数、链路状态、开机前 180 秒 airportd/kernel 日志，
#      并确认 wifi-autofix 没有在运行，从而判断 ForbiddenItlwm 0.8.0-alpha.2 是否能在无脚本情况下开机自动连上 Wi-Fi。
#
# 用法：
#   bash "/Users/will/Applications/NullMoth ARM/build/wifi-0.8.0-alpha.2/wifi-boot-check.sh"
#   （或快捷方式：bash ~/Library/Scripts/wifi-boot-check.sh）
#
# 输出：/Users/will/Applications/NullMoth ARM/reports/wifi-boot-check/<时间戳>/
# 可用环境变量：
#   WIFI_EXPECT_BUILD   期望的 ioreg ItlwmAWDLInterfaceBuild（默认 forbidden-0.8.0-alpha.2）
#   WIFI_BOOT_CHECK_DIR 报告根目录（默认 /Users/will/Applications/NullMoth ARM/reports/wifi-boot-check）
#   WIFI_LOG_WINDOW_SEC 开机后日志窗口秒数（默认 180）
set -uo pipefail

EXPECT_BUILD="${WIFI_EXPECT_BUILD:-forbidden-0.8.0-alpha.2}"
REPORT_ROOT="${WIFI_BOOT_CHECK_DIR:-/Users/will/Applications/NullMoth ARM/reports/wifi-boot-check}"
LOG_WINDOW="${WIFI_LOG_WINDOW_SEC:-180}"

TS="$(date +%Y%m%d-%H%M%S)"
OUT="$REPORT_ROOT/$TS"
mkdir -p "$OUT"
SUMF="$OUT/summary.txt"
: > "$SUMF"

say() { printf '%s\n' "$*" | tee -a "$SUMF"; }
section() { say ""; say "== $* =="; }

BOOT_SEC="$(sysctl -n kern.boottime 2>/dev/null | awk '{print $4}' | tr -d ',')"
NOW_SEC="$(date +%s)"
if [ -z "${BOOT_SEC:-}" ]; then BOOT_SEC="$NOW_SEC"; fi
UPTIME_SEC=$((NOW_SEC - BOOT_SEC))
if [ "$UPTIME_SEC" -lt 0 ]; then UPTIME_SEC=0; fi
BOOT_STR="$(date -r "$BOOT_SEC" '+%Y-%m-%d %H:%M:%S')"
END_EPOCH=$((BOOT_SEC + LOG_WINDOW))
if [ "$NOW_SEC" -lt "$END_EPOCH" ]; then END_EPOCH="$NOW_SEC"; fi
END_STR="$(date -r "$END_EPOCH" '+%Y-%m-%d %H:%M:%S')"

say "=== NullMoth Wi-Fi 开机诊断 ==="
say "运行时间: $(date '+%Y-%m-%d %H:%M:%S %Z')"
say "本次启动: $BOOT_STR  (uptime ${UPTIME_SEC}s = $((UPTIME_SEC / 60))m$((UPTIME_SEC % 60))s)"
say "日志窗口: $BOOT_STR .. $END_STR (开机后 ${LOG_WINDOW}s 内)"
say "报告目录: $OUT"

# --- 基础信息 ---
{
  echo "date: $(date)"
  echo "boot_epoch: $BOOT_SEC ($BOOT_STR)"
  echo "uptime_sec: $UPTIME_SEC"
  sw_vers 2>&1
  uname -a 2>&1
  uptime 2>&1
} > "$OUT/basic.txt" 2>&1

# --- 已加载 kext ---
kmutil showloaded 2>/dev/null | grep -iE 'ForbiddenItlwm|BTLEAdvFixup|itlwm|Lilu|IntelBluetoothFirmware|BlueToolFixup|IntelBTPatcher' > "$OUT/kmutil-showloaded.txt" 2>&1 || true

# --- Wi-Fi 接口 ---
IFACE="$(networksetup -listallhardwareports 2>/dev/null | awk '/Hardware Port: Wi-Fi/{getline; print $2; exit}')"
if [ -z "${IFACE:-}" ]; then IFACE="en1"; fi

# --- ioreg 中的 Itlwm 属性 + LinkQuality ---
ioreg -l -w0 2>/dev/null | grep -E '"Itlwm|"LinkQuality"|ForbiddenItlwm' > "$OUT/ioreg-itlwm.txt" 2>&1 || true

rval() {
  grep -m1 "\"$1\" = " "$OUT/ioreg-itlwm.txt" 2>/dev/null \
    | sed -E 's/^.* = "?//; s/"?$//'
}

BUILD="$(rval ItlwmAWDLInterfaceBuild)"
BUILD_CHECK="$(rval ItlwmAWDLBuildCheck)"
START_RESULT="$(rval ItlwmStartResult)"
SCAN_STATS="$(rval ItlwmScanStats)"
SCAN_LAST="$(rval ItlwmScanLast)"
FW_FAILURES="$(rval ItlwmFirmwareStartFailures)"
FW_ERROR="$(rval ItlwmFirmwareStartError)"
WCL_LQ="$(rval ItlwmWCLLinkQuality)"

# --- 网络状态（只读命令，不切换任何开关） ---
{
  echo "--- networksetup -listallhardwareports"
  networksetup -listallhardwareports 2>&1
  echo "--- networksetup -getairportpower $IFACE"
  networksetup -getairportpower "$IFACE" 2>&1
  echo "--- networksetup -getairportnetwork $IFACE (已知在本驱动下可能误报 not associated，仅记录)"
  networksetup -getairportnetwork "$IFACE" 2>&1
} > "$OUT/networksetup.txt" 2>&1

ifconfig "$IFACE" > "$OUT/ifconfig.txt" 2>&1 || true
printf 'show State:/Network/Interface/%s/LinkQuality\n' "$IFACE" | scutil > "$OUT/scutil-linkquality.txt" 2>&1 || true
route -n get default > "$OUT/route.txt" 2>&1 || true

POWER="$(networksetup -getairportpower "$IFACE" 2>/dev/null | sed -E 's/^.*: //' | head -1)"
IFSTATUS="$(awk '/[[:space:]]status:/{print $2; exit}' "$OUT/ifconfig.txt" 2>/dev/null)"
LQ="$(awk -F' : ' '/LinkQuality :/{print $2; exit}' "$OUT/scutil-linkquality.txt" 2>/dev/null)"
IPV4="$(ipconfig getifaddr "$IFACE" 2>/dev/null || true)"
GW="$(awk '/gateway:/{print $2; exit}' "$OUT/route.txt" 2>/dev/null)"
PING_OK=0
if [ -n "${GW:-}" ]; then
  ping -c 3 -W 2000 "$GW" > "$OUT/ping-gateway.txt" 2>&1 || true
else
  echo "no default gateway found" > "$OUT/ping-gateway.txt"
fi
if grep -q ' 0.0% packet loss' "$OUT/ping-gateway.txt" 2>/dev/null; then PING_OK=1; fi

# --- 开机后 180 秒 airportd 日志 ---
AIR="$OUT/airportd-first${LOG_WINDOW}s.log"
/usr/bin/log show --start "$BOOT_STR" --end "$END_STR" --style compact --predicate 'process == "airportd"' > "$AIR" 2>&1 || true
if [ "$(wc -l < "$AIR" 2>/dev/null | tr -d ' ')" -lt 5 ]; then
  /usr/bin/log show --last 10m --style compact --predicate 'process == "airportd"' > "$AIR" 2>&1 || true
fi
grep -nE 'driver not available|Auto-join COMPLETED|Auto-join METRIC|AUTO-JOIN: Scan FAILED|Apple80211Scan Failed|Failed auto-join scan request|Successfully associated|Received link change event|linkDown|linkUp|Found AirPort interface|_initInterface:.*en1|APPLE80211_IOC_SCAN_REQ|Assoc:' "$AIR" > "$OUT/airportd-key-events.log" 2>/dev/null || true

AIR_LINES="$(wc -l < "$AIR" 2>/dev/null | tr -d ' ')"
DRV_NA="$(grep -c 'driver not available' "$AIR" 2>/dev/null || true)"
AJ_ERR="$(grep -E 'Auto-join COMPLETED.*error=\([0-9]' "$AIR" 2>/dev/null | wc -l | tr -d ' ')"
AJ_OK="$(grep -cE 'Auto-join COMPLETED.*result=1' "$AIR" 2>/dev/null || true)"
ASSOC_OK="$(grep -c 'Successfully associated' "$AIR" 2>/dev/null || true)"
FOUND_IF="$(grep -c 'Found AirPort interface' "$AIR" 2>/dev/null || true)"
ASSOC_LINE="$(grep -m1 'Successfully associated' "$AIR" 2>/dev/null || true)"

# --- 开机后 180 秒 kernel 关键日志（原始 gzip 留档） ---
KRAW="$OUT/kernel-first${LOG_WINDOW}s.log"
/usr/bin/log show --start "$BOOT_STR" --end "$END_STR" --style compact --predicate 'process == "kernel"' > "$KRAW" 2>&1 || true
grep -iE 'itlwm|forbidden|iwx|firmware|APPLE80211_IOC_SCAN_REQ|Apple80211Scan|driver.*not available|could not initialize hardware|hardware-init-failed|hardware-start' "$KRAW" > "$OUT/kernel-key-events.log" 2>/dev/null || true
gzip -c "$KRAW" > "$OUT/kernel-first${LOG_WINDOW}s.log.gz" 2>/dev/null || true
rm -f "$KRAW"

# --- wifi-autofix 启动脚本状态 ---
LA="$HOME/Library/LaunchAgents"
{
  echo "--- ls -la $LA"
  ls -la "$LA" 2>&1
  echo "--- launchctl list | grep -iE 'will|wifi-autofix'"
  launchctl list 2>/dev/null | grep -iE 'will|wifi-autofix' || true
  echo "--- launchctl print gui/$(id -u)/com.will.wifi-autofix"
  launchctl print "gui/$(id -u)/com.will.wifi-autofix" 2>&1 | head -20
  echo "--- pgrep -fl wifi-autofix"
  pgrep -fl 'wifi-autofix' 2>/dev/null || true
} > "$OUT/launchagents.txt" 2>&1

ACTIVE_PLIST=0
[ -f "$LA/com.will.wifi-autofix.plist" ] && ACTIVE_PLIST=1
DISABLED_PLIST=0
[ -f "$LA/com.will.wifi-autofix.plist.disabled" ] && DISABLED_PLIST=1
LOADED=0
if launchctl print "gui/$(id -u)/com.will.wifi-autofix" >/dev/null 2>&1; then LOADED=1; fi
PROC_N="$(pgrep -f 'wifi-autofix' 2>/dev/null | wc -l | tr -d ' ')"
EVIDENCE_ACTIVE=0
[ -f "$LA/com.will.wifi-evidence.plist" ] && EVIDENCE_ACTIVE=1

# --- 汇总 ---
section "驱动与固件（ioreg / kmutil）"
say "ForbiddenItlwm loaded: $(grep -m1 'com\.retropineaple\.ForbiddenItlwm' "$OUT/kmutil-showloaded.txt" 2>/dev/null || echo '<未找到>')"
say "BTLEAdvFixup loaded:    $(grep -m1 'com\.retropineaple\.BTLEAdvFixup' "$OUT/kmutil-showloaded.txt" 2>/dev/null || echo '<未找到>')"
say "ItlwmAWDLInterfaceBuild: ${BUILD:-<缺失>}"
say "ItlwmAWDLBuildCheck:     ${BUILD_CHECK:-<缺失>}"
say "ItlwmStartResult:        ${START_RESULT:-<缺失>}"
say "ItlwmFirmwareStartFailures: ${FW_FAILURES:-<无记录(表示未失败)>}"
say "ItlwmFirmwareStartError:    ${FW_ERROR:-<无记录(表示未失败)>}"
say "ItlwmScanStats: ${SCAN_STATS:-<缺失>}"
say "ItlwmScanLast:  ${SCAN_LAST:-<缺失>}"

section "Wi-Fi 链路（${IFACE}）"
say "Airport power: ${POWER:-<未知>}"
say "ifconfig status: ${IFSTATUS:-<未知>}"
say "scutil LinkQuality: ${LQ:-<未知>}   (ioreg ItlwmWCLLinkQuality=${WCL_LQ:-<缺失>})"
say "IPv4: ${IPV4:-<无>}"
say "默认网关: ${GW:-<无>}"
say "网关 ping: $(grep -E 'packets transmitted|packet loss' "$OUT/ping-gateway.txt" 2>/dev/null | tr '\n' ' ' | sed 's/  */ /g')"

section "开机后 ${LOG_WINDOW}s 日志摘要（airportd）"
say "airportd 行数: ${AIR_LINES:-0}"
say "'driver not available' 次数: ${DRV_NA:-0}"
say "Auto-join COMPLETED 非零错误行数: ${AJ_ERR:-0}"
say "Auto-join COMPLETED result=1 行数: ${AJ_OK:-0}"
say "Found AirPort interface 次数: ${FOUND_IF:-0}"
say "Successfully associated 次数: ${ASSOC_OK:-0}"
say "首次关联: ${ASSOC_LINE:-<无>}"
say "关键日志: $OUT/airportd-key-events.log"
say "kernel 关键日志: $OUT/kernel-key-events.log (原始压缩: kernel-first${LOG_WINDOW}s.log.gz)"

section "启动脚本状态"
say "com.will.wifi-autofix active plist: $ACTIVE_PLIST (0=无，已禁用)"
say "com.will.wifi-autofix disabled 备份存在: $DISABLED_PLIST"
say "com.will.wifi-autofix launchctl loaded: $LOADED (0=未加载)"
say "wifi-autofix 进程数: ${PROC_N:-0}"
say "com.will.wifi-evidence active plist: $EVIDENCE_ACTIVE (0=无，已禁用)"

# --- 判定 ---
PASS_N=0
FAIL_N=0
check() {
  # $1=名称 $2=PASS|FAIL $3=详情
  if [ "$2" = PASS ]; then
    PASS_N=$((PASS_N + 1))
    say "  [PASS] $1${3:+ — $3}"
  else
    FAIL_N=$((FAIL_N + 1))
    say "  [FAIL] $1${3:+ — $3}"
  fi
}

section "判定"

if [ "$BUILD" = "$EXPECT_BUILD" ]; then
  check "驱动版本" PASS "ItlwmAWDLInterfaceBuild=$BUILD"
else
  check "驱动版本" FAIL "实际=${BUILD:-<缺失>} 期望=${EXPECT_BUILD}（是否还没重启？）"
fi

if grep -q 'com\.retropineaple\.ForbiddenItlwm (0\.8\.0)' "$OUT/kmutil-showloaded.txt" 2>/dev/null \
   && grep -q 'com\.retropineaple\.BTLEAdvFixup (0\.9\.15)' "$OUT/kmutil-showloaded.txt" 2>/dev/null; then
  check "已加载 ForbiddenItlwm 0.8.0 + BTLEAdvFixup 0.9.15" PASS
else
  check "已加载 ForbiddenItlwm 0.8.0 + BTLEAdvFixup 0.9.15" FAIL "$(tr '\n' '|' < "$OUT/kmutil-showloaded.txt" 2>/dev/null)"
fi

if [ "$START_RESULT" = "started" ]; then
  check "ItlwmStartResult=started" PASS
else
  check "ItlwmStartResult=started" FAIL "实际=${START_RESULT:-<缺失>}"
fi

if [ -z "$FW_FAILURES" ] || [ "$FW_FAILURES" = "0" ]; then
  check "无固件启动失败记录" PASS "ItlwmFirmwareStartFailures=${FW_FAILURES:-<无>} ItlwmFirmwareStartError=${FW_ERROR:-<无>}"
else
  check "无固件启动失败记录" FAIL "ItlwmFirmwareStartFailures=$FW_FAILURES ItlwmFirmwareStartError=${FW_ERROR:-<无>}"
fi

SCAN_REQ="$(printf '%s\n' "$SCAN_STATS" | sed -nE 's/.*req=([0-9]+).*/\1/p')"
SCAN_OK="$(printf '%s\n' "$SCAN_STATS" | sed -nE 's/.* ok=([0-9]+).*/\1/p')"
if [ -n "${SCAN_OK:-}" ] && [ "${SCAN_OK:-0}" -gt 0 ] && [ "${SCAN_REQ:-0}" -gt 0 ]; then
  check "扫描正常完成" PASS "req=${SCAN_REQ} ok=${SCAN_OK}"
else
  check "扫描正常完成" FAIL "ItlwmScanStats=${SCAN_STATS:-<缺失>}"
fi

if [ "$POWER" = "On" ] && [ "$IFSTATUS" = "active" ] && [ -n "${IPV4:-}" ] \
   && case "${LQ:-}" in ''|*[!0-9-]*) false ;; *) [ "$LQ" -gt 0 ] ;; esac; then
  check "Wi-Fi 已连接" PASS "power=$POWER status=$IFSTATUS LinkQuality=$LQ IPv4=$IPV4"
else
  check "Wi-Fi 已连接" FAIL "power=${POWER:-?} status=${IFSTATUS:-?} LinkQuality=${LQ:-?} IPv4=${IPV4:-<无>}"
fi

if [ "$PING_OK" -eq 1 ]; then
  check "网关连通" PASS "ping $GW 0% loss"
else
  check "网关连通" FAIL "gateway=${GW:-<无>} $(tail -1 "$OUT/ping-gateway.txt" 2>/dev/null)"
fi

if [ "${DRV_NA:-0}" -eq 0 ] && [ "${AJ_ERR:-0}" -eq 0 ] && [ "${ASSOC_OK:-0}" -ge 1 ]; then
  check "airportd 开机日志无 driver not available / 已关联" PASS "not_available=0 autojoin_err=0 associated=$ASSOC_OK"
else
  check "airportd 开机日志无 driver not available / 已关联" FAIL "not_available=${DRV_NA:-0} autojoin_err=${AJ_ERR:-0} associated=${ASSOC_OK:-0}"
fi

if [ "$LOADED" -eq 0 ] && [ "$ACTIVE_PLIST" -eq 0 ] && [ "${PROC_N:-0}" -eq 0 ]; then
  check "wifi-autofix 启动脚本未运行" PASS "loaded=0 active_plist=0 processes=0"
else
  check "wifi-autofix 启动脚本未运行" FAIL "loaded=$LOADED active_plist=$ACTIVE_PLIST processes=${PROC_N:-0}"
fi

say ""
if [ "$FAIL_N" -eq 0 ]; then
  say "RESULT: PASS — 无脚本状态下开机 Wi-Fi 自动启动并连接成功"
  say "通过 $PASS_N 项，失败 0 项"
  exit 0
else
  say "RESULT: CHECK — 有 $FAIL_N 项未通过（通过 $PASS_N 项），请查看上方详情与 $OUT 下日志"
  exit 2
fi
