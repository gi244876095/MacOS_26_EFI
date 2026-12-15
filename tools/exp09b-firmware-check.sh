#!/bin/bash
# EXP-09b firmware hash check (read-only on the macOS volume).
# Run from macOS Recovery:
#   sh /Volumes/1401/NullMoth/exp09b-firmware-check.sh
# (Also works in a single-user boot of the installed system.)
#
# Auto-finds the macOS Data volume and verifies the four installed
# firmware files. Hash tool chain, first available wins:
#   shasum -> openssl -> python3 -> perl   (SHA-256 vs fw_fetch pins)
#   md5 / md5sum -> md5 tool               (MD5 pins from .run, measured on Windows)
#   cksum -> crc32                         (CRC-32 pins from .run, measured on Windows)
# Recovery was confirmed (2026-12-14 log) to have neither shasum nor
# openssl, hence the longer chain. With shasum or python3 it also
# runs the full 71-file manifest check.
# All output is shown on screen AND saved to:
#   exp09b-result.log  (next to this script, on the USB stick)

PATH=/usr/bin:/bin:/usr/sbin:/sbin
HERE=$(cd "$(dirname "$0")" && pwd)

main() {
  DATA=""

  for cand in "/System/Volumes/Data" "/Volumes/MacOS - 数据" "/Volumes/MacOS - Data"; do
    if [ -d "$cand/Library/NullMoth" ]; then DATA="$cand"; break; fi
  done

  if [ -z "$DATA" ]; then
    devs=$(diskutil apfs list 2>/dev/null | sed -n 's/.*APFS Volume Disk (Role): *\(disk[0-9]*s[0-9]*\) (Data).*/\1/p')
    for dev in $devs; do
      mp=$(diskutil info "$dev" 2>/dev/null | sed -n 's/^ *Mount Point: *//p')
      if [ -z "$mp" ]; then
        diskutil mount "$dev" >/dev/null 2>&1
        mp=$(diskutil info "$dev" 2>/dev/null | sed -n 's/^ *Mount Point: *//p')
      fi
      case "$mp" in ''|/|/System/Volumes/*) continue;; esac
      if [ -d "$mp/Library/NullMoth" ]; then DATA="$mp"; break; fi
    done
  fi

  if [ -z "$DATA" ]; then
    for d in /Volumes/*; do
      if [ -d "$d/Library/NullMoth" ]; then DATA="$d"; break; fi
    done
  fi

  echo "EXP-09b firmware hash check (read-only)"
  echo "Run at: $(date)"

  if [ -z "$DATA" ]; then
    echo "STOP: macOS Data volume not found. Volumes seen:"
    ls /Volumes
    echo "Unlock the macOS volume in Disk Utility if FileVault is on, then run again."
    return 1
  fi

  echo "Data volume: $DATA"
  echo "Tools probe:"
  for t in shasum openssl python3 perl md5 md5sum cksum; do
    p=$(command -v "$t" 2>/dev/null || echo "-")
    printf '  %s=%s\n' "$t" "$p"
  done

  TOOL=""; MODE=""
  if command -v shasum >/dev/null 2>&1; then TOOL=shasum; MODE=sha256
  elif command -v openssl >/dev/null 2>&1; then TOOL=openssl; MODE=sha256
  elif command -v python3 >/dev/null 2>&1; then TOOL=python3; MODE=sha256
  elif command -v md5 >/dev/null 2>&1; then TOOL=md5; MODE=md5
  elif command -v md5sum >/dev/null 2>&1; then TOOL=md5sum; MODE=md5
  elif command -v cksum >/dev/null 2>&1; then TOOL=cksum; MODE=crc32
  elif command -v perl >/dev/null 2>&1; then TOOL=perl; MODE=sha256
  fi
  echo "perl Digest::SHA probe: $(perl -MDigest::SHA=sha256_hex -e 'print sha256_hex(qq(test))' 2>&1 | head -c 99)"

  FW="$DATA/Library/NullMoth/nvfw/nvidia/620.70.06"
  echo "Firmware dir: $FW"

  if [ -z "$TOOL" ]; then
    echo "STOP: no hash tool found (tried shasum openssl python3 perl md5 md5sum cksum)."
    echo "Next step would be a single-user boot, where the full system userland exists."
    return 1
  fi
  echo "Verifying with: tool=$TOOL mode=$MODE"
  echo ""

  hash_of() {
    case "$TOOL" in
      shasum)  shasum -a 256 "$1" 2>/dev/null | cut -d' ' -f1 ;;
      openssl) openssl dgst -sha256 "$1" 2>/dev/null | awk '{print $NF}' ;;
      python3) python3 -c 'import hashlib,sys;print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$1" 2>/dev/null ;;
      perl)    perl -MDigest::SHA=sha256_hex -e 'local $/; open(F,"<",$ARGV[0]) or exit 1; print sha256_hex(<F>),"\n"' "$1" 2>/dev/null ;;
      md5)     md5 "$1" 2>/dev/null | awk '{print $NF}' ;;
      md5sum)  md5sum "$1" 2>/dev/null | awk '{print $1}' ;;
      cksum)   cksum "$1" 2>/dev/null | awk '{print $1}' ;;
    esac
  }

  PASS=0; TOTAL=0
  check_one() {
    TOTAL=$((TOTAL + 1))
    f="$FW/$1"
    if [ ! -f "$f" ]; then
      echo "MISSING  $1"
      return
    fi
    case "$MODE" in
      sha256) exp="$2" ;;
      md5)    exp="$3" ;;
      crc32)  exp="$4" ;;
    esac
    got=$(hash_of "$f")
    if [ -z "$got" ]; then
      echo "TOOL-FAILED $1 (tool=$TOOL produced no output; file itself not judged)"
      return
    fi
    if [ "$got" = "$exp" ]; then
      PASS=$((PASS + 1))
      echo "OK       $1"
    else
      echo "MISMATCH $1"
      echo "  got:      $got"
      echo "  expected: $exp"
    fi
  }

  # args: name  sha256-pin  md5-pin  crc32-pin(decimal)
  check_one gsp_tu10x.bin    92af243e48c22325568ce24ef2edf5fa257b9bacc10a18fd38342cddeaf83fd8 6bb3edb94f35d2b7a399dbf4a6b0002a 2486360735
  check_one ucodes_tu10x.bin db482009e834e26e901bfdf1f3428d1ab54b59b645ea9b987d0f6f14f4567a4f 27a311ced3c75eb8593f8356a505b054 2342900132
  check_one gsp_ga10x.bin    26a32926507e19e8c92911ed6a9b7981c9699c7a10bb78cc76b4f4abcbff84b6 a4515470235519780a97830608f519bc 4119441487
  check_one ucodes_ga10x.bin b8f3d94d33cc284da4e0b758f069271818694b2ce8b50769d6a14b46df5d3cbf 3a3085732d57b65fd3be8777d0fb43a6 2363143574

  echo ""
  echo "Firmware result: $PASS / $TOTAL match the pins (mode=$MODE)"

  MAN="$HERE/nullmoth-installed.sha256"
  if [ "$TOOL" = shasum ] && [ -f "$MAN" ]; then
    echo ""
    echo "Full manifest check (71 files, shasum)..."
    OUT=$(mktemp /tmp/exp09b.XXXXXX 2>/dev/null || echo /tmp/exp09b.out)
    ( cd "$DATA" && shasum -a 256 -c "$MAN" ) >"$OUT" 2>&1
    OK=$(grep -c ': OK$' "$OUT" 2>/dev/null); [ -n "$OK" ] || OK=0
    BAD=$(grep -c 'FAILED' "$OUT" 2>/dev/null); [ -n "$BAD" ] || BAD=0
    echo "Manifest result: $OK OK, $BAD FAILED"
    if [ "$BAD" != 0 ] || [ "$OK" = 0 ]; then
      echo "--- lines that are not OK:"
      grep -v ': OK$' "$OUT" | head -40
    fi
    rm -f "$OUT"
  elif [ "$TOOL" = python3 ] && [ -f "$MAN" ]; then
    echo ""
    echo "Full manifest check (71 files, python3)..."
    python3 - "$DATA" "$MAN" <<'PYEOF'
import hashlib, os, sys
data, man = sys.argv[1], sys.argv[2]
ok = 0
bad = []
for line in open(man, encoding="ascii"):
    line = line.rstrip("\n")
    if not line.strip():
        continue
    h, p = line.split("  ", 1)
    fp = os.path.join(data, p)
    try:
        d = hashlib.sha256(open(fp, "rb").read()).hexdigest()
    except Exception:
        bad.append("MISSING " + p)
        continue
    if d == h:
        ok += 1
    else:
        bad.append("MISMATCH " + p)
print("Manifest result: %d OK, %d FAILED" % (ok, len(bad)))
for l in bad[:40]:
    print(l)
PYEOF
  else
    echo "(full manifest check skipped: needs shasum or python3)"
  fi

  echo ""
  echo "Done. Nothing on the macOS volume was changed."
  return 0
}

LOG="$HERE/exp09b-result.log"
if ( : >>"$LOG" ) 2>/dev/null; then
  echo "Output is also being saved to: $LOG"
  main 2>&1 | tee "$LOG"
else
  echo "NOTE: USB folder is not writable here; output will be screen-only."
  main 2>&1
fi
