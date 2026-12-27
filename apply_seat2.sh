#!/bin/sh
# Bund gaariyon (car, supercar, jeep, truck) mein hero andar chhup jaye; bike/rickshaw par nazar aaye.
ruko() { echo "RUKO: $1"; exit 1; }
[ -f drive.gd ] || ruko "ghalat folder"
git diff --quiet 42c6cd6 HEAD -- . ':!drive.gd' ':!ci_shrink.sh' ':!ci_size.sh' ':!.github' ':!build_test.txt' || ruko "repo mein naya kaam aaya hai - pehle repo-check bhejein"
grep -q '^        avatar\.position = _seat(v) + lift$' drive.gd || ruko "drive.gd ka seat wala hissa alag hai"
grep -q 'bund gaari' drive.gd || sed -i '/^        avatar\.position = _seat(v) + lift$/a\        if (v.get("size") as Vector3).x >= 1.5:\n            avatar.visible = false    # bund gaari: driver andar hai' drive.gd
git add drive.gd && { git diff --cached --quiet || git commit -q -m "Gaari ke andar hero bahar na nikle"; } && git push
