#!/usr/bin/env sh
set -eu
cd "$(dirname "$0")/.."
flutter analyze
flutter test
flutter build web --dart-define=LOCAL_PREVIEW=true
firebase deploy --project dars-59a1a --account hossamezzat199@gmail.com --only hosting --non-interactive
