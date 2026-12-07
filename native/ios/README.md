# iOS native plugins

Swift plugins (with an Objective-C++ bridge where Godot needs one) for what only iOS can do: Core Haptics, AVAssetWriter export, the exclude-from-backup flag, system settings (Reduce Motion, sound) and accessibility gaps. No networking code, ever (CI scans this folder).

| Plugin | Status |
| --- | --- |
| `KaToonTStorage` | Source written in PR-04 (exclude-from-backup set and verify). **Not yet built into the app or run on a device**: the plugin build and Godot glue arrive with the plugin infrastructure in PR-06. Until then `BackupExclusion` reports "unavailable". |
| Haptics, encoder, settings | PR-06, PR-09 |
