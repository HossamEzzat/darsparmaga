#!/usr/bin/env sh
set -eu
cd "$(dirname "$0")/.."
node -e 'const c=require("./config/production.local.json"); if(!c.OWNER_UID || /YOUR|REPLACE|ضع/.test(c.OWNER_UID))throw Error("أكمل معرف المعلم الحقيقي قبل النشر")'
flutter analyze
flutter test
npm --prefix functions test
firebase deploy --project dars-59a1a --account hossamezzat199@gmail.com --only firestore,functions --non-interactive
# Remove the pending banner only after successful backend deployment.
node -e 'const fs=require("node:fs"),p="config/production.local.json",c=JSON.parse(fs.readFileSync(p));c.CLOUD_SERVICES_PENDING=false;fs.writeFileSync(p,JSON.stringify(c,null,2)+"\n")'
flutter build web --dart-define-from-file=config/production.local.json
firebase deploy --project dars-59a1a --account hossamezzat199@gmail.com --only hosting --non-interactive
