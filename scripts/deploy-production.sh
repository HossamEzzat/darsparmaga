#!/usr/bin/env sh
set -eu
cd "$(dirname "$0")/.."
node -e 'const c=require("./config/production.local.json"); if(!c.OWNER_UID || /YOUR|REPLACE|ضع/.test(c.OWNER_UID))throw Error("أكمل OWNER_UID قبل النشر")'
flutter analyze
flutter test
flutter build web --pwa-strategy=none --dart-define-from-file=config/production.local.json
./scripts/bust-web-cache.sh
rm -f .firebase/hosting.*.cache
firebase deploy --project dars-59a1a --account hossamezzat199@gmail.com --only firestore:rules,hosting --non-interactive
