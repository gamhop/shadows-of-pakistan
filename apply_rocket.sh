#!/bin/sh
# Police car model aur rocket launcher. police.gd mein 3 aur main.gd mein 1 line jurti hai.
ruko() { echo "RUKO: $1 - is ka screenshot bhejein, kuch nahi badla."; rm -f hud.new; exit 1; }
[ -f main.gd ] && [ -f police.gd ] && [ -f hud.gd ] || ruko "ghalat folder ya purana code"
[ -f hud.new ] || ruko "hud.new nahi mili"
H=$(git hash-object hud.gd)
[ "$H" = "2130e5ff4f19b737a419d550509a14b9c7c334ea" ] || [ "$H" = "3fea2bb1c141fe29b7106da80bf40c05c1d2ccf5" ] || ruko "hud.gd kisi ne badli hai"
grep -q '^func _make_car() -> Node3D:' police.gd || ruko "police.gd mein gaari wala hissa alag hai"
grep -q 'preload("res://hud.gd")' main.gd || ruko "main.gd mein HUD wali line nahi"
[ -f assets/models/police_car.glb ] && [ -f assets/models/rocket_launcher.glb ] || ruko "models nahi mile"
mv hud.new hud.gd
grep -q 'res://police_car.gd' police.gd || sed -i '/^func _make_car() -> Node3D:/a\    var real: Node3D = preload("res://police_car.gd").build()\n    if real:\n        return real' police.gd
grep -q 'res://rocket.gd' main.gd || sed -i '/preload("res:\/\/hud\.gd")/a\    add_child(preload("res://rocket.gd").new())' main.gd
echo "ROCKET AUR POLICE CAR LAG GAYE"
