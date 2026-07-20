# Impeller repro capture — 2026-07-20 17:14

Automated run of `run_repro.sh` (Impeller ON) against the live TCL G10.

## Run outcome
| Step | Result |
|---|---|
| Build release APK (Impeller ON) | ✅ `app-release.apk` (43.8 MB) |
| Install on device | ✅ Success |
| Launch `com.example.impeller_tv_repro/.MainActivity` | ✅ RESUMED |
| Auto D-pad navigation | ✅ 55 events over 30 s (down/right/up/left cycle) |
| Screen recording | ❌ `Encoder failed (err=-38)` — hw encoder unavailable on G10 |
| logcat / diagnostics | ✅ collected |
| FATAL / ANR / tombstone / GL errors | none — release build is quiet |

## Confirmed facts
- **GPU**: Imagination PowerVR B-Series **BXE-4-32**, OpenGL ES 3.2, driver `23.2@6491706`
- **Device**: TCL G10, fingerprint `TCL/G10_4K_GB_NF_32BIT/G10:12/STT2.230203.001/AS10:user/release-keys`
- **OS/ABI**: Android 12 (API 31), **armeabi-v7a (32-bit)**, no 64-bit abilist
- **Backend**: Impeller **OpenGL ES** (Vulkan denylisted on PowerVR per flutter/flutter#162033)
- **EGL stale-frame-relevant extensions present**: `EGL_KHR_partial_update`, `EGL_EXT_buffer_age`, `EGL_ANDROID_front_buffer_auto_refresh` — consistent with partial-update / buffer-age damage-region ghosting hypothesis in FLUTTER_ISSUE.md.

## Notes
- The defect is **purely visual** (stale/ghosted frames not cleared). It does not
  emit any log line, so `logcat_full.txt`/`logcat_filtered.txt` show no error —
  this is expected and itself confirms "no crash, visual only."
- On-device motion capture is impossible: `screenrecord` fails with `err=-38`
  (no hw encoder) and `screencap` returns a cached buffer. Visual proof is the
  phone-camera-captured `../repro-capture/ghosting_proof.png`.

## Files
- `run.log` — full stdout of the capture run
- `getprop.txt`, `surfaceflinger.txt`, `dumpsys_gpu.txt` — device/GPU state
- `logcat_full.txt`, `logcat_filtered.txt` — logs during navigation
- `flutter_build.txt`, `flutter_doctor.txt` — build + environment
