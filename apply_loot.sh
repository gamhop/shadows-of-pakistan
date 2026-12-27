#!/bin/sh
# Sadkon par paise, asal models ke saath.
ruko() { echo "RUKO: $1"; exit 1; }
[ -f main.gd ] && [ -f roads.gd ] && [ -d assets/models ] && [ -f cash_briefcase.glb -o -f assets/models/cash_briefcase.glb ] || ruko "ghalat folder"
git pull -q --ff-only || ruko "GitHub se taaza code nahi aa saka - screenshot bhejein"
git diff --quiet cc6929e HEAD -- . ':!ci_shrink.sh' ':!ci_size.sh' ':!.github' ':!build_test.txt' ':!friends.gd' ':!friend.gd' ':!main.gd' ':!city.gd' ':!bakery.gd' ':!paisa.gd' ':!assets/models/cash_briefcase.glb*' ':!assets/models/gold_stack.glb*' ':!assets/models/gold_bar.glb*' ':!assets/models/money_bag.glb*' ':!assets/models/bank_cards.glb*' || ruko "repo mein naya kaam aaya hai - pehle repo-check bhejein"
grep -q 'res://bakery.gd' main.gd || ruko "pehle shadows-dera wali command chalayein"
grep -q '^    add_child(preload("res://melee.gd").new())$' main.gd || ruko "main.gd alag hai - repo-check bhejein"
if [ -f paisa.gd ]; then
    h=$(sha256sum paisa.gd | cut -d' ' -f1)
    [ "$h" = "d150d7f74c30965327e9d691e821046348acaf50db4d08624ff3ce1118cfcc4a" ] || [ "$h" = "b7ca3f55896abfb71f03c8b30f807c5aa695a0ec13682e57f8d53a7c1c12a9fd" ] || [ "$h" = "84c804c10787e262ed1a9f92faae824a677a54e7f8fe011fd96cc1f8701051ee" ] || ruko "paisa.gd badal chuki hai - repo-check bhejein"
fi
[ -f paisa.new ] && mv paisa.new paisa.gd
for m in cash_briefcase gold_stack gold_bar money_bag bank_cards; do
    [ -f $m.glb ] && mv $m.glb assets/models/$m.glb
    git add -f assets/models/$m.glb || ruko "$m.glb nahi mila"
done
grep -q 'res://paisa.gd' main.gd || sed -i '/^    add_child(preload("res:\/\/melee.gd").new())$/a\    add_child(preload("res://paisa.gd").new())' main.gd
git add paisa.gd main.gd && { git diff --cached --quiet || git commit -q -m "Sadkon par paise: 5000 se shuru"; } && git push
