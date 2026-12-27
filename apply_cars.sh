#!/bin/sh
# Asal sedan (kai rang), supercar ke rang, aur dabba gaariyan/rickshaw sadak se hatao.
ruko() { echo "RUKO: $1 - is ka screenshot bhejein, kuch nahi badla."; exit 1; }
[ -f city.gd ] && [ -f traffic.gd ] || ruko "ghalat folder"
[ -f assets/models/sedan.glb ] && [ -f sedan.gd ] || ruko "naye files nahi mile"
grep -q '^func _make_car(pos: Vector3, rot: float) -> void:' city.gd || ruko "city.gd ka car wala hissa alag hai"
grep -q '^    body\.add_child(inst)$' city.gd || ruko "city.gd ka model wala hissa alag hai"

if ! grep -q 'res://sedan.gd' city.gd; then
  sed -i '/^func _make_car(pos: Vector3, rot: float) -> void:/a\    if preload("res://sedan.gd").make(self, pos, rot):\n        return' city.gd
  sed -i '/^    body\.add_child(inst)$/a\    if key == "supercar":\n        preload("res://sedan.gd").repaint(inst, rng)' city.gd
  sed -i 's/^            _make_rickshaw(pos, rot)$/            _make_car(pos, rot)/' city.gd
  sed -i 's/city_node\.call("_make_rickshaw", pos, rot)/city_node.call("_make_car", pos, rot)/' traffic.gd
fi
echo "NAYI GAARIYAN LAG GAYIN"
