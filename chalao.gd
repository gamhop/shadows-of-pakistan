extends CanvasLayer

# Kisi chalne wali cheez (kamre, tank, ramp) ke paas jao to CHALAO button aata hai.
# Dabane par us ki saari harkaton ki chhoti si list khulti hai.

const NEAR := 3.5
const REPEAT := ["Flicker", "Burns", "Fountain", "Fan ", "Butterflies", "Spins", "Lights Run", "Lights Flash", "Swings", "Flags", "Beacon", "Drift"]

var main_node: Node
var btn: Button
var panel: ScrollContainer
var rows: VBoxContainer
var target: Node3D = null
var scan_t := 0.0


func _ready() -> void:
    main_node = get_parent()
    layer = 10
    btn = _button("CHALAO", Vector2(300, 80))
    add_child(btn)
    btn.anchor_left = 0.5
    btn.anchor_right = 0.5
    btn.offset_left = -150.0
    btn.offset_right = 150.0
    btn.offset_top = 180.0
    btn.offset_bottom = 260.0
    btn.visible = false
    btn.pressed.connect(_toggle)

    panel = ScrollContainer.new()
    panel.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    panel.add_to_group("zoom_ruler")     # list par ungli phirane se camera na ghume
    add_child(panel)
    panel.anchor_left = 0.5
    panel.anchor_right = 0.5
    panel.offset_left = -240.0
    panel.offset_right = 240.0
    panel.offset_top = 270.0
    panel.offset_bottom = 690.0
    panel.visible = false
    rows = VBoxContainer.new()
    rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.add_child(rows)


func _button(text: String, size: Vector2) -> Button:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    b.custom_minimum_size = size
    b.add_theme_font_size_override("font_size", 28)
    b.mouse_filter = Control.MOUSE_FILTER_PASS
    return b


func _player_of(n: Node) -> AnimationPlayer:
    var found := n.find_children("*", "AnimationPlayer", true, false)
    return null if found.is_empty() else found[0] as AnimationPlayer


# model ka ghera (ek dafa naap kar yaad rakhte hain)
func _box_of(n: Node3D) -> AABB:
    if n.has_meta("box"):
        return n.get_meta("box")
    var out := AABB()
    var first := true
    var inv := n.global_transform.affine_inverse()
    for m in n.find_children("*", "MeshInstance3D", true, false):
        var mi := m as MeshInstance3D
        var one: AABB = (inv * mi.global_transform) * mi.get_aabb()
        out = one if first else out.merge(one)
        first = false
    n.set_meta("box", out)
    return out


func _find() -> Node3D:
    var player := main_node.get("player") as Node3D
    if player == null:
        return null
    var best: Node3D = null
    var best_d := NEAR
    for x in get_tree().get_nodes_in_group("chalao"):
        var n := x as Node3D
        if n == null or not n.is_inside_tree():
            continue
        var box := _box_of(n)
        var lp: Vector3 = n.to_local(player.global_position)
        var dx := maxf(maxf(box.position.x - lp.x, lp.x - box.end.x), 0.0)
        var dz := maxf(maxf(box.position.z - lp.z, lp.z - box.end.z), 0.0)
        var dist := Vector2(dx, dz).length() * n.global_transform.basis.get_scale().x
        # ek se zyada andar hon to jis ka markaz qareeb ho
        dist += n.to_global(box.get_center()).distance_to(player.global_position) * 0.01
        if dist < best_d:
            best_d = dist
            best = n
    return best


func _process(delta: float) -> void:
    scan_t -= delta
    if scan_t > 0.0:
        return
    scan_t = 0.25
    var found := _find()
    if found != target or (target != null and not is_instance_valid(target)):
        target = found
        panel.visible = false
    btn.visible = target != null and _player_of(target) != null
    if not btn.visible:
        panel.visible = false


func _toggle() -> void:
    panel.visible = not panel.visible
    if not panel.visible or target == null or not is_instance_valid(target):
        return
    for c in rows.get_children():
        c.queue_free()
    var ap := _player_of(target)
    var stop := _button("ROKO", Vector2(0, 66))
    stop.pressed.connect(_stop)
    rows.add_child(stop)
    for a in ap.get_animation_list():
        var title := String(a)
        # demo gaari hata di gayi hai, aur khari gaari par chalne wali harkat ka faida nahi
        if title == "RESET" or title.begins_with("Car ") or title.begins_with("Drive ") or title.begins_with("Turn "):
            continue
        var b := _button(title, Vector2(0, 66))
        b.pressed.connect(_play.bind(title))
        rows.add_child(b)


func _play(title: String) -> void:
    if target == null or not is_instance_valid(target):
        return
    var ap := _player_of(target)
    var anim := ap.get_animation(title)
    for word in REPEAT:
        if title.contains(word):
            anim.loop_mode = Animation.LOOP_LINEAR
    ap.stop()
    ap.play(title)


func _stop() -> void:
    if target and is_instance_valid(target):
        _player_of(target).pause()
