# [Impeller][OpenGL ES] Stale/ghosted frames not cleared on TCL Android TV (PowerVR B-Series BXE-4-32, Realtek RTD6748, 32-bit)

## Steps to reproduce
1. Run a Flutter app with Impeller **enabled** (default) on a TCL G10 Android TV, remote navigation.
   `flutter run --release -d <device> --enable-impeller`
2. Navigate between pages with the D-pad remote.
3. Browse horizontal carousels; move down between sections/collections.
4. Watch the screen while navigating; also open Live TV playback.

## Expected results
Each frame fully replaces the previous one. Navigation smooth, no residual imagery. Matches behavior with Impeller disabled (Skia), which renders correctly.

## Actual results
Previous frames are **not cleared** — old UI stays floating/ghosted above the new UI. Some stale layers linger frozen, then disappear later; others persist.
- Navigating down through carousels, the upper collections **repeatedly reappear/redraw**, so the list appears to loop and it's hard to reach the target section.
- UI **visibly shakes / stutters** during navigation; animations choppy; navigation unstable between sections.
- **Live TV playback also affected.**

**Workaround:** `io.flutter.embedding.android.EnableImpeller=false` (Skia) fully fixes it — rendering becomes clean and stable.

## Device
- Model: TCL Smart TV **G10** (`G10_4K_GB_NF_32BIT`)
- SoC: **Realtek RTD6748**
- GPU: **Imagination PowerVR B-Series BXE-4-32**, OpenGL ES 3.2, driver `23.2@6491706`
- OS: Android 12 (API 31)
- ABI: **armeabi-v7a (32-bit)**
- Fingerprint: `TCL/G10_4K_GB_NF_32BIT/G10:12/STT2.230203.001/AS10:user/release-keys`
- EGL exposes `EGL_KHR_partial_update`, `EGL_EXT_buffer_age`, `EGL_ANDROID_front_buffer_auto_refresh` — relevant to stale-frame/clear behavior.
- Backend: Impeller **OpenGL ES** (Vulkan denylisted on PowerVR per #162033).

## Analysis / suspected cause
Ghosting = destination surface not fully cleared between frames on the GLES backend. Likely partial-update / buffer-age damage-region handling on PowerVR where the previous buffer content is reused but not invalidated. Consistent with the known PowerVR-GLES rendering-artifact family below. **BXE-4-32 is not yet listed** in any of them.

## Related
- #162033 [Impeller] Re-enable PowerVR GPU support (tracking)
- #179268 Gradients wrong after Vulkan→GLES fallback (PowerVR)
- #143573 PowerVR precision-mismatch corruption
- #161303 / #161304 PowerVR perf/render glitches

Requesting BXE-4-32 be added to the PowerVR tracking/denylist, and the stale-frame clear path on the GLES backend investigated.

## Environment
```
Flutter 3.44.2 • channel stable
Engine • revision 77e2e94772 (hash 04efd7c093d4e9281d5526ebcad6ecc60ba8badf)
```

## Minimal reproduction
Standalone project (pure `flutter/material`, no assets/network/packages):
<LINK TO GITHUB REPO — push the `impeller_tv_repro/` folder>

A TV grid = vertical list of horizontal carousels, D-pad focus with animated
scale + gradient cards. Navigating with the remote reproduces immediately.
```bash
flutter run --release -d <tv>                        # bug present (Impeller)
flutter run --release -d <tv> --no-enable-impeller   # renders correctly (Skia)
```

## Screenshot (captured on device)
Attached `ghosting_proof.png`: "Collection 3" row renders correctly, but a
**headerless orphan row is composited below it with its own focus highlight** —
a previous frame that was never cleared. Two focus borders on screen at once;
the section header jumps "Collection 3" → "Collection 6" (4 & 5 overdrawn). The
stale row stays frozen.

## flutter doctor -v
```
<PASTE `flutter doctor -v`>
```

## Note on capture
On this device `adb screenrecord` fails (`err=-38`, hw encoder unavailable) and
`adb screencap` returns a cached buffer, so on-device motion recording isn't
possible — a phone-camera video of the TV is attached for the motion/shake.

## Logs
Release build is quiet; no Impeller/GL errors logged — purely visual defect, not
a crash.
