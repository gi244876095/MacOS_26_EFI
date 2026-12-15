#!/bin/bash
# EXP-09 read-only audit for the NullMoth install.
#
# Run from macOS Recovery:
#   sh /Volumes/1401/NullMoth/exp09-audit.sh
# Optional argument: the mounted Data volume, e.g.
#   sh /Volumes/1401/NullMoth/exp09-audit.sh "/Volumes/MacOS - Data"
#
# The script only reads. It does not repair permissions or change NVRAM.

PATH=/usr/bin:/bin:/usr/sbin:/sbin
HERE=$(cd "$(dirname "$0")" && pwd)
DATA="${1:-}"

say() { printf '%s\n' "$*"; }
head1() { say ""; say "===== $* ====="; }

if [ -z "$DATA" ]; then
  devs=$(diskutil apfs list 2>/dev/null | sed -n 's/.*APFS Volume Disk (Role): *\(disk[0-9]*s[0-9]*\) (Data).*/\1/p')
  for dev in $devs; do
    mp=$(diskutil info "$dev" 2>/dev/null | sed -n 's/^ *Mount Point: *//p')
    if [ -z "$mp" ]; then
      diskutil mount "$dev" >/dev/null 2>&1
      mp=$(diskutil info "$dev" 2>/dev/null | sed -n 's/^ *Mount Point: *//p')
    fi
    case "$mp" in ''|/|/System/Volumes/*) continue;; esac
    if [ -d "$mp/private/var/db" ]; then DATA="$mp"; break; fi
  done
fi

if [ -z "$DATA" ] || [ ! -d "$DATA/private/var/db" ]; then
  say "STOP: macOS Data volume not found or not mounted."
  say "Open Disk Utility, unlock the macOS volume if FileVault is on, then run again."
  say "Or pass the mount point: sh \"$0\" \"/Volumes/MacOS - Data\""
  exit 1
fi

say "EXP-09 read-only audit"
say "Data volume: $DATA"
say "USB folder:  $HERE"
say "Nothing on the Mac is changed by this script."

head1 "macOS version"
SV="$DATA/System/Library/CoreServices/SystemVersion.plist"
if [ -f "$SV" ]; then
  plutil -p "$SV" 2>/dev/null | grep -E 'ProductVersion|ProductBuildVersion' || grep -A1 -E 'ProductVersion|ProductBuildVersion' "$SV"
fi

head1 "SIP and boot-args (current firmware NVRAM)"
csrutil status 2>&1 || true
say "csr-active-config: $(nvram csr-active-config 2>/dev/null | cut -f2- || echo '(unreadable)')"
BA=$(nvram boot-args 2>/dev/null | cut -f2-)
say "boot-args: $BA"
for a in nvfb=1 nvaccel=1 amfi_get_out_of_my_way=0x1 amfi=0x80 gfxrst=4; do
  case " $BA " in
    *" $a "*) say "  present: $a";;
    *) say "  MISSING: $a";;
  esac
done

head1 "NullMoth NVRAM state (guard / remove / ok / ws-loop)"
nvram -p 2>/dev/null | grep -a -i 'nullmoth' || say "(no nullmoth variables)"

head1 "NullMoth version and install logs"
for f in driver-version added-boot-args lastgood.log bootguard.log driver-restored; do
  p="$DATA/Library/NullMoth/$f"
  if [ -f "$p" ]; then
    say "--- $f"
    tail -80 "$p"
  else
    say "--- $f: missing"
  fi
done

head1 "NullMoth kexts in /Library/Extensions"
for k in NVRM NVAccel NVRMFB NVRMAGDC NMXAudio; do
  p="$DATA/Library/Extensions/$k.kext"
  if [ -d "$p" ]; then
    say "--- $k.kext: present"
    ls -ld "$p"
    if [ -x "$p/Contents/MacOS/$k" ]; then
      say "    binary: executable"
    else
      say "    binary: MISSING or not executable"
    fi
  else
    say "--- $k.kext: MISSING"
  fi
done

head1 "GPUBundles and WindowServer-visible allow list"
GB="$DATA/Library/GPUBundles"
ls -ld "$GB" "$GB/NVMTLDriver.bundle" "$GB/nvmtl" 2>&1 || true
if [ -f "$GB/nvmtl-allow.txt" ]; then
  ls -l "$GB/nvmtl-allow.txt"
  stat -f '  allow: %N  mode=%Sp  owner=%Su:%Sg' "$GB/nvmtl-allow.txt" 2>/dev/null || true
  say "allow-list lines: $(wc -l < "$GB/nvmtl-allow.txt" | tr -d ' ')"
  say "allow-list first lines:"
  head -5 "$GB/nvmtl-allow.txt"
else
  say "nvmtl-allow.txt: MISSING"
fi
for d in aircache spvcache; do
  p="$GB/nvmtl/$d"
  if [ -d "$p" ]; then
    say "--- $d"
    ls -ld "$p"
    ls -la "$p" | head -6
  else
    say "--- $d: missing (installer creates it)"
  fi
done
say "group/world writable under nvmtl (should be none):"
find "$GB/nvmtl" \( -perm -g+w -o -perm -o+w \) -print 2>/dev/null | head -20
say "Expected: nvmtl-allow.txt readable by _windowserver (usually 644 root:wheel);"
say "          aircache/spvcache owned by _windowserver:wheel and not group/world writable."

head1 "Kernel collection contents"
KC="$DATA/Library/KernelCollections/AuxiliaryKernelExtensions.kc"
if [ -f "$KC" ]; then
  ls -l "$KC"
  say "NullMoth identifiers found in the KC:"
  LC_ALL=C grep -a -o 'com\.nullmoth\.[A-Za-z0-9_.]*' "$KC" | sort -u
  say "NVPrimarySelector identifier:"
  LC_ALL=C grep -a -o 'org\.hackintosh\.experimental\.NVPrimarySelector' "$KC" | sort -u
  if command -v kmutil >/dev/null 2>&1; then
    say "kmutil inspect (NullMoth lines):"
    kmutil inspect -a x86_64 -A "$KC" 2>/dev/null | grep -i -E 'nullmoth|NVPrimary' | head -30 || true
  fi
else
  say "AuxiliaryKernelExtensions.kc: MISSING"
fi

head1 "Payload checksums (package SHA256SUMS + firmware pins)"
MAN="$HERE/nullmoth-installed.sha256"
if [ -f "$MAN" ]; then
  if command -v shasum >/dev/null 2>&1; then
    OUT=$(mktemp /tmp/exp09.XXXXXX 2>/dev/null || echo /tmp/exp09.out)
    ( cd "$DATA" && shasum -a 256 -c "$MAN" ) >"$OUT" 2>&1
    OK=$(grep -c ': OK$' "$OUT" 2>/dev/null); [ -n "$OK" ] || OK=0
    BAD=$(grep -c 'FAILED' "$OUT" 2>/dev/null); [ -n "$BAD" ] || BAD=0
    say "checksum result: $OK OK, $BAD FAILED"
    if [ "$OK" = 0 ] && [ "$BAD" = 0 ]; then
      say "NOTE: 0 OK and 0 FAILED usually means shasum produced no readable output here; raw output:"
      head -20 "$OUT"
    elif [ "$BAD" != 0 ]; then
      say "--- failures"
      grep -v ': OK$' "$OUT" | head -40
    fi
    rm -f "$OUT"
  else
    say "NOTE: shasum is not available in this Recovery environment; verifying firmware with openssl instead:"
    FWDIR="$DATA/Library/NullMoth/nvfw/nvidia/620.70.06"
    for f in gsp_tu10x.bin ucodes_tu10x.bin gsp_ga10x.bin ucodes_ga10x.bin; do
      if [ -f "$FWDIR/$f" ]; then openssl dgst -sha256 "$FWDIR/$f"; fi
    done
    say "Expected: gsp_tu10x=92af243e48c22325568ce24ef2edf5fa257b9bacc10a18fd38342cddeaf83fd8"
    say "          ucodes_tu10x=db482009e834e26e901bfdf1f3428d1ab54b59b645ea9b987d0f6f14f4567a4f"
    say "          gsp_ga10x=26a32926507e19e8c92911ed6a9b7981c9699c7a10bb78cc76b4f4abcbff84b6"
    say "          ucodes_ga10x=b8f3d94d33cc284da4e0b758f069271818694b2ce8b50769d6a14b46df5d3cbf"
  fi
else
  say "manifest missing: $MAN"
fi

head1 "Firmware files"
FW="$DATA/Library/NullMoth/nvfw/nvidia/620.70.06"
if [ -d "$FW" ]; then
  ls -l "$FW"
else
  say "$FW: MISSING"
fi

head1 "DiagnosticReports: WindowServer and panic reports"
DR="$DATA/Library/Logs/DiagnosticReports"
if [ -d "$DR" ]; then
  say "--- newest 20 reports"
  ls -lt "$DR" | head -21
  say "--- WindowServer reports (newest first)"
  found=0
  for f in "$DR"/WindowServer*.ips; do
    [ -f "$f" ] || continue
    found=1
    break
  done
  if [ "$found" = 1 ]; then
    ls -lt "$DR"/WindowServer*.ips | head -10
    for f in "$DR"/WindowServer*.ips; do
      [ -f "$f" ] || continue
      say "--- first 30 lines of newest WindowServer report: $f"
      head -30 "$f"
      break
    done
  else
    say "(none)"
  fi
  say "--- panic/kernel reports"
  ls -lt "$DR" 2>/dev/null | grep -i -E 'panic|kernel' | head -10 || say "(none)"
else
  say "DiagnosticReports folder missing"
fi

head1 "Done"
say ""
say "How to read this:"
say "- bootguard.log 'the desktop came up and stayed up (WindowServer PID for 45 s)' only means"
say "  the SAME WindowServer process stayed alive 45 s with no new WindowServer .ips report."
say "  It does NOT prove a visible desktop or login screen."
say "- bootguard.log 'WindowServer keeps dying' means a Metal plugin / WindowServer crash loop:"
say "  check nvmtl-allow.txt readability and aircache/spvcache ownership first."
say "- no bootguard success line and no crash-loop line can mean the boot never reached launchd."
say "- checksum '0 OK, 0 FAILED' means verification did not run here, not that files passed."
say "- checksum FAILED means reinstall the NullMoth payload from the USB."
say ""
say "Nothing was changed. Photograph or copy this output."
