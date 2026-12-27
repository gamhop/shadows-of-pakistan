#!/bin/sh
# Friends ka baar baar aana jana (aur atakna) theek.
ruko() { echo "RUKO: $1"; exit 1; }
[ -f friend.gd ] && [ -f friends.gd ] || ruko "ghalat folder"
git pull -q --ff-only || ruko "GitHub se taaza code nahi aa saka - screenshot bhejein"
h=$(sha256sum friend.gd | cut -d' ' -f1)
[ "$h" = "2d922eeaa923cba94f0d1744b334a93288983a0ee6b3a32cfc0adeba17e1a871" ] || [ "$h" = "a32548b9ffd2953d94dde8249f4c89ac08950db070b810aaa6aa742fd53d3a8d" ] || ruko "friend.gd badal chuki hai - repo-check bhejein"
grep -q '_box(Vector3(0, 0.09, 0), Vector3(52, 0.02, 52), Color(0.62, 0.34, 0.24)' friends.gd || ruko "friends.gd alag hai - repo-check bhejein"
[ -f friend.new ] && mv friend.new friend.gd
sed -i 's/_box(Vector3(0, 0.09, 0), Vector3(52, 0.02, 52), Color(0.62, 0.34, 0.24))$/_box(Vector3(0, 0.09, 0), Vector3(52, 0.02, 52), Color(0.62, 0.34, 0.24), true)/' friends.gd
git add friend.gd friends.gd && { git diff --cached --quiet || git commit -q -m "Friends: girne aur baar baar teleport hone ka fix"; } && git push
