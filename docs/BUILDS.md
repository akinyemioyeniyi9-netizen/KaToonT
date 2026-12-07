# Builds and installing test builds

Every pull request and every push to `main` runs CI (`.github/workflows/ci.yml`) on free GitHub-hosted runners. Nothing in CI is signed with a real key, and no secret is used.

| Job | Runner | What it does | Artefact |
| --- | --- | --- | --- |
| Privacy and licence guards | ubuntu-24.04 | Gitleaks secret scan of the full history, guard-script unit tests, no-networking-API source scan, SPDX inventory with the shipped-licence allowlist | `spdx-inventory` |
| GdUnit4 tests | ubuntu-24.04 | Headless Godot unit tests in `app/tests` | `gdunit4-report` |
| Android APK | ubuntu-24.04 | Exports a debug APK signed with a throwaway key made in the job, then fails if the APK requests `INTERNET` or any permission not in `tools/android_permissions_allowlist.txt` | `KaToonT-android-debug-apk` |
| iOS unsigned IPA | macos-15 | Exports the Xcode project, builds it with code signing off, packs an unsigned IPA | `KaToonT-ios-unsigned-ipa` |

Superseded runs on the same branch are cancelled automatically. Artefacts are kept for 14 days.

## Installing on Android

1. Open the CI run for the commit (Actions tab), download `KaToonT-android-debug-apk`, unzip it.
2. Copy the APK to the phone, open it, and allow installs from that source when asked.

## Installing on iPhone or iPad (AltStore, free Apple ID)

One-time setup on a Windows PC or Mac on the same Wi-Fi: install AltServer from altstore.io (on Windows also iTunes and iCloud from Apple's website, not the Microsoft Store), then install AltStore on the device through AltServer.

1. Download `KaToonT-ios-unsigned-ipa` from the CI run and unzip it.
2. Send the `.ipa` to the device (AirDrop, Files or iCloud Drive), open AltStore, My Apps, `+`, and pick it. AltStore signs it with your Apple ID.
3. Free Apple IDs: the app must be refreshed in AltStore within 7 days, and at most 3 sideloaded apps can be active.

The bundle ID is fixed at `com.katoont.app` so the free account does not use up new app IDs.
