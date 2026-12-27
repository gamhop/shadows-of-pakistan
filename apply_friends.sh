#!/bin/sh
# Sardar gang ki jagah "Yaaron ka Dera". main.gd aur city.gd mein ek ek line badalti hai.
ruko() { echo "RUKO: $1"; exit 1; }
[ -f main.gd ] && [ -f city.gd ] && [ -f friends.gd ] && [ -f friend.gd ] && [ -f daku_rig.gd ] || ruko "ghalat folder"
git pull -q --ff-only || ruko "GitHub se taaza code nahi aa saka - screenshot bhejein"
git diff --quiet cc6929e HEAD -- . ':!ci_shrink.sh' ':!ci_size.sh' ':!.github' ':!build_test.txt' ':!friends.gd' ':!friend.gd' ':!main.gd' ':!city.gd' || ruko "repo mein naya kaam aaya hai - pehle repo-check bhejein"
grep -Eq 'preload\("res://(sardar_camp|friends)\.gd"\)' main.gd || ruko "main.gd mein Sardar wali line nahi"
grep -q '^const SPECIAL := {Vector2i(1, 0): "ramp"' city.gd || ruko "city.gd ka khaas block wala hissa alag hai"
sed -i 's|preload("res://sardar_camp.gd")|preload("res://friends.gd")|' main.gd
grep -q '"adda"' city.gd || sed -i '/^const SPECIAL := {/s/}$/, Vector2i(0, -1): "adda"}/' city.gd
git add friends.gd friend.gd main.gd city.gd && { git diff --cached --quiet || git commit -q -m "Yaaron ka Dera: friends khareedo"; } && git push
