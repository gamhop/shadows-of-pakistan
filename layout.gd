extends CanvasLayer
# HUD editor: drag the on-screen buttons, then Save. Offsets are stored per button.

const PATH := "user://layout.cfg"
# id: [label, anchor (0..1), position from anchor, radius]
const WALK := {
    "move": ["MOVE", Vector2(0, 1), Vector2(230, -230), 110.0],
    "fire": ["FIRE", Vector2(1, 1), Vector2(-240, -230), 90.0],
    "run": ["RUN", Vector2(1, 1), Vector2(-190, -450), 58.0],
    "gun": ["GUN", Vector2(1, 1), Vector2(-190, -625), 58.0],
    "punch": ["PUNCH", Vector2(1, 1), Vector2(-500, -470), 52.0],
    "kick": ["KICK", Vector2(1, 1), Vector2(-350, -470), 52.0],
    "enter": ["ENTER", Vector2(1, 1), Vector2(-425, -610), 55.0],
    "sit": ["SIT", Vector2(1, 1), Vector2(-650, -470), 52.0],
}
var mode_drive := false
var mode_btn: Button


# gaari ke buttons: Settings mein jo control chuna hai wohi dikhte hain
func _drive_items() -> Dictionary:
    var out := {
        "exit": ["EXIT", Vector2(1, 1), Vector2(-215, -610), 55.0],
        "horn": ["HORN", Vector2(1, 1), Vector2(-200, -480), 57.0],
        "cannon": ["CANNON", Vector2(1, 1), Vector2(-370, -480), 75.0],
        "aim": ["AIM", Vector2(1, 1), Vector2(-400, -650), 80.0],
    }
    var one := bool(Engine.get_meta("car_one", false))
    var side := int(Engine.get_meta("one_btn", 0)) if one else 0
    var drive_mode := int(Engine.get_meta("drive_mode", 1))
    var arrows := {"up": Vector2(0, -180), "down": Vector2(0, 180), "left": Vector2(-180, 0), "right": Vector2(180, 0)}
    if side > 0:
        var anchor := Vector2(1, 1) if side == 1 else Vector2(0, 1)
        var mid := Vector2(-340, -345) if side == 1 else Vector2(340, -345)
        for k in arrows:
            out["plus_" + k] = [str(k).to_upper(), anchor, mid + (arrows[k] as Vector2), 80.0]
    elif one:
        out["one"] = ["DRIVE", Vector2(1, 1), Vector2(-240, -230), 110.0]
    elif drive_mode == 2:
        out["wheel"] = ["WHEEL", Vector2(0, 1), Vector2(300, -260), 150.0]
        out["pedal_gas"] = ["GAS", Vector2(1, 1), Vector2(-150, -190), 70.0]
        out["brake"] = ["BRAKE", Vector2(1, 1), Vector2(-310, -170), 75.0]
        out["gear"] = ["D/R", Vector2(1, 1), Vector2(-480, -130), 60.0]
    elif drive_mode == 0:
        out["pad_left"] = ["LEFT", Vector2(0, 1), Vector2(175, -180), 80.0]
        out["pad_right"] = ["RIGHT", Vector2(0, 1), Vector2(425, -180), 80.0]
        out["pad_up"] = ["GAS", Vector2(1, 1), Vector2(-200, -190), 80.0]
        out["pad_down"] = ["BRAKE", Vector2(1, 1), Vector2(-520, -190), 80.0]
    else:
        out["steer"] = ["STEER", Vector2(0, 1), Vector2(300, -240), 110.0]
        out["gasstick"] = ["GAS", Vector2(1, 1), Vector2(-210, -210), 110.0]
    return out


func _items() -> Dictionary:
    return _drive_items() if mode_drive else WALK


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
            for k in (cfg.get_section_keys("hud") if cfg.has_section("hud") else PackedStringArray()):
                saved[k] = cfg.get_value("hud", k, Vector2.ZERO)
    return saved.get(id, Vector2.ZERO)


func _ready() -> void:
    layer = 100
    process_mode = Node.PROCESS_MODE_ALWAYS
    off("move")
    draft = saved.duplicate()
    var menu := get_parent()
    if menu and menu.get_parent():
        mode_drive = bool(menu.get_parent().get("driving"))
    canvas = Control.new()
    add_child(canvas)
    canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    canvas.draw.connect(_draw_canvas)
    var bar := HBoxContainer.new()
    bar.add_theme_constant_override("separation", 24)
    canvas.add_child(bar)
    mode_btn = Button.new()
    _skin(mode_btn, Color(0.13, 0.22, 0.38))
    mode_btn.custom_minimum_size = Vector2(360, 80)
    mode_btn.add_theme_font_size_override("font_size", 34)
    mode_btn.text = "MODE: " + ("DRIVING" if mode_drive else "ON FOOT")
    mode_btn.pressed.connect(_switch)
    bar.add_child(mode_btn)
    for item in [["SAVE", _save], ["RESET", _reset], ["CANCEL", _done]]:
        var b := Button.new()
        b.text = item[0]
        _skin(b, {"SAVE": Color(0.1, 0.5, 0.24), "RESET": Color(0.7, 0.45, 0.08), "CANCEL": Color(0.6, 0.2, 0.14)}[item[0]])
        b.custom_minimum_size = Vector2(220, 80)
        b.add_theme_font_size_override("font_size", 34)
        b.pressed.connect(item[1])
        bar.add_child(b)
    bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
    bar.offset_top = 40.0


func _skin(b: Button, color: Color) -> void:
    b.focus_mode = Control.FOCUS_NONE
    for st in ["normal", "hover", "pressed"]:
        var s := StyleBoxFlat.new()
        s.bg_color = color.lightened(0.25) if st == "pressed" else color
        s.border_color = Color(1, 1, 1, 0.35)
        s.set_border_width_all(2)
        s.set_corner_radius_all(40)
        b.add_theme_stylebox_override(st, s)


func _tint(id: String) -> Color:
    if id in ["fire", "cannon", "aim", "gun", "punch", "kick"]:
        return Color(0.93, 0.26, 0.2)       # ladai
    if id in ["move", "steer", "wheel", "one", "pad_left", "pad_right", "plus_left", "plus_right"]:
        return Color(0.2, 0.55, 0.95)       # chalna / mudna
    if id in ["gasstick", "pedal_gas", "pad_up", "plus_up", "run"]:
        return Color(0.18, 0.72, 0.36)      # raftar
    return Color(0.95, 0.62, 0.12)          # baqi


func _switch() -> void:
    mode_drive = not mode_drive
    mode_btn.text = "MODE: " + ("DRIVING" if mode_drive else "ON FOOT")
    held.clear()
    canvas.queue_redraw()


func _center(id: String) -> Vector2:
    var vp := get_viewport().get_visible_rect().size
    var it: Array = _items()[id]
    var at: Vector2 = vp * (it[1] as Vector2) + (it[2] as Vector2) + (draft.get(id, Vector2.ZERO) as Vector2)
    if id == "move" and bool(Engine.get_meta("walk_right", false)):
        at.x += vp.x - 700.0    # right side default
    return at


func _draw_canvas() -> void:
    var vp := get_viewport().get_visible_rect().size
    canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.04, 0.07, 0.82))
    var font := ThemeDB.fallback_font
    canvas.draw_string(font, Vector2(0, 180), "BUTTON LAYOUT  -  drag to move, then SAVE", HORIZONTAL_ALIGNMENT_CENTER, vp.x, 36, Color(1.0, 0.75, 0.3))
    var items := _items()
    for id in items:
        var c := _center(id)
        var r: float = items[id][3]
        var on: bool = held.values().has(id)
        var tint := _tint(id)
        canvas.draw_circle(c + Vector2(0, 6), r, Color(0, 0, 0, 0.35))
        canvas.draw_circle(c, r, Color(tint, 0.85 if on else 0.5))
        canvas.draw_arc(c, r, 0.0, TAU, 64, Color.WHITE if on else tint.lightened(0.5), 6.0 if on else 4.0, true)
        canvas.draw_string_outline(font, c + Vector2(-r, 10), items[id][0], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 28, 8, Color(0, 0, 0, 0.8))
        canvas.draw_string(font, c + Vector2(-r, 10), items[id][0], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 28)


func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if not event.pressed:
            held.erase(event.index)
        else:
            var items := _items()
            for id in items:
                if event.position.distance_to(_center(id)) <= float(items[id][3]):
                    held[event.index] = id
                    break
        canvas.queue_redraw()
    elif event is InputEventScreenDrag and held.has(event.index):
        var id: String = held[event.index]
        var vp := get_viewport().get_visible_rect().size
        var r: float = _items()[id][3]
        var now := _center(id)
        draft[id] = draft.get(id, Vector2.ZERO) + (now + event.relative).clamp(Vector2(r, r), vp - Vector2(r, r)) - now
        canvas.queue_redraw()


func _save() -> void:
    var cfg := ConfigFile.new()
    for k in draft:
        saved[k] = draft[k]
        cfg.set_value("hud", k, draft[k])
    cfg.save(PATH)
    _done()


func _reset() -> void:
    for k in _items():      # sirf isi mode ke buttons
        draft[k] = Vector2.ZERO
    canvas.queue_redraw()


func _done() -> void:
    get_tree().paused = false
    queue_free()
