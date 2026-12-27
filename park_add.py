# Park ke andar raaste aur darwaze; dukaan ke naam ke mutabiq saamaan
import os
if not os.path.exists("park.gd"):
    raise SystemExit("pehle park_update.zip unzip karein")
city = open("city.gd").read()
if "park.gd" in city:
    raise SystemExit("pehle se laga hua hai")

def sub(s, a, b):
    if s.count(a) != 1:
        raise SystemExit("jagah nahi mili, kuch nahi badla: " + a)
    return s.replace(a, b)

city = sub(city, "    for n in 14:\n        _tree(bx + rng.randf_range(-23.0, 23.0), bz + rng.randf_range(-23.0, 23.0))\n",
'''    preload("res://park.gd").build(self, bx, bz)
    for n in 30:
        var x := rng.randf_range(-22.0, 22.0)
        var z := rng.randf_range(-22.0, 22.0)
        # darakht raaston par na ugein
        var on_path := absf(x) < 3.5 or absf(z) < 3.5 or (absf(absf(x) - 12.0) < 3.5 and absf(z) < 15.0) \\
            or (absf(absf(z) - 12.0) < 3.5 and absf(x) < 15.0)
        if not on_path:
            _tree(bx + x, bz + z)
''')
ghar = None
if os.path.exists("ghar.gd"):
    ghar = open("ghar.gd").read()
    # jahan asli ghar nahi, wahan park hi bane (dabbon wali imarat nahi)
    city = sub(city, "    elif rng.randf() < park_chance:\n        _park(bx, bz, platform)\n",
        "    elif true:    # ghar nahi to park (park_chance ab istemaal nahi)\n        _park(bx, bz, platform)\n")
    ghar = sub(ghar, "static func wants(city_id: int, spot: Vector2i, kind, key: Vector2i) -> bool:\n",
        "static func wants(city_id: int, spot: Vector2i, kind, key: Vector2i) -> bool:\n\tif city_id == 0 and spot == Vector2i(1, -1):\n\t\treturn false      # plaza ke paas wala park\n")

dukan = None
if os.path.exists("dukan.gd"):
    dukan = open("dukan.gd").read()
    a = "        _man(front, Vector3(-0.5, 0.0, 0.6),"
    if dukan.count(a) == 1:
        dukan = dukan.replace(a, "        _named(front, title)\n" + a)
        dukan = sub(dukan, "func _is_food(title: String) -> bool:", '''# board par jo naam, wahi saamaan
func _named(front: Node3D, title: String) -> void:
    if "BAKERY" in title or "SWEETS" in title:
        for i in 6:
            var loaf := _round(front, 0.09, 0.32, Vector3(-1.4 + i * 0.26, 1.11, 1.02), Color(0.72, 0.45, 0.18))
            loaf.rotation.z = PI / 2.0
        _round(front, 0.22, 0.18, Vector3(0.6, 1.11, 1.05), Color(0.93, 0.8, 0.75))     # cake
    elif "BURGER" in title:
        for i in 4:
            var x := 0.3 + i * 0.3
            _round(front, 0.12, 0.06, Vector3(x, 1.16, 1.05), Color(0.8, 0.52, 0.2))
            _round(front, 0.13, 0.04, Vector3(x, 1.21, 1.05), Color(0.3, 0.14, 0.08))
            _round(front, 0.12, 0.07, Vector3(x, 1.27, 1.05), Color(0.85, 0.58, 0.25))
    elif "CHAI" in title or "QAHWA" in title or "LASSI" in title or "CAFE" in title:
        for i in 6:
            _round(front, 0.05, 0.12, Vector3(0.2 + i * 0.2, 1.08, 1.0), Color(0.95, 0.95, 0.92))
    elif "MOBILE" in title:
        for i in 7:
            _box(front, Vector3(0.14, 0.02, 0.28), Vector3(-1.3 + i * 0.42, 1.04, 1.1), Color(0.05, 0.06, 0.09))


func _is_food(title: String) -> bool:''')
    else:
        dukan = None

open("city.gd", "w").write(city)
if ghar:
    open("ghar.gd", "w").write(ghar)
if dukan:
    open("dukan.gd", "w").write(dukan)
c = open("CREDITS.md").read() if os.path.exists("CREDITS.md") else "# Credits\n"
if "Park models" not in c:
    open("CREDITS.md", "w").write(c + "\nPark models by vinish.dev (https://vinish.dev/free-3d-models/), CC BY 4.0\n")
print("OK")
