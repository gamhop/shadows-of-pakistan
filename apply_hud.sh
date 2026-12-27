#!/bin/sh
# Naya HUD lagata hai. Chand lines badalta hai; kisi file ko poora overwrite nahi karta.
ruko() { echo "RUKO: $1 - is ka screenshot bhejein, kuch nahi badla."; exit 1; }
[ -f main.gd ] && [ -f combat.gd ] || ruko "ghalat folder"
grep -q 'preload("res://map.gd")' main.gd || ruko "main.gd mein map wali line nahi"
grep -Eq '^const RUN_RADIUS := (110|70)\.0' main.gd || ruko "RUN_RADIUS alag hai"
grep -Eq '^const STICK_RADIUS := (170|140)\.0' main.gd || ruko "STICK_RADIUS alag hai"
grep -Eq 'vp\.x - (280|190)\.0, vp\.y - (240|450)\.0' main.gd || ruko "RUN ki jagah alag hai"
grep -Eq 'vp\.x - (600|240)\.0, vp\.y - (210|230)\.0' combat.gd || ruko "FIRE ki jagah alag hai"
grep -Eq 'distance_to\(_fire_base\(\)\) < (150|115)\.0' combat.gd || ruko "FIRE ka touch alag hai"
[ -f drive.gd ] && grep -Eq 'steer_v = move_toward\(steer_v, steer_t(, 5\.0| \* 0\.6,)' drive.gd || ruko "gaari ka steering alag hai"
grep -q '^    var moving := dir\.length() > 0\.1' main.gd || ruko "chalne wali line alag hai"

# gaari ka steering narm
sed -i 's/steer_v = move_toward(steer_v, steer_t, 5\.0 \* delta)/steer_v = move_toward(steer_v, steer_t * 0.6, (1.6 if steer_t != 0.0 else 4.0) * delta)/' drive.gd
# paidal RUN joystick hilaye bagair bhi chale
grep -q 'if run_on and not driving and dir.length' main.gd || sed -i '/^    var moving := dir\.length() > 0\.1/i\    if run_on and not driving and dir.length() <= 0.1:\n        dir = Vector3(0, 0, -1).rotated(Vector3.UP, cam_yaw)' main.gd

sed -i 's/^const RUN_RADIUS := 110\.0/const RUN_RADIUS := 70.0/' main.gd
sed -i 's/^const STICK_RADIUS := 170\.0/const STICK_RADIUS := 140.0/' main.gd
sed -i 's/vp\.x - 280\.0, vp\.y - 240\.0/vp.x - 190.0, vp.y - 450.0/' main.gd
sed -i 's/vp\.x - 600\.0, vp\.y - 210\.0/vp.x - 240.0, vp.y - 230.0/' combat.gd
sed -i 's/distance_to(_fire_base()) < 150\.0/distance_to(_fire_base()) < 115.0/' combat.gd
grep -q 'res://hud.gd' main.gd || sed -i '/preload("res:\/\/map\.gd")/a\    add_child(preload("res://hud.gd").new())' main.gd
echo "HUD LAG GAYA"
