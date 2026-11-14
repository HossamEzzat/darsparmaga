#!/usr/bin/env sh
set -eu
cd "$(dirname "$0")/.."
flutter pub get
exec flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8765 --dart-define=LOCAL_PREVIEW=true
