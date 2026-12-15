#!/bin/bash
# EXP-13 targeted BAR1-placement harvest (read-only).
# Uses the SAME safe-mode (-x) boot as EXP-11; config unchanged, no Reset.
# Log in, open Terminal, run:
#   sh /Volumes/1401/NullMoth/exp13-bar1-harvest.sh
# EXP-11's harvest was flooded by thousands of repeated
# "nvAllocVram REFUSED (BAR1 budget spent)" lines, hiding the EARLY
# bar1 placement lines of the EXP-08 boot. This script fishes only
# those early lines out of the last day of unified log, to decide
# between the driver knobs -nvrmsmallbar and -nvrmkeepbar1 (EXP-14).
# Output: screen AND exp13-result.log on the USB stick.

PATH=/usr/bin:/bin:/usr/sbin:/sbin
HERE=$(cd "$(dirname "$0")" && pwd)

main() {
  echo "EXP-13 BAR1 placement harvest (previous normal boots, last 1 day)"
  echo "Run at: $(date)"
  sw_vers 2>/dev/null
  echo ""

  echo "===== kernel bar1 / aperture / takeover lines ====="
  echo "(scanning; a few minutes is normal)"
  log show --info --debug --last 1d --predicate 'process == "kernel" AND (eventMessage CONTAINS[c] "bar1" OR eventMessage CONTAINS[c] "aperture" OR eventMessage CONTAINS[c] "starting the NVIDIA" OR eventMessage CONTAINS[c] "CONSOLE APERTURE" OR eventMessage CONTAINS "nvrm-bar1")' --style compact 2>/dev/null | tail -300
  echo "(end bar1 harvest)"
  echo ""

  echo "===== NVRMFB allocation-refusal summary (counts) ====="
  echo "Got it from the same store; counts only, no flood:"
  log show --last 1d --predicate 'process == "kernel" AND eventMessage CONTAINS[c] "nvAllocVram"' --style compact 2>/dev/null | grep -c 'REFUSED' || echo "(none)"
  echo "(^ total REFUSED lines in last 1 day)"
  echo ""

  echo "===== done ====="
  echo "Shut down to Windows from the Apple menu."
}

LOG="$HERE/exp13-result.log"
if ( : >>"$LOG" ) 2>/dev/null; then
  echo "Output is also being saved to: $LOG"
  main 2>&1 | tee "$LOG"
else
  echo "NOTE: USB folder not writable; saving to /tmp/exp13-result.log"
  main 2>&1 | tee /tmp/exp13-result.log
fi
echo ""
echo "Collection finished."
