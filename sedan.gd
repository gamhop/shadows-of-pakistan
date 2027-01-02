extends Node

# Aam car ka asal model (assets/models/sedan.glb; "Police Car" vinish.dev CC BY 4.0 se banaya).
# city.gd ise make() se banata hai. Qareeb asal model, door se sada dabba (FPS ke liye).

const PATH := "res://assets/models/sedan.glb"
const SIZE := 0.85
const NEAR := 60.0          # itni door tak asli model (zoom karne par aur door)
# [neeche ka rang, darwazon/chhat ka rang, taxi]
const LOOKS := [
    [Color(0.85, 0.86, 0.87), Color(0.85, 0.86, 0.87), false],   # safed
    [Color(0.45, 0.47, 0.5), Color(0.45, 0.47, 0.5), false],     # silver
    [Color(0.02, 0.02, 0.025), Color(0.02, 0.02, 0.025), false], # kali
    [Color(0.55, 0.01, 0.01), Color(0.55, 0.01, 0.01), false],   # lal
    [Color(0.02, 0.09, 0.35), Color(0.02, 0.09, 0.35), false],   # neeli
    [Color(0.02, 0.18, 0.07), Color(0.02, 0.18, 0.07), false],   # sabz
    [Color(0.02, 0.02, 0.025), Color(0.55, 0.01, 0.01), false],  # lal-kali
    [Color(0.02, 0.02, 0.025), Color(0.9, 0.65, 0.02), true],    # taxi
]

var wheels: Array = []
var spin := 0.0


# TEZ mode mein asli model sirf qareeb
static func near_dist() -> float:
    return 32.0 if Engine.get_meta("fast", true) else NEAR


static func make(city: Node, pos: Vector3, rot: float, forced: int = -1) -> bool:
    if not ResourceLoader.exists(PATH):
        return false
    var scene: PackedScene = preload("res://batch.gd").scene(PATH)
    if scene == null:
        return false
    var rng: RandomNumberGenerator = city.get("rng")
    var pick: int = forced if forced >= 0 else rng.randi() % LOOKS.size()
    var look: Array = LOOKS[pick]
    var body: Node3D = city.call("_vehicle_body", pos, Vector3(1.9, 1.5, 4.2), rot)
    body.set_meta("model_key", "sedan")
    body.set_meta("look_i", pick)
    var model := scene.instantiate() as Node3D
    preload("res://jor.gd").model(model)      # chhote hisse jor do (FPS)
    model.rotation.y = PI          # model ka aage +Z hai
    model.scale = Vector3.ONE * SIZE
    body.add_child(model)
    city.call("_fit_collider", body, model)
    var low := _paint(look[0])
    var high := _paint(look[1])
    _dress(model, low, high)
    _far_box(body, Vector3(0, 0.65, 0), Vector3(1.8, 0.6, 4.2), low)
    _far_box(body, Vector3(0, 1.15, 0.25), Vector3(1.6, 0.45, 2.0), high)
    if look[2]:
        body.set_meta("taxi", true)
        _board(body)
        var sign_box := MeshInstance3D.new()
        var bm := BoxMesh.new()
        bm.size = Vector3(0.8, 0.26, 0.25)
        bm.material = _paint(Color(0.95, 0.9, 0.3))
        sign_box.mesh = bm
        sign_box.position = Vector3(0, 1.5, 0.2)
        sign_box.visibility_range_end = 150.0
        sign_box.set_meta("lod", true)
        body.add_child(sign_box)
    var spinner = load("res://sedan.gd").new()
    spinner.call("_find", model)
    body.add_child(spinner)
    return true


# chhat ke board par TAXI (aage aur peeche)
static func _board(body: Node3D) -> void:
    for side in [-1.0, 1.0]:
        var label := Label3D.new()
        label.text = "TAXI"
        label.font_size = 56
        label.pixel_size = 0.004
        label.outline_size = 0
        label.modulate = Color(0.02, 0.02, 0.02)
        label.position = Vector3(0, 1.5, 0.2 + side * 0.135)
        label.rotation.y = 0.0 if side > 0.0 else PI
        label.visibility_range_end = 80.0
        label.set_meta("lod", true)
        body.add_child(label)


# supercar ka lal rang badalna (sirf "Paint" wale lal hisse)
static func repaint(model: Node, rng: RandomNumberGenerator) -> void:
    var colors := [null, null, Color(0.9, 0.62, 0.02), Color(0.02, 0.09, 0.4), Color(0.85, 0.86, 0.87), Color(0.02, 0.02, 0.025)]
    var pick = colors[rng.randi() % colors.size()]
    if pick == null:
        return
    var color: Color = pick
    _recolor_red(model, _paint(color))


static func _recolor_red(n: Node, mat: StandardMaterial3D) -> void:
    var mi := n as MeshInstance3D
    if mi and mi.mesh:
        for s in mi.mesh.get_surface_count():
            var old := mi.mesh.surface_get_material(s) as BaseMaterial3D
            if old == null or not old.resource_name.begins_with("Paint"):
                continue
            var c := old.albedo_color
            if c.r > 0.25 and c.g < 0.2 and c.b < 0.2:
                mi.set_surface_override_material(s, mat)
    for child in n.get_children():
        _recolor_red(child, mat)


static func _paint(color: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.metallic = 0.6
    m.roughness = 0.18
    return m


static func _dress(n: Node, low: Material, high: Material) -> void:
    var mi := n as MeshInstance3D
    if mi and mi.mesh:
        for s in mi.mesh.get_surface_count():
            var old := mi.mesh.surface_get_material(s)
            var nm := old.resource_name if old else ""
            if nm == "Paint_Black_Car" or nm == "Livery_Num":
                mi.set_surface_override_material(s, low)
            elif nm == "Paint_White_Car" or nm == "Livery_Police":
                mi.set_surface_override_material(s, high)
            elif nm == "Em_Red" or nm == "Em_Blue":
                mi.set_surface_override_material(s, _paint(Color(0.02, 0.02, 0.02)))
            elif nm == "Glass_Car":
                mi.set_surface_override_material(s, _paint(Color(0.03, 0.05, 0.07)))
    var g := n as GeometryInstance3D
    if g:
        g.visibility_range_end = near_dist()
        g.set_meta("lod", true)
        g.add_to_group("sedan_near")
    for child in n.get_children():
        _dress(child, low, high)


static func _far_box(body: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    bm.material = mat
    mi.mesh = bm
    mi.position = pos
    mi.visibility_range_begin = near_dist()
    mi.visibility_range_end = 170.0
    mi.set_meta("lod", true)
    mi.add_to_group("sedan_far")
    body.add_child(mi)


static func zoom_range(tree: SceneTree, k: float) -> void:
    var at := minf(near_dist() * k, 168.0)
    for g in tree.get_nodes_in_group("sedan_near"):
        (g as GeometryInstance3D).visibility_range_end = at
    for g in tree.get_nodes_in_group("sedan_far"):
        (g as GeometryInstance3D).visibility_range_begin = at


func _find(n: Node) -> void:
    if n is Node3D and str(n.name).begins_with("Wheel_"):
        var w := n as Node3D
        wheels.append({"node": w, "base": w.basis, "side": signf(w.basis.x.x)})
    for c in n.get_children():
        _find(c)


func _process(delta: float) -> void:
    var v = get_parent().get("speed")
    if v == null or absf(float(v)) < 0.1:
        return
    spin = fmod(spin + float(v) / 0.3 * delta, TAU)
    for w in wheels:
        var base: Basis = w["base"]
        var node: Node3D = w["node"]
        node.basis = base * Basis(Vector3.RIGHT, spin * float(w["side"]))
