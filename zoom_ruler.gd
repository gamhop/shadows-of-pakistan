extends Control

# Right side ka zoom ruler: upar kheenchein zoom in, neeche zoom out

var gun: Node
var finger := -1
var value := 0.0:
    set(v):
        value = clampf(v, 0.0, 1.0)
        queue_redraw()


func _ready() -> void:
    add_to_group("zoom_ruler")
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    anchor_left = 1.0
    anchor_right = 1.0
    offset_left = -120.0
    offset_right = -20.0
    offset_top = 410.0
    offset_bottom = 710.0


func _input(event: InputEvent) -> void:
    if not is_visible_in_tree() or not get_parent().get_parent().visible:
        finger = -1
        return
    if event is InputEventScreenTouch:
        if event.pressed and finger == -1 and get_global_rect().has_point(event.position):
            finger = event.index
            _move(event.position.y)
            get_viewport().set_input_as_handled()
        elif not event.pressed and event.index == finger:
            finger = -1
            get_viewport().set_input_as_handled()
    elif event is InputEventScreenDrag and event.index == finger:
        _move(event.position.y)
        get_viewport().set_input_as_handled()


func _move(y: float) -> void:
    var r := get_global_rect()
    var v := 1.0 - (y - r.position.y - 30.0) / (r.size.y - 60.0)
    value = 0.0 if v < 0.08 else v
    if value > 0.0 and gun:
        gun.main_node.set("run_on", false)


func _draw() -> void:
    var h := size.y - 60.0
    var x := size.x * 0.5
    draw_rect(Rect2(x - 28.0, 0.0, 56.0, size.y), Color(0, 0, 0, 0.35))
    for i in 11:
        var y := 30.0 + h * i / 10.0
        var w := 22.0 if i % 5 == 0 else 12.0
        draw_line(Vector2(x - w, y), Vector2(x + w, y), Color(1, 1, 1, 0.7), 2.0)
    var knob := 30.0 + h * (1.0 - value)
    draw_rect(Rect2(x - 34.0, knob - 7.0, 68.0, 14.0), Color(1.0, 0.8, 0.2))
    var font := get_theme_default_font()
    draw_string(font, Vector2(x - 10.0, 24.0), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 32)
    draw_string(font, Vector2(x - 7.0, size.y - 6.0), "-", HORIZONTAL_ALIGNMENT_LEFT, -1, 32)
