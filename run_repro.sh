#!/usr/bin/env bash
# Non-interactive Impeller ghosting repro + diagnostic collector for the
# impeller_tv_repro app on a TCL G10 Android TV (PowerVR B-Series BXE-4-32).
#
# Fixes over capture_impeller_bug.sh / collect_impeller_logs.sh:
#   - targets the repro app id (com.example.impeller_tv_repro), not almanasa
#   - fully non-interactive: no `read` wait; D-pad navigation is driven via
#     `adb shell input keyevent`, so the bug is exercised automatically
#   - tolerates screenrecord failing (err=-38 on this device's hw encoder)
#   - builds+installs the release APK (Impeller ON) before capture
#   - writes a combined run.log plus per-artifact files under the report dir
#
# Usage:  ./run_repro.sh              (bug present, Impeller ON)
#         IMPELLER=off ./run_repro.sh (control run, Skia)
#         DEV=host:port ./run_repro.sh
set -uo pipefail

DEV="${DEV:-10.223.233.198:5555}"
PKG="${PKG:-com.example.impeller_tv_repro}"
ACT="${ACT:-.MainActivity}"
IMPELLER="${IMPELLER:-on}"           # on | off  (off => --no-enable-impeller control)
NAV_SECS="${NAV_SECS:-30}"           # seconds of auto D-pad navigation
OUT="impeller-report-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
LOG="$OUT/run.log"

# tee everything to run.log
exec > >(tee "$LOG") 2>&1

echo "Device  : $DEV"
echo "Package : $PKG"
echo "Impeller: $IMPELLER"
echo "Nav secs: $NAV_SECS"
echo "Out     : $OUT"
echo

adb -s "$DEV" get-state >/dev/null 2>&1 || {
  echo "!! device $DEV not connected. adb devices:"; adb devices; exit 1; }

echo "== 1/7 device props + GPU =="
adb -s "$DEV" shell getprop                > "$OUT/getprop.txt"
adb -s "$DEV" shell dumpsys SurfaceFlinger > "$OUT/surfaceflinger.txt" 2>&1
adb -s "$DEV" shell dumpsys gpu            > "$OUT/dumpsys_gpu.txt"     2>&1
grep -iE "GLES:|EGL implementation|Vulkan|PowerVR|Imagination" "$OUT/surfaceflinger.txt" | head || true

echo
echo "== 2/7 build release APK (Impeller $IMPELLER) =="
BUILD_ARGS=(build apk --release)
[ "$IMPELLER" = "off" ] && BUILD_ARGS+=(--no-enable-impeller)
if flutter "${BUILD_ARGS[@]}" > "$OUT/flutter_build.txt" 2>&1; then
  echo "build OK"
else
  echo "!! flutter build failed — see $OUT/flutter_build.txt (tail):"
  tail -20 "$OUT/flutter_build.txt"
fi

APK=$(ls -t build/app/outputs/flutter-apk/app-release.apk 2>/dev/null | head -1)
if [ -n "${APK:-}" ] && [ -f "$APK" ]; then
  echo "== 3/7 install $APK =="
  adb -s "$DEV" install -r "$APK" 2>&1 | tail -3
else
  echo "== 3/7 no fresh APK; will try to launch existing install =="
fi

echo
echo "== 4/7 clear logcat + launch app =="
adb -s "$DEV" logcat -c
adb -s "$DEV" shell am force-stop "$PKG" 2>/dev/null
adb -s "$DEV" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1 \
  || adb -s "$DEV" shell am start -n "$PKG/$ACT" 2>&1 | tail -2
sleep 6   # let the app settle

echo
echo "== 5/7 try screen recording (best-effort) =="
adb -s "$DEV" shell screenrecord --bit-rate 8000000 --time-limit "$NAV_SECS" /sdcard/impeller_bug.mp4 &
REC_PID=$!
sleep 1

echo
echo "== 6/7 auto-navigate D-pad for ${NAV_SECS}s to exercise the bug =="
END=$(( $(date +%s) + NAV_SECS ))
i=0
while [ "$(date +%s)" -lt "$END" ]; do
  case $(( i % 6 )) in
    0|1) KEY=DPAD_DOWN ;;
    2)   KEY=DPAD_RIGHT ;;
    3)   KEY=DPAD_RIGHT ;;
    4)   KEY=DPAD_UP ;;
    5)   KEY=DPAD_LEFT ;;
  esac
  adb -s "$DEV" shell input keyevent "KEYCODE_$KEY" >/dev/null 2>&1
  i=$((i+1))
  sleep 0.4
done
echo "sent $i D-pad events"

echo
echo "== stop recording + pull (if it worked) =="
adb -s "$DEV" shell "pkill -INT screenrecord" 2>/dev/null
wait "$REC_PID" 2>/dev/null
sleep 2
if adb -s "$DEV" shell "test -s /sdcard/impeller_bug.mp4" 2>/dev/null; then
  adb -s "$DEV" pull /sdcard/impeller_bug.mp4 "$OUT/impeller_bug.mp4" 2>&1 | tail -1
  adb -s "$DEV" shell rm /sdcard/impeller_bug.mp4 2>/dev/null
else
  echo "screenrecord produced no file (hw encoder err=-38 expected on G10) — visual bug is camera-captured; see repro-capture/ghosting_proof.png"
fi

echo
echo "== 7/7 dump logcat + flutter doctor =="
adb -s "$DEV" logcat -d > "$OUT/logcat_full.txt"
grep -iE "impeller|flutter|vulkan|gl_|egl|powervr|img|skia|libEGL|surface|native_window|ANR|FATAL|tombstone|backend" \
  "$OUT/logcat_full.txt" > "$OUT/logcat_filtered.txt" || true
echo "-- Impeller/backend lines --"
grep -iE "impeller|backend|vulkan|gles|opengl" "$OUT/logcat_filtered.txt" | head || true
flutter doctor -v > "$OUT/flutter_doctor.txt" 2>&1 || echo "(flutter doctor failed)"

echo
echo "DONE. Artifacts:"
ls -la "$OUT"
echo
echo "Note: this is a VISUAL bug — release logcat is quiet, no crash/error expected."
