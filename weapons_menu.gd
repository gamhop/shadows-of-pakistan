extends CanvasLayer

# BANDOOK button: tamam hathiyar ek list mein. Naya hathiyar showroom.gd ke WEAPONS
# mein daalein to yahan khud aa jayega.

const Showroom := preload("res://showroom.gd")

var main_node: Node
var btn: Button
var panel: PanelContainer
var rows: VBoxContainer
var note: Label
var tag: Label
var rifle_pic: Texture2D
var rocket_pic: Texture2D


func _ready() -> void:
    layer = 10
    main_node = get_parent()
    var root := Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    btn = _button("BANDOOK", _toggle)
    root.add_child(btn)
    btn.anchor_left = 1.0
    btn.anchor_right = 1.0
    btn.offset_left = -330.0
    btn.offset_right = -30.0
    btn.offset_top = 260.0
    btn.offset_bottom = 390.0

    rifle_pic = _make_pic("res://assets/models/rifle.glb")
    rocket_pic = _make_pic("res://assets/models/rocket_launcher.glb")

    tag = Label.new()
    tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
    tag.size = Vector2(400, 30)
    tag.add_theme_font_size_override("font_size", 22)
    tag.add_theme_constant_override("outline_size", 6)
    tag.add_theme_color_override("font_outline_color", Color.BLACK)
    root.add_child(tag)

    panel = PanelContainer.new()
    panel.visible = false
    root.add_child(panel)
    panel.anchor_left = 0.5
    panel.anchor_right = 0.5
    panel.offset_left = -330.0
    panel.offset_right = 330.0
    panel.offset_top = 130.0
    panel.offset_bottom = 700.0
    var box := VBoxContainer.new()
    panel.add_child(box)
    note = Label.new()
    note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(note)
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    box.add_child(scroll)
    rows = VBoxContainer.new()
    rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(rows)


# 3D model ko side se "photo" le kar button ki tasveer banao
func _make_pic(path: String) -> Texture2D:
    if not ResourceLoader.exists(path):
        return null
    var view := SubViewport.new()
    view.size = Vector2i(384, 192)
    view.own_world_3d = true
    view.transparent_bg = true
    add_child(view)
    var model := (load(path) as PackedScene).instantiate() as Node3D
    view.add_child(model)
    var box := AABB()
    var first := true
    for m in model.find_children("*", "MeshInstance3D", true, false):
        var one: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
        box = one if first else box.merge(one)
        first = false
    var mid := box.get_center()
    var reach := box.size.length() + 1.0
    var cam := Camera3D.new()
    cam.projection = Camera3D.PROJECTION_ORTHOGONAL
    cam.size = maxf(box.size.y, maxf(box.size.x, box.size.z) / 2.0) * 1.1
    view.add_child(cam)
    var side := Vector3.RIGHT if box.size.z >= box.size.x else Vector3.BACK
    cam.look_at_from_position(mid + side * reach, mid)
    cam.near = 0.001
    var sun := DirectionalLight3D.new()
    view.add_child(sun)
    sun.look_at_from_position(mid + (side + Vector3.UP) * reach, mid)
    var env := Environment.new()
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.7, 0.7, 0.7)
    cam.environment = env
    view.render_target_update_mode = SubViewport.UPDATE_ONCE
    return view.get_texture()


func _with_pic(b: Button, pic: Texture2D) -> void:
    b.icon = pic
    b.expand_icon = true


func _button(text: String, cb: Callable) -> Button:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    b.clip_text = true
    b.custom_minimum_size = Vector2(0, 84)
    b.add_theme_font_size_override("font_size", 28)
    b.pressed.connect(cb)
    return b


func _rocket() -> Node:
    return get_tree().get_first_node_in_group("rocket")


func _rocket_on() -> bool:
    var r := _rocket()
    return r != null and bool(r.get("on"))


func _current() -> String:
    if _rocket_on():
        return "Rocket Launcher"
    var eco = main_node.get("economy")
    if eco == null:
        return "BANDOOK"
    return str(Showroom.WEAPONS[clampi(int(eco.get("weapon")), 0, Showroom.WEAPONS.size() - 1)]["name"])


func _toggle() -> void:
    panel.visible = not panel.visible
    if panel.visible:
        _fill()


func _fill() -> void:
    for c in rows.get_children():
        c.queue_free()
    note.text = "Hathiyar chunein (upar neeche kheenchein)"
    var eco = main_node.get("economy")
    var owned: Array = eco.get("weapons_owned") if eco else [0]
    var now := _current()
    for i in Showroom.WEAPONS.size():
        var w: Dictionary = Showroom.WEAPONS[i]
        var t := str(w["name"])
        if not owned.has(i):
            t += "   (band: Rs %d)" % int(w["price"])
        elif t == now:
            t = "> " + t + " <"
        _row(t, _pick.bind(i), rifle_pic)
    var r := _rocket()
    if r and r.call("ready_ok"):
        _row("> Rocket Launcher <" if _rocket_on() else "Rocket Launcher", _pick_rocket, rocket_pic)


func _row(text: String, cb: Callable, pic: Texture2D) -> void:
    var b := _button(text, cb)
    _with_pic(b, pic)
    b.custom_minimum_size = Vector2(0, 110)
    b.mouse_filter = Control.MOUSE_FILTER_PASS
    rows.add_child(b)


func _pick(i: int) -> void:
    var eco = main_node.get("economy")
    if eco == null:
        return
    if not (eco.get("weapons_owned") as Array).has(i):
        note.text = "Yeh pehle showroom se khareedein"
        return
    if _rocket_on():
        _rocket().call("toggle")
    var gun := get_tree().get_first_node_in_group("gun")
    if gun and gun.get("holstered"):
        gun.call("_on_holster")
    if int(eco.get("weapon")) != i:
        eco.set("weapon", i)
        eco.call("save_game")
        main_node.get("showroom").call("apply_weapon")
    panel.visible = false


func _pick_rocket() -> void:
    if not _rocket_on():
        _rocket().call("toggle")
    panel.visible = false


func _process(_delta: float) -> void:
    var driving := bool(main_node.get("driving"))
    var shown := not driving and not get_tree().paused
    btn.visible = shown
    tag.visible = false
    if not shown:
        panel.visible = false
        return
    var name_now := _current()
    var pic: Texture2D = rocket_pic if _rocket_on() else rifle_pic
    btn.text = "" if pic else name_now
    _with_pic(btn, pic)
    tag.text = name_now
    var combat = main_node.get("combat")
    if combat:
        var at: Vector2 = combat.call("_aim_point")
        tag.position = at + Vector2(-200.0, 40.0)
