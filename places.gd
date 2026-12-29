extends Node

# Har aham jaga par chhat ke ooper uncha rangeen nishan aur naam (door se nazar aaye).
const Roads := preload("res://roads.gd")
const Showroom := preload("res://showroom.gd")

var marks: Array = []      # [node, asli jaga]


func _ready() -> void:
    for p in Showroom.SHOPS:
        _mark(p, "SHOWROOM", Color(0.2, 1.0, 0.4))
    _mark(Vector3(0, 0, -65), "YAARON KA DERA", Color(1.0, 0.75, 0.15))
    _mark(Vector3(0, 0, -22.5), "BAKERY", Color(1.0, 0.45, 0.6))
    _mark(Vector3(32.5, 0, 32.5), "RACE", Color(0.3, 0.6, 1.0))


func _mark(at: Vector3, title: String, color: Color) -> void:
    var n := Node3D.new()
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.albedo_color = Color(color, 0.35)
    var mesh := CylinderMesh.new()
    mesh.top_radius = 0.5
    mesh.bottom_radius = 0.5
    mesh.height = 40.0
    mesh.radial_segments = 8
    mesh.material = mat
    var beam := MeshInstance3D.new()
    beam.mesh = mesh
    beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    beam.position.y = 27.0       # neeche ka sira 7 m: chhat se ooper
    n.add_child(beam)
    var tag := Label3D.new()
    tag.text = title
    tag.font_size = 90
    tag.outline_size = 16
    tag.pixel_size = 0.012
    tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    tag.modulate = color
    tag.position.y = 8.0
    n.add_child(tag)
    add_child(n)
    marks.append([n, at])


func _process(_delta: float) -> void:
    for m in marks:
        (m[0] as Node3D).position = (m[1] as Vector3) - Roads.offset()
