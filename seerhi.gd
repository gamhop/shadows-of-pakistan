extends RefCounted

# Do manzila imarat: dono manzilein khuli, bahar seerhiyan, upar chhat.
# Seerhi ke neeche seedhi dhalan wali collision hai, taake hero atke baghair charhe.

const Batch := preload("res://batch.gd")
const H := 3.2              # aik manzil
static var mats: Dictionary = {}


static func _mat(c: Color) -> StandardMaterial3D:
    if not mats.has(c):
        var m := StandardMaterial3D.new()
        m.albedo_color = c
        m.roughness = 0.9
        mats[c] = m
    return mats[c]


static func _solid(to: Node3D, size: Vector3, at: Vector3, tilt: float = 0.0) -> void:
    var body := StaticBody3D.new()
    var shape := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = size
    shape.shape = box
    body.add_child(shape)
    body.position = at
    body.rotation.x = tilt
    to.add_child(body)


static func _box(to: Node3D, list: Array, size: Vector3, at: Vector3, c: Color, solid: bool = true) -> void:
    var mi := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mi.mesh = mesh
    mi.material_override = _mat(c)
    mi.position = at
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mi.visibility_range_end = 150.0
    to.add_child(mi)
    list.append(mi)
    if solid:
        _solid(to, size, at)


# aik seerhi: (x, z0) se neeche se shuru, z1 par upar khatam
static func flight(to: Node3D, list: Array, x: float, z0: float, z1: float, y0: float, rise: float) -> void:
    var run := absf(z1 - z0)
    var angle := atan2(rise, run)
    var tilt := angle if z1 < z0 else -angle
    var length := sqrt(run * run + rise * rise)
    var mid := Vector3(x, y0 + rise / 2.0 - 0.08 / cos(angle), (z0 + z1) / 2.0)
    _solid(to, Vector3(1.6, 0.16, length), mid, tilt)
    var steps := int(ceil(rise / 0.2))
    for i in steps:
        var t := (i + 0.5) / steps
        var top := y0 + rise * (i + 1.0) / steps
        _box(to, list, Vector3(1.6, 0.2, run / steps + 0.02), Vector3(x, top - 0.14, lerpf(z0, z1, t)), Color(0.62, 0.6, 0.56), false)
    # bahar wala jangla
    var rail := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.08, 0.08, length)
    rail.mesh = mesh
    rail.material_override = _mat(Color(0.15, 0.17, 0.2))
    rail.position = Vector3(x + 0.78, y0 + rise / 2.0 + 0.95, (z0 + z1) / 2.0)
    rail.rotation.x = tilt
    rail.visibility_range_end = 90.0
    to.add_child(rail)


static func build(city: Node3D, at: Vector3) -> void:
    var h := Node3D.new()
    h.position = at
    city.add_child(h)
    var list: Array = []
    var pick := absi(int(at.x * 3.0 + at.z * 7.0))
    var wall: Color = [Color(0.82, 0.7, 0.55), Color(0.6, 0.7, 0.75), Color(0.75, 0.55, 0.5), Color(0.72, 0.75, 0.62)][pick % 4]
    var trim := Color(0.93, 0.92, 0.88)
    var floor_c := Color(0.5, 0.48, 0.45)

    for level in 2:
        var y := level * H
        # peechli aur saamne ki deewar, darwazon ke saath
        if level == 0:
            _box(h, list, Vector3(10.0, H, 0.25), Vector3(0, y + H / 2.0, -4.0), wall)
            for x in [-3.0, 3.0]:
                _box(h, list, Vector3(4.0, H, 0.25), Vector3(x, y + H / 2.0, 4.0), wall)
            _box(h, list, Vector3(2.0, H - 2.4, 0.25), Vector3(0, y + 2.4 + (H - 2.4) / 2.0, 4.0), trim)
        else:
            _box(h, list, Vector3(10.0, H, 0.25), Vector3(0, y + H / 2.0, 4.0), wall)
            _box(h, list, Vector3(8.0, H, 0.25), Vector3(-1.0, y + H / 2.0, -4.0), wall)
            _box(h, list, Vector3(0.4, H, 0.25), Vector3(4.8, y + H / 2.0, -4.0), wall)
            _box(h, list, Vector3(1.6, H - 2.4, 0.25), Vector3(3.8, y + 2.4 + (H - 2.4) / 2.0, -4.0), trim)
        for x in [-5.0, 5.0]:
            _box(h, list, Vector3(0.25, H, 7.75), Vector3(x, y + H / 2.0, 0), wall)
        # khirkiyan (bahar se)
        for x in [-3.2, 3.2]:
            _box(h, list, Vector3(1.4, 1.2, 0.06), Vector3(x, y + 1.7, 4.16), Color(0.2, 0.35, 0.5), false)
            _box(h, list, Vector3(1.6, 0.1, 0.2), Vector3(x, y + 1.05, 4.2), trim, false)
        for z in [-2.0, 2.0]:
            _box(h, list, Vector3(0.06, 1.2, 1.4), Vector3(-5.16, y + 1.7, z), Color(0.2, 0.35, 0.5), false)
    # pehli manzil ka farsh aur chhat
    _box(h, list, Vector3(9.75, 0.2, 7.75), Vector3(0, H - 0.1, 0), floor_c)
    _box(h, list, Vector3(10.25, 0.2, 8.25), Vector3(0, H * 2.0 - 0.1, 0), floor_c)
    # chhat ki chhoti deewar (seerhi wali jagah khuli)
    var ry := H * 2.0 + 0.5
    _box(h, list, Vector3(10.25, 1.0, 0.2), Vector3(0, ry, -4.05), trim)
    _box(h, list, Vector3(8.0, 1.0, 0.2), Vector3(-1.1, ry, 4.05), trim)
    for x in [-5.05, 5.05]:
        _box(h, list, Vector3(0.2, 1.0, 8.25), Vector3(x, ry, 0), trim)

    flight(h, list, 6.0, 4.0, -4.0, 0.0, H)          # zameen se pehli manzil
    _box(h, list, Vector3(5.6, 0.2, 1.8), Vector3(5.8, H - 0.1, -4.9), floor_c)
    flight(h, list, 7.75, -4.0, 4.0, H, H)           # pehli manzil se chhat
    _box(h, list, Vector3(5.6, 0.2, 1.8), Vector3(5.8, H * 2.0 - 0.1, 4.9), floor_c)
    Batch.boxes(h, list, 150.0)
