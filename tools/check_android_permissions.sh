#!/usr/bin/env bash
# Fails if the APK requests INTERNET or any permission not in the allowlist.
# Usage: tools/check_android_permissions.sh path/to/app.apk
set -euo pipefail
APK="$1"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
AAPT2="$(ls -d "$SDK"/build-tools/*/ | sort -V | tail -1)aapt2"
[[ -x "$AAPT2" ]] || { echo "aapt2 not found under $SDK/build-tools" >&2; exit 2; }

echo "Merged manifest of $APK:"
"$AAPT2" dump xmltree --file AndroidManifest.xml "$APK" > /tmp/katoont-manifest.txt
grep -E 'uses-permission|android:name' /tmp/katoont-manifest.txt | head -50 || true

mapfile -t PERMS < <("$AAPT2" dump permissions "$APK" | sed -n "s/.*uses-permission: name='\([^']*\)'.*/\1/p" | sort -u)
mapfile -t ALLOWED < <(grep -vE '^\s*(#|$)' "$ROOT/tools/android_permissions_allowlist.txt" || true)

fail=0
for p in "${PERMS[@]}"; do
  [[ -z "$p" ]] && continue
  if [[ "$p" == "android.permission.INTERNET" ]]; then
    echo "FAIL: APK requests android.permission.INTERNET (forbidden, KAT-003 s13)"; fail=1; continue
  fi
  if ! printf '%s\n' "${ALLOWED[@]}" | grep -qxF "$p"; then
    # Godot always declares its own signature-protected permission; it grants no capability.
    if [[ "$p" == *".DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION" ]]; then
      echo "ok (app-private): $p"; continue
    fi
    echo "FAIL: permission not in allowlist: $p"; fail=1
  else
    echo "ok (allowlisted): $p"
  fi
done
echo "Permissions requested: ${#PERMS[@]}"
exit $fail
