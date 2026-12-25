extends CanvasLayer

# Saaf HUD: chhote gol buttons, chhota naqsha, poori screen nazar aaye.
# Baqi scripts ko nahi badalta; unke buttons aur drawing ko yahin se sajata hai.

const Districts := preload("res://districts.gd")
const Roads := preload("res://roads.gd")

const RADAR_SCALE := 0.72
const FIRE_R := 100.0
const RUN_R := 70.0

var main_node: Node
var reload_btn: Button
var hooked: Dictionary = {}
var menu_btn: Button           # sirf yahi dikhta hai; dabane par baqi gol ghere mein
var items: Dictionary = {}     # jagah (0..4) -> Button
var menu_left := 0.0           # itni der baad menu khud band
var rocket_btn: Button
var cross_left := 0.0          # goli ke baad itni der crosshair rahe

const HUB := Vector2(-470, -300)   # neeche daayen kone se
const HUB_R := 190.0


func _ready() -> void:
    layer = 9
    process_mode = Node.PROCESS_MODE_ALWAYS
    process_priority = 50     # baqi sab ke baad
    main_node = get_parent()
    var root := Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    reload_btn = Button.new()
    reload_btn.text = "RELOAD"
    reload_btn.focus_mode = Control.FOCUS_NONE
    reload_btn.pressed.connect(_on_reload)
    root.add_child(reload_btn)
    _add_item(reload_btn, 1, 0.25)
    rocket_btn = Button.new()
    rocket_btn.text = "ROCKET"
    rocket_btn.focus_mode = Control.FOCUS_NONE
    rocket_btn.pressed.connect(_on_rocket)
    root.add_child(rocket_btn)
    _add_item(rocket_btn, 5, 0.25)
    menu_btn = Button.new()
    menu_btn.text = "GUN"
    menu_btn.focus_mode = Control.FOCUS_NONE
    menu_btn.pressed.connect(_on_menu)
    root.add_child(menu_btn)
    _round(menu_btn, HUB, 130.0, 30)


func _rocket() -> Node:
    return get_tree().get_first_node_in_group("rocket")


func _on_rocket() -> void:
    var rocket := _rocket()
    if rocket:
        rocket.call("toggle")


# ------------------------------------------------------------ gol menu
# stay: button dabane ke kitni der baad menu band ho (PUNCH/KICK bar bar daba sakein)
func _add_item(b: Button, slot: int, stay: float) -> void:
    var a := deg_to_rad(90.0 + slot * 40.0)
    _round(b, HUB + Vector2(cos(a), -sin(a)) * HUB_R, 120.0, 23 if slot == 2 else 27)
    b.visible = false
    b.pressed.connect(_on_item.bind(stay))
    items[slot] = b


func _on_menu() -> void:
    menu_left = 0.0 if menu_left > 0.0 else 5.0


func _on_item(stay: float) -> void:
    menu_left = stay


# ------------------------------------------------------------ saj dhaj
func _box(bg: Color, border: Color, radius: float) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.border_color = border
    s.set_border_width_all(3)
    s.set_corner_radius_all(int(radius))
    s.corner_detail = 16
    return s


func _skin(b: Button, radius: float, fs: int) -> void:
    var bg := Color(0.04, 0.06, 0.09, 0.38)
    var rim := Color(1, 1, 1, 0.5)
    for st in ["normal", "hover", "disabled"]:
        b.add_theme_stylebox_override(st, _box(bg, rim, radius))
    b.add_theme_stylebox_override("pressed", _box(Color(1.0, 0.6, 0.15, 0.7), Color.WHITE, radius))
    b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
    b.add_theme_font_size_override("font_size", fs)
    b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
    b.add_theme_constant_override("outline_size", 6)
    b.clip_text = true


# button ko anchor (0..1) ke hisaab se "at" par rakho (at = markaz)
func _place(b: Control, anchor: Vector2, at: Vector2, size: Vector2) -> void:
    b.custom_minimum_size = Vector2.ZERO
    b.anchor_left = anchor.x
    b.anchor_right = anchor.x
    b.anchor_top = anchor.y
    b.anchor_bottom = anchor.y
    b.offset_left = at.x - size.x / 2.0
    b.offset_right = at.x + size.x / 2.0
    b.offset_top = at.y - size.y / 2.0
    b.offset_bottom = at.y + size.y / 2.0


# neeche daayen kone se gol button
func _round(b: Button, at: Vector2, d: float, fs: int) -> void:
    _skin(b, d / 2.0, fs)
    _place(b, Vector2(1, 1), at, Vector2(d, d))


func _pill(b: Button, anchor: Vector2, at: Vector2, size: Vector2, fs: int) -> void:
    if not b.has_meta("hud_skin"):
        b.set_meta("hud_skin", true)
        _skin(b, size.y / 2.0, fs)
    _place(b, anchor, at, size)


func _part(file: String) -> Node:
    for c in main_node.get_children():
        var s: Script = c.get_script()
        if s and s.resource_path == "res://" + file:
            return c
    return null


func _buttons_in(n: Node, out: Array) -> void:
    for c in n.get_children():
        if c is Button:
            out.append(c)
        _buttons_in(c, out)


# kisi doosri script ki drawing ki jagah apni drawing lagao (ek dafa)
func _take_draw(key: String, on, obj: Node, method: String, mine: Callable) -> void:
    if hooked.has(key) or on == null:
        return
    var old := Callable(obj, method)
    if on.draw.is_connected(old):
        on.draw.disconnect(old)
    on.draw.connect(mine)
    hooked[key] = true


# ------------------------------------------------------------ har frame
func _process(delta: float) -> void:
    var paused := get_tree().paused
    var driving := bool(main_node.get("driving"))
    menu_left = 0.0 if driving or paused else maxf(menu_left - delta, 0.0)
    var shooter = main_node.get("combat")
    if shooter and int(shooter.get("fire_touch")) != -1 and not driving and not paused:
        cross_left = 1.2
    else:
        cross_left = 0.0 if driving else maxf(cross_left - delta, 0.0)
    menu_btn.visible = not driving and not paused
    menu_btn.text = "CLOSE" if menu_left > 0.0 else "GUN"

    var combat = main_node.get("combat")
    _take_draw("main", main_node.get("ui"), main_node, "_draw_ui", _draw_controls)
    if combat:
        _take_draw("combat", combat.get("ui"), combat, "_draw_ui", _draw_combat)
    var drive = main_node.get("drive")
    if drive:
        _take_draw("pad", drive.get("pad"), drive, "_draw_pad", _draw_pad)
        var enter = drive.get("btn")
        if enter:
            _pill(enter, Vector2(1, 1), Vector2(-430, -600), Vector2(210, 84), 32)

    _gun_buttons()
    _melee_buttons()
    for slot in items:
        var item: Button = items[slot]
        item.visible = menu_left > 0.0
    var rocket := _rocket()
    rocket_btn.text = "RIFLE" if rocket and rocket.get("on") else "ROCKET"
    if rocket == null or not rocket.call("ready_ok"):
        rocket_btn.visible = false
    _other_buttons()
    _radar()

    # FPS aur build ki line sirf tab jab game ruka ho (Settings)
    var info := _part("build_label.gd")
    if info and info.get("label"):
        info.get("label").visible = paused
    var settings := _part("settings_menu.gd")
    if settings:
        var fps = settings.get("fps_label")
        if fps:
            fps.modulate.a = 1.0 if paused else 0.0
        var gear = settings.get("gear")
        if gear:
            _pill(gear, Vector2(1, 0), Vector2(-150, 78), Vector2(190, 66), 28)


func _gun_buttons() -> void:
    var gun := get_tree().get_first_node_in_group("gun")
    if gun == null or gun.get("buttons") == null or hooked.has("gun"):
        return
    var aim = gun.get("aim_btn")
    var holster = gun.get("holster_btn")
    if aim == null or holster == null:
        return
    hooked["gun"] = true
    _add_item(aim, 0, 0.25)
    _add_item(holster, 2, 0.25)
    var list: Array = []
    _buttons_in(gun.get("buttons"), list)
    for b in list:
        if b.text == "INSPECT":
            b.visible = false
        elif b.text == "MELEE":
            b.visible = false
            if _part("melee.gd") == null:
                _add_item(b, 3, 1.5)


func _melee_buttons() -> void:
    var melee := _part("melee.gd")
    if melee == null or hooked.has("melee"):
        return
    var list: Array = []
    _buttons_in(melee, list)
    for b in list:
        if b.text == "MUKKA":
            b.text = "PUNCH"
            _add_item(b, 3, 1.5)
            hooked["melee"] = true
        elif b.text == "LAAT":
            b.text = "KICK"
            _add_item(b, 4, 1.5)


func _other_buttons() -> void:
    var showroom = main_node.get("showroom")
    if showroom and showroom.get("shop_btn"):
        _pill(showroom.get("shop_btn"), Vector2(0, 0), Vector2(150, 390), Vector2(230, 66), 26)
    var mission = _part("mission.gd")
    if mission:
        if mission.get("start_btn"):
            _pill(mission.get("start_btn"), Vector2(0, 0), Vector2(150, 470), Vector2(230, 66), 22)
        if mission.get("action_btn"):
            _pill(mission.get("action_btn"), Vector2(1, 1), Vector2(-160, -600), Vector2(230, 80), 28)
    var updater := _part("updater.gd")
    if updater and updater.get("btn"):
        var b: Button = updater.get("btn")
        _pill(b, Vector2(0.5, 0), Vector2(0, 60), Vector2(440, 64), 26)


func _radar() -> void:
    var map := _part("map.gd")
    if map == null:
        return
    var mini = map.get("mini")
    if mini:
        mini.scale = Vector2.ONE * RADAR_SCALE
        mini.position = Vector2(36, 30)
    var h = map.get("hud")
    if h:
        _take_draw("map", h, map, "_draw_hud", _draw_info)


# ------------------------------------------------------------ drawing
func _ring(on: Control, at: Vector2, r: float, fill: Color, rim: Color) -> void:
    on.draw_circle(at, r, fill)
    on.draw_arc(at, r, 0.0, TAU, 48, rim, 3.0, true)


func _word(on: Control, at: Vector2, t: String, fs: int, color: Color = Color.WHITE) -> void:
    var font := ThemeDB.fallback_font
    var from := at + Vector2(-150, fs * 0.36)
    on.draw_string_outline(font, from, t, HORIZONTAL_ALIGNMENT_CENTER, 300, fs, 6, Color(0, 0, 0, 0.85))
    on.draw_string(font, from, t, HORIZONTAL_ALIGNMENT_CENTER, 300, fs, color)


# joystick aur RUN
func _draw_controls() -> void:
    if bool(main_node.get("driving")):
        return
    var ui: Control = main_node.get("ui")
    var c: Vector2 = main_node.call("_stick_base")
    var stick: Vector2 = main_node.get("stick")
    var big: float = main_node.get("STICK_RADIUS") if main_node.get("STICK_RADIUS") != null else 140.0
    _ring(ui, c, big, Color(0.04, 0.06, 0.09, 0.2), Color(1, 1, 1, 0.35))
    _ring(ui, c + stick * big, 56.0, Color(1, 1, 1, 0.4), Color(1, 1, 1, 0.8))
    var r: Vector2 = main_node.call("_run_base")
    var on := bool(main_node.get("run_on"))
    _ring(ui, r, RUN_R, Color(1.0, 0.6, 0.15, 0.65) if on else Color(0.04, 0.06, 0.09, 0.38), Color(1, 1, 1, 0.5))
    _word(ui, r, "RUN", 32)


# crosshair, FIRE aur goliyan
func _draw_combat() -> void:
    var combat: Node = main_node.get("combat")
    var ui: Control = combat.get("ui")
    var vp := get_viewport().get_visible_rect().size
    if _crosshair_on():
        _draw_crosshair(combat, ui)

    if not bool(main_node.get("driving")):
        var fb: Vector2 = combat.call("_fire_base")
        var down := int(combat.get("fire_touch")) != -1
        _ring(ui, fb, FIRE_R, Color(0.9, 0.2, 0.15, 0.7) if down else Color(0.8, 0.15, 0.1, 0.38), Color(1, 1, 1, 0.65))
        _word(ui, fb + Vector2(0, -12), "FIRE", 40)
        var rocket := _rocket()
        var has_rocket: bool = rocket != null and bool(rocket.get("on"))
        var reloading := float(combat.get("reload_left")) > 0.0
        var t := "RELOADING" if reloading else "%d / %d" % [int(combat.get("ammo")), int(combat.get("w_mag"))]
        if has_rocket:
            t = "ROCKET %d" % int(rocket.get("left"))
        _word(ui, fb + Vector2(0, 36), t, 26, Color(1.0, 0.9, 0.4))
    var flash := float(combat.get("flash_t"))
    if flash > 0.0:
        ui.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.8, 0.0, 0.0, flash))


# crosshair sirf tab: FIRE daba ho (ya abhi chhora ho) ya AIM on ho
func _crosshair_on() -> bool:
    if bool(main_node.get("driving")):
        return false
    var rocket := _rocket()
    if rocket and rocket.get("on"):
        return true
    var gun := get_tree().get_first_node_in_group("gun")
    if gun and gun.get("holstered"):
        return false
    return cross_left > 0.0 or (gun != null and bool(gun.get("aiming")))


func _draw_crosshair(combat: Node, ui: Control) -> void:
    var c: Vector2 = combat.call("_aim_point")
    var cc := Color(1, 0.3, 0.3) if float(combat.get("hit_t")) > 0.0 else Color(1, 1, 1, 0.9)
    var head := float(combat.get("head_t"))
    if head > 0.0:
        cc = Color(1, 0.85, 0.1)
        var k := 1.0 + head / 0.25 * 0.3
        for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
            ui.draw_line(c + d * 30.0 * k, c + d * 16.0, cc, 4.0)
    for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
        ui.draw_line(c + d * 8.0, c + d * 22.0, cc, 3.0)


# gaari ke andar gol arrows (dabne ki jagah wahi purani bari hai)
func _draw_pad() -> void:
    var drive: Node = main_node.get("drive")
    var pad: Control = drive.get("pad")
    var state: Dictionary = drive.call("_pad_state")
    var zones: Dictionary = drive.call("_zones")
    var dirs := {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}
    for k in zones:
        var rect: Rect2 = zones[k]
        var at := rect.get_center()
        var on: bool = state[k]
        _ring(pad, at, 105.0, Color(1.0, 0.6, 0.15, 0.55) if on else Color(0.04, 0.06, 0.09, 0.3), Color(1, 1, 1, 0.45))
        var d: Vector2 = dirs[k]
        var side := Vector2(-d.y, d.x)
        pad.draw_colored_polygon(PackedVector2Array([at + d * 40.0, at - d * 24.0 + side * 36.0, at - d * 24.0 - side * 36.0]), Color(1, 1, 1, 0.85))


# upar daayen: waqt, paise, sehat, stars. Naqshe ke neeche: jagah ka naam
func _draw_info() -> void:
    var map := _part("map.gd")
    var h: Control = map.get("hud")
    var me: Array = map.call("_me")
    if not me.is_empty():
        var p: Vector2 = me[0]
        var city: int = map.call("_city_at", p)
        var names: Array = map.get("names")
        var head := ""
        if city >= 0:
            var at: Vector3 = Roads.CITY_POS[city]
            var zi: int = Districts.zone(int(floorf((p.x - at.x) / 65.0 + 0.5)), int(floorf((p.y - at.z) / 65.0 + 0.5)))
            head = "%s: %s" % [names[city], Districts.NAMES[city][zi]]
        elif str(map.get("last_city")) != "":
            head = "Aaye: " + str(map.get("last_city"))
        var base := Vector2(46, 30 + 360.0 * RADAR_SCALE + 28)
        map.call("_text", h, base, head, 22)
        if bool(map.get("has_dest")):
            map.call("_text", h, base + Vector2(0, 28), "Jana: %s  %.1f km" % [map.get("dest_name"), float(map.get("route_len")) / 1000.0], 21, Color(1.0, 0.9, 0.3))

    var right := h.size.x - 56.0
    var now := Time.get_time_dict_from_system()
    var line := "%02d:%02d" % [now["hour"], now["minute"]]
    var eco = main_node.get("economy")
    if eco:
        line += "   Rs " + str(eco.call("fmt", eco.get("money")))
    var w := ThemeDB.fallback_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
    map.call("_text", h, Vector2(right - w, 152), line, 30, Color(0.6, 1.0, 0.7))
    # sehat ki patti
    var hp := clampf(float(main_node.get("health")) / 100.0, 0.0, 1.0)
    h.draw_rect(Rect2(right - 240.0, 168, 240, 16), Color(0, 0, 0, 0.55))
    h.draw_rect(Rect2(right - 237.0, 171, 234.0 * hp, 10), Color(0.95, 0.25, 0.35))
    # stars sirf jab police peeche ho
    var wanted := int(Engine.get_meta("wanted", 0))
    if wanted > 0:
        for k in 6:
            var at2 := Vector2(right - 16.0 - (5 - k) * 38.0, 214.0)
            map.call("_star", h, at2, 17.0, Color.BLACK)
            map.call("_star", h, at2, 13.0, Color(1.0, 0.85, 0.2) if k < wanted else Color(0.35, 0.55, 0.75, 0.6))


func _on_reload() -> void:
    var combat: Node = main_node.get("combat")
    if combat == null:
        return
    if float(combat.get("reload_left")) > 0.0 or float(combat.get("empty_left")) > 0.0:
        return
    if int(combat.get("ammo")) >= int(combat.get("w_mag")):
        return
    var gun := get_tree().get_first_node_in_group("gun")
    if gun and gun.get("holstered"):
        gun.call("_on_holster")
    combat.set("reload_left", combat.get("RELOAD_TIME") if combat.get("RELOAD_TIME") != null else 1.8)
    var snd = combat.get("snd_click")
    if snd:
        snd.play()
