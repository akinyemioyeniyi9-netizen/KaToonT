# Native code

One C++ GDExtension, `katoont_native`, built with godot-cpp (pinned in `tools/versions.env`) by `tools/build_native.sh`. It holds the only code that must run natively:

| Piece | iOS | Android |
| --- | --- | --- |
| `KaToonTMedia` movie encoder (H.264 and AAC in MP4) | AVAssetWriter (`backend_ios.mm`) | NDK MediaCodec and MediaMuxer (`backend_android.cpp`) |
| `KaToonTStorage` backup exclusion (ADR-007) | `NSURLIsExcludedFromBackupKey` | Always on: `android:allowBackup="false"` plus app-private storage, checked in CI |

On desktop and in CI the encoder is absent and the proof renders PNG frames and a WAV that CI muxes with ffmpeg. No networking APIs, ever: `tests/check_no_network.py` scans this folder. Haptics, accessibility and settings plugins arrive in PR-07 and PR-09.
