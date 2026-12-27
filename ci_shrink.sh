#!/bin/sh
# GitHub build mein APK halki karo:
#  - 3D models ki tasveerein 512px tak (sirf assets/models)
#  - shadow meshes band (game mein asli saaye istemal nahi hote)
# build box mein zaroori tools na hon to install karo
if ! command -v curl >/dev/null || ! python3 -c "import numpy" 2>/dev/null; then
  SUDO=""; [ "$(id -u)" = 0 ] || SUDO="sudo"
  $SUDO apt-get update -qq && $SUDO apt-get install -y -qq curl ca-certificates python3 python3-numpy
fi
for t in curl python3; do command -v $t >/dev/null || { echo "::error::$t nahi mila"; exit 1; }; done
python3 -c "import numpy" || { echo "::error::numpy nahi mila"; exit 1; }
sh ci_trees.sh
python3 ci_halka.py || echo "::warning::models halke nahi hue"
python3 ci_share.py || echo "::warning::textures share nahi hui"
godot --headless --import || true
n=0
for f in assets/models/*.png.import assets/models/*.jpg.import; do
  [ -f "$f" ] || continue
  sed -i 's|^process/size_limit=.*|process/size_limit=512|' "$f"
  rm -f ".godot/imported/$(basename "$f" .import)-"*
  n=$((n+1))
done
m=0
for f in assets/models/*.glb.import; do
  [ -f "$f" ] || continue
  sed -i 's|^meshes/create_shadow_meshes=.*|meshes/create_shadow_meshes=false|' "$f"
  sed -i 's|^meshes/generate_lods=.*|meshes/generate_lods=false|' "$f"
  rm -f ".godot/imported/$(basename "$f" .import)-"*
  m=$((m+1))
done
for f in assets/models/shared/*.import; do
  [ -f "$f" ] || continue
  sed -i 's|^process/size_limit=.*|process/size_limit=512|; s|^compress/mode=.*|compress/mode=2|; s|^mipmaps/generate=.*|mipmaps/generate=true|' "$f"
  case "$f" in *_normal.*) sed -i 's|^compress/normal_map=.*|compress/normal_map=1|' "$f" ;; esac
  rm -f ".godot/imported/$(basename "$f" .import)-"*
  n=$((n+1))
done
echo "$n (models bina shadow mesh: $m)" > /tmp/shrunk.txt
echo "Model textures 512 par: $n, models: $m"
godot --headless --import || true
timeout 600 godot --headless --script check_models.gd
