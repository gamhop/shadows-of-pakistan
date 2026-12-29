extends CanvasLayer

# 1) har qism ki awaaz ka alag control (Settings > AWAAZ)  2) gaari ka HORN button

const SAVE := "user://sound.json"
const BUSES := [["Master", "All sounds"], ["Goli", "Gunfire and explosions"], ["Engine", "Vehicle engine"],
    ["Horn", "Horn and siren"], ["Log", "Footsteps, hits, buttons"], ["Mahaul", "Wind, traffic, birds"]]
const STEPS := [1.0, 0.75, 0.5, 0.25, 0.0]

var main_node: Node
var level: Dictionary = {}
var open_btn: Button
var menu: Control
var horn: Button
var finger := -1
var cool := 0.0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    layer = 12
    main_node = get_parent()
    for b in BUSES:
        if AudioServer.get_bus_index(b[0]) < 0:
            AudioServer.add_bus()
            AudioServer.set_bus_name(AudioServer.bus_count - 1, b[0])
    if FileAccess.file_exists(SAVE):
        var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
        if data is Dictionary:
            level = data
    for b in BUSES:
        _apply(b[0])
    get_tree().node_added.connect(_route)
    _route_all(get_tree().root)
    _build()


func _route_all(n: Node) -> void:
    _route(n)
    for c in n.get_children():
        _route_all(c)


# goli, rocket aur siren wale players ko un ke khaane mein daalo
func _route(n: Node) -> void:
    if not (n is AudioStreamPlayer or n is AudioStreamPlayer3D):
        return
    var p := n.get_parent()
    if p == null:
        return
    var sc: Script = p.get_script()
    var path := sc.resource_path if sc else ""
    if p.is_in_group("police_car"):
        n.set("bus", "Horn")
    elif path.get_file() in ["combat.gd", "soldier_rig.gd", "rocket.gd", "gun.gd"]:
        n.set("bus", "Goli")


func _apply(bus: String) -> void:
    var i := AudioServer.get_bus_index(bus)
    if i < 0:
        return
    var v := float(level.get(bus, 1.0))
    AudioServer.set_bus_mute(i, v <= 0.0)
    AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))


func _text(b: Array) -> String:
    var v := float(level.get(b[0], 1.0))
    return "%s:  %s" % [b[1], "OFF" if v <= 0.0 else "%d%%" % int(v * 100.0)]


func _cycle(b: Array, button: Button) -> void:
    var v := float(level.get(b[0], 1.0))
    var k := 0
    for i in STEPS.size():
        if is_equal_approx(STEPS[i], v):
            k = i
    level[b[0]] = STEPS[(k + 1) % STEPS.size()]
    _apply(b[0])
    button.text = _text(b)
    var f := FileAccess.open(SAVE, FileAccess.WRITE)
    if f:
        f.store_string(JSON.stringify(level))
        f.close()


func _button(text: String, height: float) -> Button:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    b.custom_minimum_size = Vector2(760, height)
    b.add_theme_font_size_override("font_size", 34)
    return b


func _build() -> void:
    menu = Control.new()
    menu.visible = false
    add_child(menu)
    menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var dim := ColorRect.new()
    dim.color = Color(0, 0, 0, 0.85)
    menu.add_child(dim)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var center := CenterContainer.new()
    menu.add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 14)
    center.add_child(box)
    for b in BUSES:
        var row := _button(_text(b), 90.0)
        row.pressed.connect(_cycle.bind(b, row))
        box.add_child(row)
    var back := _button("Back", 90.0)
    back.pressed.connect(func(): menu.visible = false)
    box.add_child(back)

    horn = Button.new()
    horn.text = "HORN"
    horn.focus_mode = Control.FOCUS_NONE
    horn.mouse_filter = Control.MOUSE_FILTER_IGNORE
    horn.add_theme_font_size_override("font_size", 34)
    add_child(horn)
    horn.anchor_left = 1.0
    horn.anchor_right = 1.0
    horn.anchor_top = 1.0
    horn.anchor_bottom = 1.0
    # daayen, gas wale teer (FIRE ki jagah) ke ooper
    horn.offset_left = -280.0
    horn.offset_right = -120.0
    horn.offset_top = -500.0
    horn.offset_bottom = -340.0
    horn.visible = false


# Settings ki list mein "SOUND" button jodo
func _attach() -> void:
    for c in main_node.get_children():
        var sc: Script = c.get_script()
        if sc and sc.resource_path == "res://settings_menu.gd" and c.get("btn_preset") != null:
            var first := c.get("btn_preset") as Button
            var list := first.get_parent()
            open_btn = _button("SOUND", 68.0)
            open_btn.pressed.connect(func(): menu.visible = true)
            list.add_child(open_btn)
            list.move_child(open_btn, first.get_index())


func _input(event: InputEvent) -> void:
    if horn == null or not horn.visible:
        finger = -1
        return
    if event is InputEventScreenTouch:
        if event.pressed and horn.get_global_rect().has_point(event.position):
            finger = event.index
            get_viewport().set_input_as_handled()
        elif not event.pressed and event.index == finger:
            finger = -1
            get_viewport().set_input_as_handled()


func _car() -> Node3D:
    if not bool(main_node.get("driving")):
        return null
    var drive = main_node.get("drive")
    if drive == null or not is_instance_valid(drive.get("car")):
        return null
    return drive.get("car") as Node3D


func _process(delta: float) -> void:
    if open_btn == null:
        _attach()
    if not get_tree().paused:
        menu.visible = false
    var car := _car()
    horn.visible = car != null and not get_tree().paused
    cool = maxf(cool - delta, 0.0)
    if horn.visible and finger != -1 and cool <= 0.0:
        cool = 0.7
        _honk(car)


func _honk(car: Node3D) -> void:
    var audio := get_tree().get_first_node_in_group("audio")
    if audio:
        audio.call("play3d", audio.call("horn_for", car), car.global_position + Vector3(0, 1.2, 0), 4.0)
    var front := -car.global_transform.basis.z
    for v in get_tree().get_nodes_in_group("vehicles"):
        var other := v as Node3D
        if other == null or other == car:
            continue
        var to := other.global_position - car.global_position
        var ahead := to.dot(front)
        if ahead > 0.0 and ahead < 30.0 and (to - front * ahead).length() < 6.0 \
                and (-other.global_transform.basis.z).dot(front) > 0.3:
            other.set("yield_t", 4.0)
