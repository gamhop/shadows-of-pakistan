extends Node

# camera kisi cheez ke andar ho to woh cheez chhup jaye (andar ka hissa na dikhe),
# aur hero logon ke aar paar na guzre

var main_node: Node
var hidden: Array = []    # sirf jo yahan se chhupaye


func _ready() -> void:
    main_node = get_parent()


func _people() -> Array:
    return get_tree().get_nodes_in_group("civil") + get_tree().get_nodes_in_group("insaan")


func _physics_process(_delta: float) -> void:
    var player := main_node.get("player") as CharacterBody3D
    if player == null or main_node.get("driving") or main_node.get("dying"):
        return
    if Vector2(player.velocity.x, player.velocity.z).length() < 0.1:
        return
    var push := Vector3.ZERO
    for n in _people():
        var p := n as Node3D
        if p == null or p.get("dead"):
            continue
        var to := player.global_position - p.global_position
        if absf(to.y) > 1.5:
            continue
        to.y = 0.0
        var d := to.length()
        if d > 0.01 and d < 0.7:
            push += to / d * (0.7 - d)
    if push != Vector3.ZERO:
        player.move_and_collide(push.limit_length(0.3))


func _process(_delta: float) -> void:
    var cam := main_node.get("cam") as Camera3D
    var player := main_node.get("player") as Node3D
    if cam == null or player == null:
        return
    var at := cam.global_position
    var gun := get_tree().get_first_node_in_group("gun")
    var scoped := gun != null and bool(gun.get("scoped"))
    var now: Array = []

    if not scoped and at.distance_to(player.global_position + Vector3(0, 1.5, 0)) < 1.1:
        now.append(player)
    for n in _people():
        var p := n as Node3D
        if p == null:
            continue
        var rel := at - p.global_position
        if Vector2(rel.x, rel.z).length() < 0.75 and rel.y > -0.3 and rel.y < 2.2:
            now.append(p)
    for n in get_tree().get_nodes_in_group("vehicles"):
        var v := n as Node3D
        if v == null:
            continue
        var s: Vector3 = v.get("size")
        if _inside(v, at, s):
            now.append(v)
    for n in get_tree().get_nodes_in_group("police_car"):
        var v := n as Node3D
        if v and _inside(v, at, Vector3(1.9, 1.7, 4.3)):
            now.append(v)

    for n in hidden:
        if is_instance_valid(n) and not now.has(n) and not (n == player and scoped):
            n.visible = true
    var keep: Array = []
    for n in now:
        if hidden.has(n) or n.visible:
            n.visible = false
            keep.append(n)
    hidden = keep


func _inside(v: Node3D, at: Vector3, s: Vector3) -> bool:
    var l := v.global_transform.affine_inverse() * at
    return absf(l.x) < s.x / 2.0 + 0.25 and absf(l.z) < s.z / 2.0 + 0.25 and l.y > -0.2 and l.y < s.y + 0.25
