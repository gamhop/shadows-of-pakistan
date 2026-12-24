#!/bin/sh
# Purane hero ki files hatata hai. ~/shadows-of-pakistan mein chalayein. Dobara chalana mehfooz.
# avatar.gd / model_avatar.gd / player.glb NAHI hatte: raah chalte log aur guards unhe use karte hain.
cd "$(dirname "$0")" || exit 1
git rm -f -q --ignore-unmatch assets/models/hero.glb assets/models/hero.glb.import apply_hero.sh apply_herofix.sh
rm -f assets/models/hero.glb assets/models/hero.glb.import apply_hero.sh apply_herofix.sh
rm -f apply_pak.sh hero_avatar_pak.gd hero_avatar.gd.bak_pak drive.gd.bak_pak
echo "== CHECKS =="
echo "[1] purana hero.glb (0):"; ls assets/models/hero.glb 2>/dev/null | wc -l
echo "[2] naya hero (1):"; ls assets/models/hero_pak.glb | wc -l
