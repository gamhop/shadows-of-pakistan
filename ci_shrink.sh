#!/bin/sh
# GitHub build mein: 3D models ki tasveerein 512px tak chhoti karo (APK halki ho).
# Sirf assets/models wali; splash aur icon waise hi rehte hain.
godot --headless --import || true
n=0
for f in assets/models/*.png.import assets/models/*.jpg.import; do
  [ -f "$f" ] || continue
  sed -i 's|^process/size_limit=.*|process/size_limit=512|' "$f"
  rm -f ".godot/imported/$(basename "$f" .import)-"*
  n=$((n+1))
done
echo "$n" > /tmp/shrunk.txt
echo "Model textures 512 par: $n"
godot --headless --import || true
