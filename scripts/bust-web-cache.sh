#!/usr/bin/env sh
# After flutter build web: give main.dart.js a unique name so CDNs/browsers cannot keep the old shell.
set -eu
cd "$(dirname "$0")/.."
test -f build/web/main.dart.js
test -f build/web/flutter_bootstrap.js
hash="$(openssl dgst -sha256 build/web/main.dart.js | awk '{print substr($2,1,12)}')"
name="main.${hash}.js"
cp build/web/main.dart.js "build/web/${name}"
# Point the Flutter loader at the hashed entrypoint.
perl -pi -e "s/\"mainJsPath\":\"main\\.dart\\.js\"/\"mainJsPath\":\"${name}\"/" build/web/flutter_bootstrap.js
# Cache-bust the bootstrap script itself from index.html.
perl -pi -e "s/flutter_bootstrap\\.js(?:\\?[^\"']*)?/flutter_bootstrap.js?v=${hash}/" build/web/index.html
# Keep a tiny fingerprint visible in the loading screen for support checks.
perl -pi -e "s#(جارٍ تحميل مساحة الطلاب…)#\$1 · ${hash}#" build/web/index.html
# Drop any service worker artifact from the release.
rm -f build/web/flutter_service_worker.js
printf '%s\n' "$hash" > build/web/BUILD_ID
echo "cache bust -> ${name}"
