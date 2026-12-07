# Android native plugins

Kotlin plugins for what only Android can do: VibrationEffect haptics, MediaCodec and MediaMuxer export, system settings and accessibility gaps. The merged release manifest must never contain the INTERNET permission; CI checks this (`tools/check_android_permissions.sh`).

| Plugin | Status |
| --- | --- |
| `storage` | Backup exclusion is a manifest setting (`android:allowBackup="false"`, set through the export preset in PR-04) plus app-private storage, so no code is needed for the exclusion itself. The Godot plugin that reports it arrives with the plugin infrastructure in PR-06. |
| Haptics, encoder, settings | PR-06, PR-09 |
