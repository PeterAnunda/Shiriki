#!/usr/bin/env bash
# Applies Shiriki's settings to the files `flutter create` generates. Safe to rerun.
set -euo pipefail

manifest=android/app/src/main/AndroidManifest.xml
for perm in INTERNET ACCESS_COARSE_LOCATION; do
  if ! grep -q "android.permission.$perm" "$manifest"; then
    sed -i "s|<application|<uses-permission android:name=\"android.permission.$perm\"/>\n    <application|" "$manifest"
  fi
done
sed -i 's|android:label="shiriki"|android:label="Shiriki"|' "$manifest"

# Firebase needs Android 6.0 (API 23) or newer
for gradle in android/app/build.gradle.kts android/app/build.gradle; do
  [ -f "$gradle" ] || continue
  sed -i -E 's/minSdk( =|Version)? *flutter\.minSdkVersion/minSdk = 23/' "$gradle"
done

sed -i 's|<title>shiriki</title>|<title>Shiriki</title>|' web/index.html
sed -i 's|content="A new Flutter project."|content="Lend, borrow and give things with your neighbours."|' web/index.html
sed -i 's|"name": "shiriki"|"name": "Shiriki"|; s|"short_name": "shiriki"|"short_name": "Shiriki"|' web/manifest.json
sed -i 's|"description": "A new Flutter project."|"description": "Lend, borrow and give things with your neighbours."|' web/manifest.json
