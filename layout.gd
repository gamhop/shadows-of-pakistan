extends CanvasLayer
# HUD editor: drag the on-screen buttons, then Save. Offsets are stored per button.

const PATH := "user://layout.cfg"
# id: [label, anchor (0..1), position from anchor, radius]
const ITEMS := {
    "move": ["MOVE", Vector2(0, 1), Vector2(230, -230), 110.0],
    "fire": ["FIRE", Vector2(1, 1), Vector2(-240, -230), 90.0],
    "run": ["RUN", Vector2(1, 1), Vector2(-190, -450), 58.0],
    "gun": ["GUN", Vector2(1, 1), Vector2(-190, -625), 58.0],
    "punch": ["PUNCH", Vector2(1, 1), Vector2(-500, -470), 52.0],
    "kick": ["KICK", Vector2(1, 1), Vector2(-350, -470), 52.0],
}

static var saved: Dictionary = {}
static var loaded := false

var draft: Dictionary = {}
var held := {}            # finger -> button id
var canvas: Control


static func off(id: String) -> Vector2:
    if not loaded:
        loaded = true
        var cfg := ConfigFile.new()
        if cfg.load(PATH) == OK:
            for k in ITEMS:
                saved[k] = cfg.get_value("hud", k, Vector2.ZERO)
    return saved.get(id, Vector2.ZERO)


func _ready() -> void:
    layer = 100
    process_mode = Node.PROCESS_MODE_ALWAYS
    for k in ITEMS:
        draft[k] = off(k)
    canvas = Control.new()
    add_child(canvas)
    canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    canvas.draw.connect(_draw_canvas)
    var bar := HBoxContainer.new()
    bar.add_theme_constant_override("separation", 24)
    canvas.add_child(bar)
    for item in [["SAVE", _save], ["RESET", _reset], ["CANCEL", _done]]:
        var b := Button.new()
        b.text = item[0]
        b.custom_minimum_size = Vector2(220, 80)
        b.add_theme_font_size_override("font_size", 34)
        b.pressed.connect(item[1])
        bar.add_child(b)
    bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
    bar.offset_top = 40.0


func _center(id: String) -> Vector2:
    var vp := get_viewport().get_visible_rect().size
    var it: Array = ITEMS[id]
    var at: Vector2 = vp * (it[1] as Vector2) + (it[2] as Vector2) + (draft[id] as Vector2)
    if id == "move" and bool(Engine.get_meta("walk_right", false)):
        at.x += vp.x - 700.0    # right side default
    return at


func _draw_canvas() -> void:
    var vp := get_viewport().get_visible_rect().size
    canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.04, 0.07, 0.82))
    var font := ThemeDB.fallback_font
    canvas.draw_string(font, Vector2(0, 180), "Drag a button to move it", HORIZONTAL_ALIGNMENT_CENTER, vp.x, 34)
    for id in ITEMS:
        var c := _center(id)
        var r: float = ITEMS[id][3]
        var on: bool = held.values().has(id)
        canvas.draw_circle(c, r, Color(1.0, 0.6, 0.15, 0.55) if on else Color(1, 1, 1, 0.14))
        canvas.draw_arc(c, r, 0.0, TAU, 48, Color.WHITE, 3.0, true)
        canvas.draw_string(font, c + Vector2(-r, 10), ITEMS[id][0], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 28)


func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if not event.pressed:
            held.erase(event.index)
        else:
            for id in ITEMS:
                if event.position.distance_to(_center(id)) <= float(ITEMS[id][3]):
                    held[event.index] = id
                    break
        canvas.queue_redraw()
    elif event is InputEventScreenDrag and held.has(event.index):
        var id: String = held[event.index]
        var vp := get_viewport().get_visible_rect().size
        var r: float = ITEMS[id][3]
        var now := _center(id)
        draft[id] += (now + event.relative).clamp(Vector2(r, r), vp - Vector2(r, r)) - now
        canvas.queue_redraw()


func _save() -> void:
    var cfg := ConfigFile.new()
    for k in ITEMS:
        saved[k] = draft[k]
        cfg.set_value("hud", k, draft[k])
    cfg.save(PATH)
    _done()


func _reset() -> void:
    for k in ITEMS:
        draft[k] = Vector2.ZERO
    canvas.queue_redraw()


func _done() -> void:
    get_tree().paused = false
    queue_free()
