#!/usr/bin/env bash
# Capture Impeller ghosting bug on TCL G10 (PowerVR BXE-4-32) for a Flutter issue.
# Branch note: Impeller is ENABLED on this branch, so the bug reproduces directly.
# Usage:  ./capture_impeller_bug.sh
set -uo pipefail

DEV="${DEV:-10.223.233.198:5555}"          # TCL G10 (override: DEV=xxx ./capture...)
PKG="${PKG:-iq.almanasa.tvandroid}"        # TV flavor applicationId
OUT="impeller-report-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"

echo "Device : $DEV"
echo "Package: $PKG"
echo "Out    : $OUT"
adb -s "$DEV" get-state >/dev/null 2>&1 || { echo "!! device $DEV not connected. adb devices:"; adb devices; exit 1; }

echo
echo "== 1/6 device props + GPU =="
adb -s "$DEV" shell getprop                     > "$OUT/getprop.txt"
adb -s "$DEV" shell dumpsys SurfaceFlinger      > "$OUT/surfaceflinger.txt" 2>&1
adb -s "$DEV" shell dumpsys gpu                 > "$OUT/dumpsys_gpu.txt"     2>&1
grep -iE "GLES:|EGL implementation|Vulkan" "$OUT/surfaceflinger.txt" | head

echo
echo "== 2/6 clearing logcat =="
adb -s "$DEV" logcat -c

echo
echo "== 3/6 starting screen recording (max 180s) =="
adb -s "$DEV" shell screenrecord --bit-rate 8000000 --time-limit 180 /sdcard/impeller_bug.mp4 &
REC_PID=$!
sleep 1

echo
echo "======================================================================"
echo " NOW: launch the app on the TV and REPRODUCE the bug:"
echo "   - navigate down through horizontal carousels with the remote"
echo "   - move between sections; open Live TV"
echo "   - trigger the ghosting / stale-frame / shaking"
echo
echo " Launch from another terminal (release build, Impeller ON by default):"
echo "   flutter run --release --flavor tvProd -d $DEV"
echo "   (or just open the already-installed app with the remote)"
echo
echo " >>> When you have reproduced it, press ENTER here to stop capture <<<"
echo "======================================================================"
read -r _

echo
echo "== 4/6 stopping screen recording =="
adb -s "$DEV" shell "pkill -INT screenrecord" 2>/dev/null
kill "$REC_PID" 2>/dev/null
sleep 3   # let the mp4 finalize
adb -s "$DEV" pull /sdcard/impeller_bug.mp4 "$OUT/impeller_bug.mp4" 2>/dev/null && \
  adb -s "$DEV" shell rm /sdcard/impeller_bug.mp4 2>/dev/null

echo
echo "== 5/6 dumping logcat =="
adb -s "$DEV" logcat -d > "$OUT/logcat_full.txt"
grep -iE "impeller|flutter|vulkan|gl_|egl|powervr|img|skia|libEGL|surface|native_window|ANR|FATAL|tombstone|backend" \
  "$OUT/logcat_full.txt" > "$OUT/logcat_filtered.txt"
echo "-- Impeller backend lines --"
grep -iE "impeller|backend|vulkan|gles|opengl" "$OUT/logcat_filtered.txt" | head

echo
echo "== 6/6 flutter doctor =="
flutter doctor -v > "$OUT/flutter_doctor.txt" 2>&1 || echo "(flutter not on PATH; run 'flutter doctor -v' manually)"

echo
echo "DONE. Artifacts in: $OUT/"
ls -la "$OUT"
echo
echo "Most important for the issue: impeller_bug.mp4  (the visual bug)."
echo "logcat may be thin — this is a visual bug, not a crash."
