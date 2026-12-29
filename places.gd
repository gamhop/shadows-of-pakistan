extends Node

# Har aham jaga ke SAAMNE SADAK par nishan: rangeen ghera, neeche ishara karta teer aur naam.
# Teer aur ghera thora thora ooper neeche hilte hain.
const Roads := preload("res://roads.gd")
const Showroom := preload("res://showroom.gd")

var marks: Array = []      # [poora nishan, hilne wala hissa, ghera, asli jaga]
var t := 0.0


func _ready() -> void:
    for p in Showroom.SHOPS:
        _mark(p + Vector3(0, 0, 10), "SHOWROOM", Color(0.2, 1.0, 0.4), true)
    _mark(Vector3(-9, 0, -32.5), "YAARON KA DERA", Color(1.0, 0.75, 0.15), true)
    _mark(Vector3(9, 0, -32.5), "BAKERY", Color(1.0, 0.45, 0.6), true)
    _mark(Vector3(32.5, 0, 32.5), "RACE", Color(0.3, 0.6, 1.0), false)   # ghera race.gd ka hai


func _mat(color: Color, alpha: float) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    m.albedo_color = Color(color, alpha)
    return m


func _cyl(top: float, bottom: float, height: float, mat: Material, y: float, open: bool) -> MeshInstance3D:
    var mesh := CylinderMesh.new()
    mesh.top_radius = top
    mesh.bottom_radius = bottom
    mesh.height = height
    mesh.radial_segments = 16
    mesh.cap_top = not open
    mesh.cap_bottom = not open
    mesh.material = mat
    var n := MeshInstance3D.new()
    n.mesh = mesh
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    n.position.y = y
    return n


func _mark(at: Vector3, title: String, color: Color, with_ring: bool) -> void:
    var n := Node3D.new()
    var ring: MeshInstance3D = null
    if with_ring:
        ring = _cyl(4.0, 4.0, 1.0, _mat(color, 0.3), 0.5, true)
        n.add_child(ring)
    var arrow := Node3D.new()
    var solid := _mat(color, 0.9)
    arrow.add_child(_cyl(1.5, 0.0, 2.0, solid, 0.0, false))    # nok neeche
    arrow.add_child(_cyl(0.5, 0.5, 2.0, solid, 2.0, false))
    var tag := Label3D.new()
    tag.text = title
    tag.font_size = 90
    tag.outline_size = 18
    tag.pixel_size = 0.03
    tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    tag.modulate = color
    tag.position.y = 4.2
    arrow.add_child(tag)
    arrow.scale = Vector3.ONE * 0.35      # chhota teer, sadak ke qareeb
    n.add_child(arrow)
    add_child(n)
    marks.append([n, arrow, ring, at])


func _process(delta: float) -> void:
    t += delta
    var wave := sin(t * 3.0)
    for m in marks:
        (m[0] as Node3D).position = (m[3] as Vector3) - Roads.offset()
        (m[1] as Node3D).position.y = 1.6 + wave * 0.2
        if m[2] != null:
            (m[2] as Node3D).position.y = 0.5 + wave * 0.15
