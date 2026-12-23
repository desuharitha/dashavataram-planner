#!/usr/bin/env bash
# Everything GitHub runs to test and build the app. Usage: build.sh [build number]
set -euo pipefail
bash native/setup_android.sh
bash native/setup_web.sh
# A shared test key, so each APK installs over the previous one.
mkdir -p ~/.android
cp tool/debug.keystore ~/.android/debug.keystore
flutter pub get
flutter test
flutter build web --release
flutter build apk --release --build-number="${1:-1}"
