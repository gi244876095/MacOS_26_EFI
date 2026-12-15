#!/bin/bash
# EXP-11 safe-mode log harvest (read-only on the system).
# Boot macOS in safe mode (-x), log in, open Terminal, then run:
#   sh /Volumes/1401/NullMoth/exp11-safemode-harvest.sh
# Safe mode does NOT load NullMoth kexts, so the fault cannot happen
# live here. This script instead reads the unified log store left by
# previous NORMAL boots (EXP-08 etc.) looking for what NVRM/GSP did
# after "final mappings", checks WindowServer/loginwindow errors from
# those boots, and completes the 71-file manifest verification
# (full userland + shasum exist in safe mode).
# Output: screen AND exp11-result.log on the USB stick.

PATH=/usr/bin:/bin:/usr/sbin:/sbin
HERE=$(cd "$(dirname "$0")" && pwd)

main() {
  echo "EXP-11 safe-mode harvest (reading previous NORMAL boots' logs)"
  echo "Run at: $(date)"
  echo "User: $(whoami 2>/dev/null)"
  sw_vers 2>/dev/null
  uptime 2>/dev/null
  echo ""

  echo "===== boot-args / SIP / NullMoth NVRAM ====="
  nvram boot-args 2>/dev/null
  csrutil status 2>&1 | head -12
  nvram -p 2>/dev/null | grep -a -i nullmoth || echo "(no nullmoth variables)"
  echo ""

  echo "===== driver version / bootguard tail ====="
  cat /Library/NullMoth/driver-version 2>/dev/null
  tail -20 /Library/NullMoth/bootguard.log 2>/dev/null || echo "(no bootguard.log)"
  echo ""

  echo "===== Previous boots: kernel NVRM/GSP messages (last 1 day, all levels) ====="
  echo "(scanning the log store; this can take a few minutes)"
  log show --info --debug --last 1d --predicate 'process == "kernel" AND (eventMessage CONTAINS[c] "NVRM" OR eventMessage CONTAINS[c] "GSP" OR eventMessage CONTAINS[c] "NVAccel" OR eventMessage CONTAINS[c] "nvfb" OR eventMessage CONTAINS[c] "IOFB" OR eventMessage CONTAINS[c] "IOFramebuffer")' --style compact 2>/dev/null | tail -250
  echo "(end of kernel NVRM/GSP harvest)"
  echo ""

  echo "===== Previous boots: WindowServer / loginwindow errors (last 1 day) ====="
  log show --last 1d --predicate 'process == "WindowServer" OR process == "loginwindow"' --style compact 2>/dev/null | grep -i -E 'metal|error|fail|assert|abort|nvmtl|display|framebuffer' | tail -120
  echo "(end of WindowServer/loginwindow harvest)"
  echo ""

  echo "===== DiagnosticReports (newest 15) ====="
  ls -lt /Library/Logs/DiagnosticReports 2>/dev/null | head -16
  for f in /Library/Logs/DiagnosticReports/WindowServer*.ips; do
    [ -f "$f" ] || continue
    echo "--- newest WindowServer report: $f"
    head -40 "$f"
    break
  done
  echo ""

  echo "===== Full 71-file manifest verification (shasum) ====="
  DATA=""
  for cand in "/System/Volumes/Data" "/Volumes/MacOS - 数据" "/Volumes/MacOS - Data"; do
    if [ -d "$cand/Library/NullMoth" ]; then DATA="$cand"; break; fi
  done
  MAN="$HERE/nullmoth-installed.sha256"
  if [ -n "$DATA" ] && [ -f "$MAN" ] && command -v shasum >/dev/null 2>&1; then
    OUT=$(mktemp /tmp/exp11.XXXXXX 2>/dev/null || echo /tmp/exp11.out)
    ( cd "$DATA" && shasum -a 256 -c "$MAN" ) >"$OUT" 2>&1
    OK=$(grep -c ': OK$' "$OUT" 2>/dev/null); [ -n "$OK" ] || OK=0
    BAD=$(grep -c 'FAILED' "$OUT" 2>/dev/null); [ -n "$BAD" ] || BAD=0
    echo "Manifest result: $OK OK, $BAD FAILED (data=$DATA)"
    if [ "$BAD" != 0 ] || [ "$OK" = 0 ]; then
      echo "--- lines that are not OK:"
      grep -v ': OK$' "$OUT" | head -40
    fi
    rm -f "$OUT"
  else
    echo "skipped (data=${DATA:-none}, manifest=$([ -f "$MAN" ] && echo present || echo missing), shasum=$(command -v shasum 2>/dev/null || echo none))"
  fi
  echo ""

  echo "===== done ====="
  echo "Shut down to Windows from the Apple menu. Do not change settings in safe mode."
}

if [ "$(id -u 2>/dev/null)" != "0" ]; then
  echo "NOTE: running as $(whoami 2>/dev/null). log show reads fine as a normal user;"
  echo "if some sections come back empty, rerun with sudo."
fi

LOG="$HERE/exp11-result.log"
if ( : >>"$LOG" ) 2>/dev/null; then
  echo "Output is also being saved to: $LOG"
  main 2>&1 | tee "$LOG"
else
  echo "NOTE: USB folder not writable; saving to /tmp/exp11-result.log"
  main 2>&1 | tee /tmp/exp11-result.log
fi
echo ""
echo "Collection finished."
