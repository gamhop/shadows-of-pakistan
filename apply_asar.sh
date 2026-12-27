#!/bin/sh
# Khoon, aam logon ko goli, gaariyon ka nuqsan.
ruko() { echo "RUKO: $1"; exit 1; }
[ -f main.gd ] && [ -f ped.gd ] && [ -f asar.gd ] && [ -f combat.gd ] || ruko "ghalat folder"
git pull -q --ff-only || ruko "GitHub se taaza code nahi aa saka - screenshot bhejein"
h=$(sha256sum ped.gd | cut -d' ' -f1)
[ "$h" = "4d1b77d5b2cee668e56bf204335a0f025e6a485ff45ec68f8ca44deda3c59d3a" ] || [ "$h" = "f2b6e1d9fb8cb0a87c7945a993bd6cd080ac02c43379437b191654fd8b55e79c" ] || ruko "ped.gd badal chuki hai - repo-check bhejein"
one() { [ "$(grep -c "$1" "$2")" = 1 ] || ruko "$2 alag hai - repo-check bhejein"; }
one '^    add_child(preload("res://melee.gd").new())$' main.gd
grep -q 'call("bullet"' combat.gd || one '^            _bullet_hole(end, n)$' combat.gd
grep -q '"asar", "blood"' enemy.gd || one '^    health -= amount$' enemy.gd
grep -q '"asar", "blast"' rocket.gd || one '^func _damage(at: Vector3) -> void:$' rocket.gd
grep -q 'has_meta("wreck")' vehicle.gd || one '^    return mode != Mode.PLAYER$' vehicle.gd

[ -f ped.new ] && mv ped.new ped.gd
grep -q 'res://asar.gd' main.gd || sed -i '/^    add_child(preload("res:\/\/melee.gd").new())$/a\    add_child(preload("res://asar.gd").new())' main.gd
grep -q 'call("bullet"' combat.gd || sed -i 's/^            _bullet_hole(end, n)$/            var asar := get_tree().get_first_node_in_group("asar")\n            if asar == null or not asar.call("bullet", col, end, w_damage):\n                _bullet_hole(end, n)/' combat.gd
grep -q '"asar", "blood"' enemy.gd || sed -i '/^    health -= amount$/a\    get_tree().call_group("asar", "blood", hit_pos, hit_dir, global_position.y, health <= 0.0)' enemy.gd
grep -q '"asar", "blast"' rocket.gd || sed -i '/^func _damage(at: Vector3) -> void:$/a\    get_tree().call_group("asar", "blast", at)\n    get_tree().call_group("civil", "blast", at)' rocket.gd
grep -q 'has_meta("wreck")' vehicle.gd || sed -i 's/^    return mode != Mode.PLAYER$/    return mode != Mode.PLAYER and not has_meta("wreck")/' vehicle.gd
git add asar.gd ped.gd main.gd combat.gd enemy.gd rocket.gd vehicle.gd && { git diff --cached --quiet || git commit -q -m "Khoon, aam log, gaariyon ka nuqsan"; } && git push
