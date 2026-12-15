#!/bin/bash
# EXP-11 single-user evidence capture (read-only on the macOS system).
# Boot in single-user mode (-s in boot-args, single variable vs V-exp08),
# then at the root shell run:
#   sh /Volumes/1401/NullMoth/exp11-collect.sh
# If the USB stick is not mounted yet, first:
#   diskutil list            (find the FAT32 volume labelled 1401)
#   mkdir -p /Volumes/1401
#   mount -t msdos /dev/diskXsY /Volumes/1401
#   sh /Volumes/1401/NullMoth/exp11-collect.sh
# Output goes to the screen AND to exp11-result.log next to this script
# (fallback: /tmp/exp11-result.log, retrievable later via Recovery from
#  "/Volumes/MacOS - 数据/private/tmp/exp11-result.log").
# Purpose: capture what the kernel/NVRM does AFTER "final mappings"
# while NullMoth kexts are loaded (single-user still loads them).

PATH=/usr/bin:/bin:/usr/sbin:/sbin
HERE=$(cd "$(dirname "$0")" && pwd)

USB=""
if [ -d "$HERE/NullMoth" ] || [ -f "$HERE/nullmoth-installed.sha256" ]; then USB="$HERE"; fi
if [ -z "$USB" ] && [ -d /Volumes/1401/NullMoth ]; then USB=/Volumes/1401; fi
if [ -z "$USB" ]; then
  parts=$(diskutil list external physical 2>/dev/null | sed -n 's/.*\(disk[0-9][0-9]*s[0-9][0-9]*\)[[:space:]]*$/\1/p')
  for p in $parts; do
    lbl=$(diskutil info "$p" 2>/dev/null | sed -n 's/^ *Volume Name: *//p')
    if [ "$lbl" = "1401" ]; then
      diskutil mount "$p" >/dev/null 2>&1
      mp=$(diskutil info "$p" 2>/dev/null | sed -n 's/^ *Mount Point: *//p')
      if [ -n "$mp" ] && [ -d "$mp/NullMoth" ]; then USB="$mp"; break; fi
      mkdir -p /Volumes/1401 2>/dev/null
      mount -t msdos "/dev/$p" /Volumes/1401 2>/dev/null
      if [ -d /Volumes/1401/NullMoth ]; then USB=/Volumes/1401; break; fi
    fi
  done
fi

main() {
  echo "EXP-11 single-user evidence capture"
  echo "Run at: $(date)"
  echo "USB mount: ${USB:-none}"
  echo "Hostname: $(hostname 2>/dev/null)"
  uname -a
  sw_vers 2>/dev/null
  echo ""

  echo "===== boot-args / SIP ====="
  nvram boot-args 2>/dev/null
  csrutil status 2>&1 | head -20
  echo ""

  echo "===== NullMoth NVRAM variables ====="
  nvram -p 2>/dev/null | grep -a -i nullmoth || echo "(none)"
  echo ""

  echo "===== NullMoth version records ====="
  for f in driver-version added-boot-args; do
    echo "--- $f"
    cat "/Library/NullMoth/$f" 2>/dev/null || echo "(missing)"
  done
  echo "--- bootguard.log (tail 30)"
  tail -30 /Library/NullMoth/bootguard.log 2>/dev/null || echo "(missing)"
  echo ""

  echo "===== Loaded NullMoth kexts (kextstat) ====="
  kextstat 2>/dev/null | grep -i -E 'nullmoth|nvrm|nvaccel|nvfb' || echo "(none matched)"
  echo ""

  echo "===== debug sysctls with nv ====="
  sysctl -a 2>/dev/null | grep -i -E 'nvrm|nvaccel|nvfb' | head -40
  echo "(end)"
  echo ""

  echo "===== dmesg: NVRM / GSP / framebuffer lines (tail 150) ====="
  dmesg 2>/dev/null | grep -i -E 'nvrm|nvaccel|nvfb|gsp' | tail -150
  echo "(end of NVRM-filtered dmesg)"
  echo ""

  echo "===== dmesg: last 50 lines overall ====="
  dmesg 2>/dev/null | tail -50
  echo ""

  echo "===== unified log: kernel NVRM/GSP, last 15 minutes (tail 150) ====="
  echo "(this can take a minute or two; best effort)"
  log show --last 15m --predicate 'process == "kernel" AND (eventMessage CONTAINS[c] "NVRM" OR eventMessage CONTAINS[c] "GSP" OR eventMessage CONTAINS[c] "NVAccel" OR eventMessage CONTAINS[c] "IOFB")' --style compact 2>/dev/null | tail -150
  echo "(end of unified log)"
  echo ""

  echo "===== IOKit: NVRMFB/NVAccel presence ====="
  ioreg -l -w0 -p IOService 2>/dev/null | grep -i -E 'NVRMFB|NVAccel|IOFB|IODisplay' | head -60
  echo "(end)"
  echo ""

  echo "===== DiagnosticReports (newest 15) ====="
  ls -lt /Library/Logs/DiagnosticReports 2>/dev/null | head -16
  echo ""

  echo "===== done ====="
  echo "Type 'reboot' to restart, then choose Windows in OpenCore. Do not boot macOS normally."
}

if [ -n "$USB" ] && ( : >>"$USB/NullMoth/exp11-result.log" ) 2>/dev/null; then
  LOG="$USB/NullMoth/exp11-result.log"
  echo "Output is also being saved to: $LOG"
  main 2>&1 | tee "$LOG"
elif ( : >>/tmp/exp11-result.log ) 2>/dev/null; then
  echo "NOTE: USB not mounted/writable; saving to /tmp/exp11-result.log instead."
  echo "Retrieve later via Recovery: cp \"/Volumes/MacOS - 数据/private/tmp/exp11-result.log\" /Volumes/1401/NullMoth/"
  main 2>&1 | tee /tmp/exp11-result.log
else
  echo "NOTE: no writable log location; output on screen only."
  main 2>&1
fi
echo ""
echo "Collection finished. If the screen shows this line, type: reboot"
