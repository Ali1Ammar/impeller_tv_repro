## Title

[Impeller][Vulkan] Stale / ghosted frames not cleared on TCL Android TV (PowerVR B-Series BXE-4-32, Realtek RTD6748, 32-bit)

## Is there an existing issue for this?

- I searched existing issues (#162033, #179268, #143573, #161303, #161304) — this
  GPU (**PowerVR B-Series BXE-4-32**) on the **Vulkan** backend is not covered by
  any of them.

## Backend confirmation (this is Vulkan, not GLES)

On this device Impeller selects the **Vulkan** backend — Vulkan is *not*
denylisted for BXE-4-32 in this version. Confirmed in **both debug and release**
by attaching with `flutter run --verbose-system-logs`:

```
I/flutter: [IMPORTANT:flutter/shell/platform/android/android_context_vk_impeller.cc(62)] Using the Impeller rendering backend (Vulkan).
```

## Steps to reproduce

Minimal standalone reproduction: https://github.com/Ali1Ammar/impeller_tv_repro
(pure `flutter/material`, no assets, no network, no third-party packages).

1. Run the app with Impeller **enabled** (the default) on a TCL G10 Android TV:
   ```bash
   flutter run --release -d <tv-device>
   ```
2. Using the D-pad remote, move **down** through the vertical list of collections.
3. Move **left/right** across the horizontal carousels within a row.
4. Watch the screen while navigating (Live TV playback is affected too).

## Expected results

Each frame fully replaces the previous one — smooth navigation, no residual
imagery. This is exactly what happens with Impeller **disabled** (Skia):

```bash
flutter run --release -d <tv-device> --no-enable-impeller
```

Rendering is clean and stable.

## Actual results

Previous frames are **not cleared** — old UI stays ghosted/floating above the
new UI on the Impeller **Vulkan** backend:

- Navigating down, the upper collections **repeatedly reappear/redraw**, so the
  list looks like it loops and it's hard to reach the target section.
- A **headerless orphan row** is composited below the current row with its **own
  focus highlight** — two focus borders visible at once (see screenshot). The
  section header jumps e.g. "Collection 3" → "Collection 6" with 4 & 5 overdrawn.
- The stale layer stays frozen, then disappears later; the UI **visibly shakes /
  stutters**; animations are choppy.

**Workaround:** setting `io.flutter.embedding.android.EnableImpeller=false`
(Skia) fully fixes it — rendering becomes clean and stable.

## Screenshots / video

`ghosting_proof.png` — "Collection 3" renders correctly, but a headerless orphan
row from an uncleared previous frame is composited below it with its own focus
border.

> On-device motion capture is not possible on this hardware: `adb screenrecord`
> fails with `err=-38` (hw encoder unavailable) and `adb screencap` returns a
> cached/frozen buffer. A phone-camera video of the TV showing the motion/shake
> is attached separately.

## Suspected cause

Ghosting indicates the framebuffer is **not fully cleared between frames** on the
Vulkan backend for this GPU — consistent with a render-pass **`loadOp`** /
attachment-clear or swapchain damage-region issue on PowerVR B-Series, where the
previous frame's contents are preserved (`LOAD`) instead of cleared/`DONT_CARE`.
The EGL/Vulkan surface also emits repeated `D/FlutterRenderer: Width is zero. 0,0`
at startup (surface sizing), and an SELinux `avc: denied` on RenderThread reading
`vendor_factory_prop` — noted for completeness, not assumed causal.

Request: either **denylist Vulkan for PowerVR B-Series BXE-4-32** (fall back to
GLES/Skia like other PowerVR parts) or investigate the Vulkan render-pass clear /
damage-region path on this GPU.

## Related issues

- flutter/flutter#162033 — [Impeller] Re-enable PowerVR GPU support (tracking)
- flutter/flutter#179268 — Gradients wrong after Vulkan→GLES fallback (PowerVR)
- flutter/flutter#143573 — PowerVR precision-mismatch corruption
- flutter/flutter#161303 / #161304 — PowerVR perf / render glitches

## Affected device

| | |
|---|---|
| Model | TCL Smart TV **G10** (`G10_4K_GB_NF_32BIT`) |
| SoC | Realtek **RTD6748** |
| GPU | **Imagination PowerVR B-Series BXE-4-32**, OpenGL ES 3.2, driver `23.2@6491706` |
| OS | Android 12 (API 31) |
| ABI | **armeabi-v7a (32-bit)** (no 64-bit abilist) |
| Backend | Impeller **Vulkan** (confirmed via `android_context_vk_impeller.cc`) |
| Fingerprint | `TCL/G10_4K_GB_NF_32BIT/G10:12/STT2.230203.001/AS10:user/release-keys` |

## Logs

A `monkey`/`am`-launched build logs nothing useful; the backend line is only
visible when **attached**. Captured with `flutter run --verbose-system-logs`
(same output in debug and release):

```
I/FlutterActivityAndFragmentDelegate: ... (dart-profiling intent notice)
I/flutter: [IMPORTANT:flutter/shell/platform/android/android_context_vk_impeller.cc(62)] Using the Impeller rendering backend (Vulkan).
D/FlutterRenderer: Width is zero. 0,0
D/FlutterRenderer: Width is zero. 0,0
I/OpenGLRenderer: TFWD:First frame:com.example.impeller_tv_repro/.MainActivity, duration=1350ms; ...
```

No `E/flutter`, FATAL, ANR, or tombstone — the defect is purely visual, not a
crash.

## Flutter Doctor output

```
[✓] Flutter (Channel stable, 3.44.2, on macOS 26.5.2 25F84 darwin-arm64, locale en-IQ)
    • Flutter version 3.44.2 on channel stable at /opt/homebrew/share/flutter
    • Upstream repository https://github.com/flutter/flutter.git
    • Framework revision c9a6c48423 (2026-06-10), Engine revision 77e2e94772
    • Dart version 3.12.2
    • DevTools version 2.57.0

[✓] Android toolchain - develop for Android devices (Android SDK version 37.0.0)
    • Platform android-37.0, build-tools 37.0.0
    • Java version OpenJDK Runtime Environment (build 21.0.10)
    • All Android licenses accepted.

[✓] Xcode - develop for iOS and macOS (Xcode 26.2)
[✓] Chrome - develop for the web
[✓] Connected device (3 available)
    • Smart TV (mobile) • 10.223.233.198:5555 • android-arm • Android 12 (API 31)
[✓] Network resources

• No issues found!
```
