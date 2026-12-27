#!/bin/sh
# APK halki karne wala step build mein jorta hai. Game ka code nahi badalta.
ruko() { echo "RUKO: $1 - is ka screenshot bhejein, kuch nahi badla."; exit 1; }
W=.github/workflows/android.yml
[ -f $W ] && [ -f ci_shrink.sh ] && [ -f ci_size.sh ] || ruko "ghalat folder"
if ! grep -q 'ci_shrink.sh' $W; then
  [ "$(git hash-object $W)" = "f3c09daacf36260e5b226957d9c2236598eb0ffa" ] || ruko "android.yml kisi ne badli hai"
  sed -i '/^          godot --headless --verbose --export-release /i\          sh ci_shrink.sh' $W
  sed -i '/^      - name: Publish APK to public releases repo/i\      - name: APK size report\n        run: sh ci_size.sh build/android/shadows-of-pakistan.apk' $W
fi
echo "LAG GAYA"
