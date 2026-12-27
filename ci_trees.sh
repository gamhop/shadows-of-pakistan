#!/bin/sh
# Darakht ke models sirf GitHub build ke waqt download hote hain (phone ka MB nahi lagta).
BASE=https://github.com/Touhid-HZ/shooter-asset-library/raw/main/assets/nature/q-stylized-nature
mkdir -p assets/models
get() {
  if curl -fsSL --retry 5 -o "assets/models/$1.glb" "$BASE-$2.glb"; then
    echo "darakht mila: $1"
  else
    rm -f "assets/models/$1.glb"
    echo "::warning::darakht download nahi hua: $1"
  fi
}
get tree_a commontree-1
get tree_b commontree-3
get tree_red twistedtree-1
get tree_pine pine-1
get bush_flower bush-common-flowers
