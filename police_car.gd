extends Node

# Police ki asal gaari (assets/models/police_car.glb, vinish.dev, CC BY 4.0).
# police.gd ise build() se banata hai; ye node sirf pahiye ghumata hai.

const PATH := "res://assets/models/police_car.glb"
const SIZE := 0.92

var wheels: Array = []
var last := Vector3.ZERO
var spin := 0.0


# gaari bana kar do (rukh -Z), model na ho to null
static func build() -> Node3D:
    if not ResourceLoader.exists(PATH):
        return null
    var scene := load(PATH) as PackedScene
    if scene == null:
        return null
    var car := Node3D.new()
    car.add_to_group("police_car")
    var model := scene.instantiate() as Node3D
    model.rotation.y = PI          # model ka aage +Z hai
    model.scale = Vector3.ONE * SIZE
    car.add_child(model)
    car.set_meta("red", _lamp(car, 0.3, Color(1.0, 0.05, 0.05)))
    car.set_meta("blue", _lamp(car, -0.3, Color(0.1, 0.3, 1.0)))
    var me = load("res://police_car.gd").new()
    me.call("_find", model)
    car.add_child(me)
    return car


# chhat wali batti ke upar chamak (model mein x ulta hai kyunke ghumaya gaya)
static func _lamp(car: Node3D, x: float, color: Color) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = Vector3(0.42, 0.07, 0.18)
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    bm.material = m
    mi.mesh = bm
    mi.position = Vector3(-x, 1.6, 0.42) * SIZE
    car.add_child(mi)
    return mi


func _find(n: Node) -> void:
    if n is Node3D and str(n.name).begins_with("Wheel_"):
        wheels.append({"node": n, "base": (n as Node3D).basis, "side": signf((n as Node3D).basis.x.x)})
    for c in n.get_children():
        _find(c)


func _process(delta: float) -> void:
    var car := get_parent() as Node3D
    var moved := car.global_position - last
    last = car.global_position
    var dist := moved.length()
    if dist > 3.0 or delta <= 0.0:    # duniya khiski ya gaari abhi bani
        return
    spin = fmod(spin + dist / 0.32, TAU)
    for w in wheels:
        var base: Basis = w["base"]
        var node: Node3D = w["node"]
        node.basis = base.orthonormalized() * Basis(Vector3.RIGHT, spin * float(w["side"]))
