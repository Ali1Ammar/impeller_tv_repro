#!/usr/bin/env bash
# Collect Impeller repro logs from TCL G10 (PowerVR BXE-4-32) for Flutter issue.
# Usage: ./collect_impeller_logs.sh
set -uo pipefail

DEV="${DEV:-10.223.233.198:5555}"
PKG="${PKG:-iq.almanasa.android}"          # adjust if flavor changes applicationId
OUT="impeller-report-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
echo "Device=$DEV  Package=$PKG  Out=$OUT"

echo "== 1. device props =="
adb -s "$DEV" shell getprop > "$OUT/getprop.txt"

echo "== 2. GPU / EGL / SurfaceFlinger =="
adb -s "$DEV" shell dumpsys SurfaceFlinger > "$OUT/surfaceflinger.txt" 2>&1
adb -s "$DEV" shell dumpsys gpu           > "$OUT/dumpsys_gpu.txt"     2>&1

echo "== 3. clear logcat =="
adb -s "$DEV" logcat -c

echo "== 4. START app manually now with IMPELLER ON, reproduce the bug, then press ENTER =="
echo "   Run from another terminal:"
echo "   flutter run --release --flavor tvProd -d $DEV --enable-impeller"
echo "   (or force GLES to capture fallback bug: add --dart-define, or set manifest EnableImpeller=true)"
read -r _

echo "== 5. dump logcat (flutter + impeller + gpu tags) =="
adb -s "$DEV" logcat -d > "$OUT/logcat_full.txt"
adb -s "$DEV" logcat -d | grep -iE "impeller|flutter|vulkan|gl_|egl|powervr|img|skia|libEGL|Adreno|surface|native_window|ANR|FATAL|tombstone" > "$OUT/logcat_filtered.txt"

echo "== 6. tombstones / native crashes (if any) =="
adb -s "$DEV" shell "ls -t /data/tombstones/ 2>/dev/null | head" > "$OUT/tombstones_list.txt" 2>&1
adb -s "$DEV" bugreport "$OUT/bugreport.zip" 2>/dev/null || echo "bugreport skipped (needs perms)"

echo "DONE -> $OUT"
