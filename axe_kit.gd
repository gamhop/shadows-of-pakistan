extends RefCounted

# Kulhariyan aur hathora (vinish.dev, CC BY 4.0): hero, dushman aur aam log sab yahin se lete hain.
# Model mein dasta X par hai, sir +X ki taraf, dhaar +Z ki taraf.
# "grip" = model mein haath ki jagah.

const KINDS := [
    {"name": "Double Axe", "path": "res://assets/models/axe_double.glb", "scale": 0.95, "grip": Vector3(-0.37, 0.022, 0.0), "damage": 70.0, "range": 2.4, "time": 0.7, "price": 10000},
    {"name": "Great Axe", "path": "res://assets/models/axe_great.glb", "scale": 0.85, "grip": Vector3(-0.62, 0.022, -0.072), "damage": 120.0, "range": 2.9, "time": 1.0, "price": 18000},
    {"name": "Bearded Axe", "path": "res://assets/models/axe_bearded.glb", "scale": 0.95, "grip": Vector3(-0.34, 0.017, -0.09), "damage": 55.0, "range": 2.2, "time": 0.55, "price": 6000},
    {"name": "Great Maul", "path": "res://assets/models/maul.glb", "scale": 0.95, "grip": Vector3(-0.5, 0.028, 0.0), "damage": 80.0, "range": 2.4, "time": 0.8, "price": 0},
]


# nayi kulhari; origin haath wali jagah par. far > 0 ho to us se door nazar nahi aati
static func make(kind: int, far: float = 0.0) -> Node3D:
    var spec: Dictionary = KINDS[kind]
    var path: String = spec["path"]
    if not ResourceLoader.exists(path):
        return null
    var scene := load(path) as PackedScene
    if scene == null:
        return null
    var holder := Node3D.new()
    var inner := scene.instantiate() as Node3D
    var grip: Vector3 = spec["grip"]
    inner.position = -grip
    holder.add_child(inner)
    holder.scale = Vector3.ONE * float(spec["scale"])
    if far > 0.0:
        for m in inner.find_children("*", "MeshInstance3D", true, false):
            (m as MeshInstance3D).visibility_range_end = far
    return holder


# haddiyon wale character (hero, dushman) ke daayen haath mein rakho
static func hold(axe: Node3D, kind: int, skel: Skeleton3D, facing: Basis) -> void:
    var hand := skel.find_bone("RightHand")
    var low := skel.find_bone("RightLowerArm")
    if hand < 0 or low < 0:
        return
    var at: Vector3 = skel.global_transform * skel.get_bone_global_pose(hand).origin
    var elbow: Vector3 = skel.global_transform * skel.get_bone_global_pose(low).origin
    var fore := (at - elbow).normalized()
    var right := facing.x.normalized()
    var h := right.cross(fore)
    if h.length() < 0.1:
        h = -facing.z
    h = (h.normalized() - fore * 0.25).normalized()
    var blade := (fore - h * fore.dot(h)).normalized()
    var b := Basis(h, blade.cross(h), blade)
    var s: float = KINDS[kind]["scale"]
    axe.global_transform = Transform3D(b.scaled(Vector3.ONE * s), at + fore * 0.07)


static func _dir(deg: float, facing: Basis) -> Vector3:
    var a := deg_to_rad(deg)
    return Vector3.DOWN * cos(a) + (-facing.z) * sin(a)


# waar: a = 0..1 (upar uthao, zor se neeche maaro, wapas)
static func swing(pose: RefCounted, facing: Basis, a: float) -> void:
    var w := 1.0
    var deg := 165.0
    var lean := 0.12
    if a < 0.4:
        w = smoothstep(0.0, 1.0, a / 0.4)
    elif a < 0.6:
        var k := (a - 0.4) / 0.2
        deg = lerpf(165.0, 40.0, k)
        lean = lerpf(0.12, -0.25, k)
    else:
        w = 1.0 - smoothstep(0.0, 1.0, (a - 0.6) / 0.4)
        deg = 40.0
        lean = -0.25
    pose.swing("Chest", facing.x, lean * w)
    pose.point("RightUpperArm", "RightLowerArm", _dir(deg, facing), w)
    pose.point("RightLowerArm", "RightHand", _dir(minf(deg + 12.0, 175.0), facing), w)


static func rest(pose: RefCounted) -> void:
    pose.rest("punch")
