#!/bin/sh
# Kamre dere mein, Bakery chalu.
ruko() { echo "RUKO: $1"; exit 1; }
[ -f main.gd ] && [ -f city.gd ] && [ -f bakery.gd ] && [ -f friends.gd ] || ruko "ghalat folder"
git pull -q --ff-only || ruko "GitHub se taaza code nahi aa saka - screenshot bhejein"
git diff --quiet cc6929e HEAD -- . ':!ci_shrink.sh' ':!ci_size.sh' ':!.github' ':!build_test.txt' ':!friends.gd' ':!friend.gd' ':!main.gd' ':!city.gd' ':!bakery.gd' || ruko "repo mein naya kaam aaya hai - pehle repo-check bhejein"
same() { h=$(sha256sum "$1" | cut -d' ' -f1); [ "$h" = "$2" ] || [ "$h" = "$3" ]; }
same bakery.gd b6d69dcdbcfdb92c59cd848fbad69a2988b0c03d7f709af65a109c93d021c15c c4c9a38bf64e120c759f39817511a75af26544638efb22a62b59e38537fc1974 || ruko "bakery.gd badal chuki hai - repo-check bhejein"
same friends.gd 24e7dfdb88e95af9cb967632c7fe87055e46e63a882a4910450752c2f52c03a1 ee2c60cc023dedc6c31da52e8cd3b70a17406358e517c575abf7efd568651f17 || ruko "friends.gd badal chuki hai - repo-check bhejein"
grep -q '^    add_child(showroom)$' main.gd && grep -q '^    showroom.call("respawn", city, lines)$' main.gd || ruko "main.gd alag hai - repo-check bhejein"
[ -f bakery.new ] && mv bakery.new bakery.gd
[ -f friends.new ] && mv friends.new friends.gd
if ! grep -q 'res://bakery.gd' main.gd; then
    sed -i '/^    add_child(showroom)$/a\    bakery = preload("res://bakery.gd").new()\n    add_child(bakery)' main.gd
    sed -i '/^    showroom.call("respawn", city, lines)$/a\    bakery.call("respawn", city, lines)' main.gd
fi
sed -i '/^const SPECIAL := {/s/Vector2i(0, 1): "rooms", //' city.gd
git add bakery.gd friends.gd main.gd city.gd && { git diff --cached --quiet || git commit -q -m "Kamre Yaaron ke Dere mein, Bakery chalu"; } && git push
