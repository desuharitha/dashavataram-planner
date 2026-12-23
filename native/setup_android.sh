#!/usr/bin/env bash
# Creates the Android project and applies this app's settings to it.
set -euo pipefail
[ -d android ] || flutter create --platforms=android --org com.dashavataram --project-name dashavataram_planner .
M=android/app/src/main/AndroidManifest.xml
if ! grep -q RECORD_AUDIO "$M"; then
  # Internet: fonts on first run. Microphone: voice notes.
  sed -i 's#<application#<uses-permission android:name="android.permission.INTERNET"/>\n    <uses-permission android:name="android.permission.RECORD_AUDIO"/>\n    <application#' "$M"
  sed -i 's#android:label="[^"]*"#android:label="Dashavataram"#' "$M"
  # Android 11+ hides text-to-speech engines unless the app declares this.
  Q='<intent><action android:name="android.intent.action.TTS_SERVICE"/></intent>'
  if grep -q '<queries>' "$M"; then
    sed -i "s#<queries>#<queries>\n        $Q#" "$M"
  else
    sed -i "s#</manifest>#    <queries>$Q</queries>\n</manifest>#" "$M"
  fi
fi
cp native/MainActivity.kt android/app/src/main/kotlin/com/dashavataram/dashavataram_planner/MainActivity.kt
