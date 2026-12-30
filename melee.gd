extends CanvasLayer

# Hero ka MUKKA aur LAAT (haddiyan yahin se hilti hain, model mein ye animation nahi)

const Pose := preload("res://pose.gd")
const PUNCH := {"time": 0.30, "hit": 0.13, "damage": 25.0, "range": 1.9}
const KICK := {"time": 0.50, "hit": 0.25, "damage": 40.0, "range": 2.3}

var main_node: Node
var root: Control
var skel: Skeleton3D
var pose: RefCounted
var kind := ""
var t := 0.0
var done := true
var clip := false
var punch_alt := false
var draw_again := false


func _ready() -> void:
    layer = 9
    process_priority = 11      # animation aur rifle ke baad
    main_node = get_parent()
    root = Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _button("PUNCH", -380.0, _start.bind("punch"))
    _button("KICK", -260.0, _start.bind("kick"))


func _button(text: String, y: float, cb: Callable) -> void:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size", 36)
    root.add_child(b)
    b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
    b.offset_left = 640.0
    b.offset_right = 850.0
    b.offset_top = y
    b.offset_bottom = y + 100.0
    b.pressed.connect(cb)


func _find_skel(n: Node) -> Skeleton3D:
    if n is Skeleton3D:
        return n
    for c in n.get_children():
        var r := _find_skel(c)
        if r:
            return r
    return null


func _start(what: String) -> void:
    if kind != "" or bool(main_node.get("driving")) or bool(main_node.get("dying")):
        return
    if skel == null:
        var avatar := main_node.get("avatar") as Node3D
        if avatar:
            skel = _find_skel(avatar)
        if skel == null:
            return
        pose = Pose.new(skel)
    # mukka khali haath se: rifle pehle kandhe par
    var gun := get_tree().get_first_node_in_group("gun")
    if what == "punch" and gun and not gun.get("holstered"):
        gun.call("_on_holster")
        draw_again = true
    kind = what
    t = 0.0
    done = false
    clip = false
    var av := main_node.get("avatar") as Node3D
    # laat code se: poori tang seedhi hoti hai (model wali sirf ghutna uthati thi)
    if what == "punch" and av and av.has_method("act"):
        var key := what
        if what == "punch":
            if punch_alt:
                key = "punch_l"
            punch_alt = not punch_alt
        clip = bool(av.call("act", key, 1.5))


func _process(delta: float) -> void:
    root.visible = not bool(main_node.get("driving")) and not get_tree().paused
    if kind == "":
        return
    var player := main_node.get("player") as Node3D
    var spec: Dictionary = PUNCH if kind == "punch" else KICK
    t += delta
    player.rotation.y = main_node.get("cam_yaw")
    if not clip:
        var k := sin(PI * clampf(t / float(spec["time"]), 0.0, 1.0))
        if kind == "punch":
            pose.punch(player.global_transform.basis, k)
        else:
            pose.full_kick(player.global_transform.basis, t / float(spec["time"]))
    if not done and t >= float(spec["hit"]):
        done = true
        _hit(spec)
    if t >= float(spec["time"]):
        if not clip:
            pose.rest(kind)
        kind = ""
        if draw_again:
            draw_again = false
            var gun := get_tree().get_first_node_in_group("gun")
            if gun and gun.get("holstered"):
                gun.call("_on_holster")


func _hit(spec: Dictionary) -> void:
    var combat = main_node.get("combat")
    var player := main_node.get("player") as Node3D
    if combat == null or player == null:
        return
    var holder = combat.get("holder")
    if holder == null or not is_instance_valid(holder):
        return
    var fwd := -player.global_transform.basis.z
    for n in holder.get_children():
        var e := n as Node3D
        if e == null or not e.has_method("take_damage") or e.get("dead"):
            continue
        var to_e := e.global_position - player.global_position
        to_e.y = 0.0
        if to_e.length() > float(spec["range"]) or fwd.dot(to_e.normalized()) < 0.3:
            continue
        e.call("take_damage", float(spec["damage"]), e.global_position + Vector3(0, 1.2, 0), fwd, false)
        e.set("knock", fwd * (4.2 if kind == "punch" else 8.0))
        e.set("stagger", 0.35 if kind == "punch" else 0.6)
        e.set("flinch", 1.0)
        var sv = main_node.get("survival")
        if sv:
            sv.call("add_shake", 0.8 if kind == "punch" else 1.2)
        var au := get_tree().get_first_node_in_group("audio")
        if au:
            au.call("play2d", "punch", 0.0)
        Input.vibrate_handheld(50)
        return
