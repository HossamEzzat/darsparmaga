#!/usr/bin/env sh
set -eu
cd "$(dirname "$0")/.."
if [ ! -f config/production.local.json ]; then
  echo 'أكمل config/production.local.json بمعرف المعلم الحقيقي قبل بناء الإنتاج.' >&2
  exit 1
fi
flutter analyze
flutter test
flutter build web --dart-define-from-file=config/production.local.json
