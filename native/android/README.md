# Android native plugins

Kotlin plugins for what only Android can do: VibrationEffect haptics, MediaCodec and MediaMuxer export, no-backup storage, system settings and accessibility gaps. First plugins arrive in PR-04 (storage) and PR-06 (encoder). The merged release manifest must never contain the INTERNET permission; CI checks this from PR-02.
