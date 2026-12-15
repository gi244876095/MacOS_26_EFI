#!/bin/bash
# EXP-15 decisive BAR1-placement harvest (read-only).
# Boot macOS in safe mode (-x), log in, open Terminal, run:
#   sh /Volumes/1401/NullMoth/exp15-bar1-placement.sh
# EXP-13 was flooded by "nvAllocVram REFUSED" lines (one every ~2 s,
# tens of thousands). This pass filters them out BEFORE tail, so the
# NVRM "bar1:" placement branch lines of EVERY normal boot in the
# last day (including the EXP-14 boot with -nvrmsmallbar) survive.
# Output: screen AND exp15-result.log on the USB stick.

PATH=/usr/bin:/bin:/usr/sbin:/sbin
HERE=$(cd "$(dirname "$0")" && pwd)

main() {
  echo "EXP-15 BAR1 placement harvest (REFUSED lines filtered out)"
  echo "Run at: $(date)"
  sw_vers 2>/dev/null
  echo ""

  echo "Current boot-args (proves this harvest runs in safe mode):"
  nvram boot-args 2>/dev/null
  echo ""

  echo "===== kernel bar1 placement / aperture lines, REFUSED filtered ====="
  echo "(scanning last 1 day; can take a few minutes)"
  log show --info --debug --last 1d --predicate 'process == "kernel" AND (eventMessage CONTAINS[c] "bar1" OR eventMessage CONTAINS[c] "aperture" OR eventMessage CONTAINS[c] "starting the NVIDIA" OR eventMessage CONTAINS[c] "sized to" OR eventMessage CONTAINS[c] "will resize" OR eventMessage CONTAINS[c] "Resizable" OR eventMessage CONTAINS[c] "smallbar" OR eventMessage CONTAINS[c] "keepbar")' --style compact 2>/dev/null | grep -v -i -E 'nvAllocVram|REFUSED' | tail -400
  echo "(end of placement harvest)"
  echo ""

  echo "===== counts (for scale) ====="
  echo -n "nvAllocVram REFUSED lines in last 1d (default level): "
  log show --last 1d --predicate 'process == "kernel" AND eventMessage CONTAINS[c] "nvAllocVram"' --style compact 2>/dev/null | grep -c 'REFUSED' || echo 0
  echo ""

  echo "===== done ====="
  echo "Shut down to Windows from the Apple menu."
}

LOG="$HERE/exp15-result.log"
if ( : >>"$LOG" ) 2>/dev/null; then
  echo "Output is also being saved to: $LOG"
  main 2>&1 | tee "$LOG"
else
  echo "NOTE: USB folder not writable; saving to /tmp/exp15-result.log"
  main 2>&1 | tee /tmp/exp15-result.log
fi
echo ""
echo "Collection finished."
