extends CanvasLayer

# Settings ke sath MISSION button: game ke saare kaam ek list mein.
const Roads := preload("res://roads.gd")
const RACE_AT := Vector3(32.5, 0, 32.5)     # race.gd ka pehla ghera

# naam, tareeqa
const LIST := [
    ["Taxi Driver", "Sit in the yellow taxi, pick up a passenger and drop them off."],
    ["Street Race", "Drive into the circle in a car or bike. 2 laps. Win Rs 1000, plus Rs 1000 for a new record."],
    ["Stunt Loop", "Drive fast into the loop on the east side of the plaza."],
    ["Cash Hunt", "Pick up cash and water bottles from the road."],
    ["Ambulance Rescue", "Sit in the ambulance, pick up patients and rush them to the hospital."],
    ["Survival Waves", "Enemies attack in waves. Stay alive and earn money."],
]

var main_node: Node
var btn: Button
var panel: Control
var where: Label
var rows: Array[Button] = []


func _ready() -> void:
    main_node = get_parent()
    layer = 11
    process_mode = Node.PROCESS_MODE_ALWAYS
    var root := Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    btn = _button("MISSIONS", Vector2(190, 66), Color(0.85, 0.5, 0.08))
    btn.pressed.connect(_open.bind(true))
    root.add_child(btn)

    panel = ColorRect.new()
    (panel as ColorRect).color = Color(0, 0, 0, 0.75)
    panel.visible = false
    root.add_child(panel)
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var center := CenterContainer.new()
    panel.add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 14)
    center.add_child(box)
    box.add_child(_label("MISSIONS", 46, Color(1.0, 0.75, 0.2)))
    for i in LIST.size():
        var b := _button(LIST[i][0], Vector2(820, 80), Color(0.13, 0.16, 0.22))
        b.pressed.connect(_pick.bind(i))
        box.add_child(b)
        rows.append(b)
    where = _label("Tap a mission", 30, Color.WHITE)
    where.custom_minimum_size = Vector2(820, 120)
    where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(where)
    var close := _button("Close", Vector2(400, 80), Color(0.6, 0.2, 0.14))
    close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    close.pressed.connect(_open.bind(false))
    box.add_child(close)


func _button(text: String, size: Vector2, color: Color) -> Button:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    b.custom_minimum_size = size
    b.add_theme_font_size_override("font_size", 30)
    for st in ["normal", "hover", "pressed"]:
        var s := StyleBoxFlat.new()
        s.bg_color = color.lightened(0.2) if st == "pressed" else color
        s.set_corner_radius_all(20)
        b.add_theme_stylebox_override(st, s)
    return b


func _label(text: String, size: int, color: Color) -> Label:
    var l := Label.new()
    l.text = text
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    return l


func _open(on: bool) -> void:
    panel.visible = on
    get_tree().paused = on


func _part(file: String) -> Node:
    for c in main_node.get_children():
        var sc: Script = c.get_script()
        if sc and sc.resource_path == "res://" + file:
            return c
    return null


func _pick(i: int) -> void:
    var text: String = LIST[i][1]
    var player := main_node.get("player") as Node3D
    if i == 1 and player:
        var d: Vector3 = RACE_AT - (player.global_position + Roads.offset())
        text += "\nThe race circle is %d m away." % int(Vector2(d.x, d.z).length())
    if i == 0:
        var taxi := _part("taxi.gd")
        if taxi:
            _open(false)
            taxi.call("_on_btn")     # OFF ho to shuru, ON ho to band
            return
    if LIST[i][0] == "Ambulance Rescue":
        var amb := _part("ambulance.gd")
        if amb:
            _open(false)
            if int(amb.get("state")) == 0:
                amb.set("was_in", false)    # andar baithe ho to kaam dobara shuru
                amb.call("call_vehicle")
            else:
                amb.call("_stop", "Ambulance job stopped")
            return
    if LIST[i][0] == "Survival Waves":
        var waves := _part("waves.gd")
        _open(false)
        if waves and not waves.is_queued_for_deletion():
            waves.call("stop")
        else:
            main_node.add_child(preload("res://waves.gd").new())
        return
    where.text = text


# Settings button ke theek saath raho
func _process(_delta: float) -> void:
    for pair in [[0, "taxi.gd"], [4, "ambulance.gd"]]:
        var job := _part(pair[1])
        if job and pair[0] < rows.size():
            var on := int(job.get("state")) != 0
            rows[pair[0]].text = "%s:  %s" % [LIST[pair[0]][0], "ON  (tap = OFF)" if on else "OFF  (tap = ON)"]
    if rows.size() > 5:
        var w := _part("waves.gd")
        rows[5].text = "%s:  %s" % [LIST[5][0], "ON  (tap = OFF)" if w else "OFF  (tap = ON)"]
    var settings := _part("settings_menu.gd")
    var gear: Button = settings.get("gear") if settings else null
    if gear:
        btn.position = gear.global_position + Vector2(gear.size.x + 16.0, 0.0)
        btn.size = Vector2(190, gear.size.y)
    btn.visible = not get_tree().paused
