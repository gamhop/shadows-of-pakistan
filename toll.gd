extends Node3D

# Toll plaza: har highway par ek. Gaari guzre to barrier uthta hai aur toll katta hai.
const Roads := preload("res://roads.gd")
const FEE := 100

var main_node: Node
var plazas: Array = []      # [node, map jagah, rukh, barriers, pichla aage-peeche]


func _ready() -> void:
    main_node = get_parent()
    var white := _mat(Color(0.92, 0.92, 0.9))
    var green := _mat(Color(0.05, 0.38, 0.18))
    var yellow := _mat(Color(0.95, 0.75, 0.05))
    var red := _mat(Color(0.8, 0.08, 0.05))
    var glass := _mat(Color(0.15, 0.25, 0.32))
    for i in Roads.HIGHWAYS.size():
        var info: Array = Roads.at(i, Roads.length(i) * 0.25)
        var dir: Vector3 = info[1]
        var p := Node3D.new()
        p.rotation.y = atan2(dir.x, dir.z)
        p.visible = false
        add_child(p)
        for x in [-5.6, 5.6]:
            _box(p, Vector3(0.5, 5.2, 0.5), Vector3(x, 2.6, 0), white, true)
        _box(p, Vector3(12.4, 0.4, 5.0), Vector3(0, 5.4, 0), white)
        _box(p, Vector3(12.5, 0.9, 5.1), Vector3(0, 6.0, 0), green)
        # beech mein cabin
        _box(p, Vector3(1.1, 0.25, 4.6), Vector3(0, 0.12, 0), yellow)
        _box(p, Vector3(0.9, 1.0, 1.8), Vector3(0, 0.75, 0), green, true)
        _box(p, Vector3(0.85, 0.8, 1.7), Vector3(0, 1.65, 0), glass)
        _box(p, Vector3(1.1, 0.15, 2.0), Vector3(0, 2.12, 0), white)
        var arms: Array = []
        for side in [-1.0, 1.0]:
            var pivot := Node3D.new()
            pivot.position = Vector3(0.55 * side, 1.05, 1.9 * side)
            p.add_child(pivot)
            for k in 8:
                _box(pivot, Vector3(0.55, 0.12, 0.1), Vector3((0.28 + 0.55 * k) * side, 0, 0), red if k % 2 == 0 else white)
            arms.append([pivot, side])
        for face in [1.0, -1.0]:
            var sign_text := Label3D.new()
            sign_text.text = "TOLL PLAZA   Rs %d" % FEE
            sign_text.font_size = 96
            sign_text.pixel_size = 0.007
            sign_text.position = Vector3(0, 6.0, 2.58 * face)
            sign_text.rotation.y = 0.0 if face > 0.0 else PI
            sign_text.double_sided = false
            p.add_child(sign_text)
        plazas.append([p, info[0], dir, arms, 0.0])


func _mat(c: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    m.roughness = 0.8
    return m


func _box(to: Node3D, size: Vector3, at: Vector3, mat: Material, solid := false) -> void:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    bm.material = mat
    mi.mesh = bm
    mi.position = at
    to.add_child(mi)
    if solid:
        var body := StaticBody3D.new()
        var shape := CollisionShape3D.new()
        var bs := BoxShape3D.new()
        bs.size = size
        shape.shape = bs
        body.add_child(shape)
        mi.add_child(body)


func _process(delta: float) -> void:
    var player := main_node.get("player") as Node3D
    if player == null:
        return
    for z in plazas:
        var p: Node3D = z[0]
        p.position = (z[1] as Vector3) - Roads.offset()
        var rel := player.global_position - p.position
        p.visible = Vector2(rel.x, rel.z).length() < 400.0
        if not p.visible:
            z[4] = 0.0
            continue
        var dir: Vector3 = z[2]
        var along := rel.dot(dir)
        var across := rel.x * dir.z - rel.z * dir.x
        var near := false
        for v in get_tree().get_nodes_in_group("vehicles"):
            var car := v as Node3D
            if car and car.global_position.distance_to(p.position) < 14.0:
                near = true
                break
        for arm in z[3]:
            var pivot: Node3D = arm[0]
            pivot.rotation.z = move_toward(pivot.rotation.z, (1.45 if near else 0.0) * float(arm[1]), 3.0 * delta)
        var before: float = z[4]
        z[4] = along
        if bool(main_node.get("driving")) and before * along < 0.0 and absf(before) < 20.0 and absf(across) < 6.0:
            _pay()


func _pay() -> void:
    var car = main_node.get("drive").get("car")
    var msg := "Toll paid: Rs %d" % FEE
    if car != null and car.has_meta("ambulance"):
        msg = "Ambulance: no toll"
    else:
        var eco = main_node.get("economy")
        if eco == null or not eco.call("spend", FEE):
            msg = "Not enough money. Toll waived"
    var sv = main_node.get("survival")
    if sv:
        sv.call("_show_toast", msg)
