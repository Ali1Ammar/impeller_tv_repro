# impeller_tv_repro

Minimal reproduction of **stale / ghosted frames under Impeller (OpenGL ES)** on
TCL Android TV with an **Imagination PowerVR B-Series BXE-4-32** GPU.

## Symptom
Navigating a TV-style grid (vertical list of horizontal carousels) with the
D-pad, previous frames are **not cleared** — old cards/rows stay ghosted above
the new UI, the upper rows appear to reappear, and the UI shakes. Disabling
Impeller (Skia) renders correctly.

## Affected device
| | |
|---|---|
| Model | TCL Smart TV **G10** (`G10_4K_GB_NF_32BIT`) |
| SoC | Realtek **RTD6748** |
| GPU | **Imagination PowerVR B-Series BXE-4-32**, OpenGL ES 3.2, driver `23.2@6491706` |
| OS | Android 12 (API 31) |
| ABI | **armeabi-v7a (32-bit)** |
| Backend | Impeller **OpenGL ES** (Vulkan denylisted on PowerVR per flutter/flutter#162033) |

## Reproduce (bug present)
```bash
flutter run --release -d <tv-device>
```
Then use the D-pad: move down through the collections and across the carousels.
Watch previous rows fail to clear / ghost.

## Confirm the fix
```bash
flutter run --release -d <tv-device> --no-enable-impeller
```
Rendering is clean and stable with Impeller off (Skia).

## Notes
- No assets, no network, no third-party packages — pure `flutter/material`.
- `flutter --version`: Flutter 3.44.2 stable, engine `77e2e94772`.
