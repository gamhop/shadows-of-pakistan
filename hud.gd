extends CanvasLayer

const Layout := preload("res://layout.gd")

# Saaf HUD: chhote gol buttons, chhota naqsha, poori screen nazar aaye.
# Baqi scripts ko nahi badalta; unke buttons aur drawing ko yahin se sajata hai.

const Districts := preload("res://districts.gd")
const Roads := preload("res://roads.gd")

const RADAR_SCALE := 0.55
const CORNER_SCALE := 0.75
const RADAR_TOP := 100.0     # upar Settings ka button
const FIRE_R := 80.0
const RUN_R := 58.0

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
    reload_btn.visible = false    # gun ke button hata diye
    rocket_btn = Button.new()
    rocket_btn.text = "ROCKET"
    rocket_btn.focus_mode = Control.FOCUS_NONE
    rocket_btn.pressed.connect(_on_rocket)
    root.add_child(rocket_btn)
    rocket_btn.visible = false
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
    menu_btn.visible = false
    menu_btn.text = "CLOSE" if menu_left > 0.0 else "GUN"

    var combat = main_node.get("combat")
    _take_draw("main", main_node.get("ui"), main_node, "_draw_ui", _draw_controls)
    if combat:
        _take_draw("combat", combat.get("ui"), combat, "_draw_ui", _draw_combat)
    var eco = main_node.get("economy")
    if eco:
        _take_draw("eco", eco.get("ui"), eco, "_draw_ui", _draw_nothing)
    var drive = main_node.get("drive")
    if drive:
        if drive.get("speed_label"):
            drive.get("speed_label").visible = false     # ab speedometer hai
        _take_draw("pad", drive.get("pad"), drive, "_draw_pad", _draw_pad)
        var enter = drive.get("btn")
        if enter:
            # EXIT / ENTER horn ke ooper (paidal: MUKKA LAAT ke ooper)
            var at := Vector2(-215, -610) + Layout.off("exit") if driving else Vector2(-425, -610) + Layout.off("enter")
            _pill(enter, Vector2(1, 1), at, Vector2(150, 66), 28)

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
        info.get("label").visible = false
    var settings := _part("settings_menu.gd")
    if settings:
        var fps = settings.get("fps_label")
        if fps:
            fps.modulate.a = 1.0
        var gear = settings.get("gear")
        if gear:
            _pill(gear, Vector2(0, 0), Vector2(131, 53), Vector2(190, 66), 28)


func _gun_buttons() -> void:
    var gun := get_tree().get_first_node_in_group("gun")
    if gun == null or gun.get("buttons") == null or hooked.has("gun"):
        return
    var list: Array = []
    _buttons_in(gun.get("buttons"), list)
    if list.is_empty():
        return
    hooked["gun"] = true
    for b in list:
        b.visible = false


# MUKKA aur LAAT: gol, horn wali jagah ke saamne (sirf paidal; gaari mein melee.gd chhupa deta hai)
# HORN: gol (sirf gaari mein)
func _melee_buttons() -> void:
    var melee := _part("melee.gd")
    if melee and melee.get("root"):
        var list: Array = []
        _buttons_in(melee.get("root"), list)
        for b in list:
            var x: float = -500.0 if b.text == "PUNCH" else -350.0
            var at := Vector2(x, -470) + Layout.off(b.text.to_lower())
            if not b.has_meta("hud_skin"):
                b.set_meta("hud_skin", true)
                _round(b, at, 105.0, 24)
            _place(b, Vector2(1, 1), at, Vector2(105, 105))
    var sound := _part("sound.gd")
    if sound and sound.get("horn"):
        var horn: Button = sound.get("horn")
        if not horn.has_meta("hud_skin"):
            horn.set_meta("hud_skin", true)
            _round(horn, Vector2(-200, -480), 115.0, 26)
        _place(horn, Vector2(1, 1), Vector2(-200, -480) + Layout.off("horn"), Vector2(115, 115))


func _other_buttons() -> void:
    var showroom = main_node.get("showroom")
    if showroom and showroom.get("shop_btn"):
        _pill(showroom.get("shop_btn"), Vector2(0, 0), Vector2(150, 475), Vector2(230, 66), 26)
    var bakery = main_node.get("bakery")
    if bakery and bakery.get("buy_btn"):
        _pill(bakery.get("buy_btn"), Vector2(0, 0), Vector2(290, 475), Vector2(500, 66), 26)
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
        mini.position = Vector2(36, RADAR_TOP)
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


func _draw_nothing() -> void:
    pass


# joystick aur RUN
func _draw_controls() -> void:
    if bool(main_node.get("driving")):
        return
    var ui: Control = main_node.get("ui")
    var c: Vector2 = main_node.call("_stick_base")
    var stick: Vector2 = main_node.get("stick")
    var big: float = main_node.get("STICK_RADIUS") if main_node.get("STICK_RADIUS") != null else 140.0
    _ring(ui, c, big, Color(0.04, 0.06, 0.09, 0.2), Color(1, 1, 1, 0.35))
    _ring(ui, c + stick * big, 44.0, Color(1, 1, 1, 0.4), Color(1, 1, 1, 0.8))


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
        if bool(Engine.get_meta("fire_stick", false)):
            # khula joystick: gol ghera aur ungli ke sath chalta button, koi teer nahi
            var v: Vector2 = combat.call("_fire_stick") if down else Vector2.ZERO
            var knob := fb + v * 55.0
            _ring(ui, fb, 100.0, Color(0.04, 0.06, 0.09, 0.25), Color(1, 1, 1, 0.4))
            _ring(ui, knob, 55.0, Color(0.9, 0.2, 0.15, 0.75) if down else Color(0.8, 0.15, 0.1, 0.5), Color(1, 1, 1, 0.8))
            _word(ui, knob + Vector2(0, -10), "FIRE", 32)
        else:
            _ring(ui, fb, FIRE_R, Color(0.9, 0.2, 0.15, 0.7) if down else Color(0.8, 0.15, 0.1, 0.38), Color(1, 1, 1, 0.65))
            _word(ui, fb + Vector2(0, -12), "FIRE", 40)
        var rocket := _rocket()
        var has_rocket: bool = rocket != null and bool(rocket.get("on"))
        var reloading := float(combat.get("reload_left")) > 0.0
        var t := "RELOADING" if reloading else "%d / %d" % [int(combat.get("ammo")), int(combat.get("w_mag"))]
        if has_rocket:
            t = "ROCKET %d" % int(rocket.get("left"))
        var axe := get_tree().get_first_node_in_group("axe")
        if axe and axe.get("on"):
            t = "SWING"
        var ty := 36.0
        if bool(Engine.get_meta("fire_stick", false)):    # goliyan chalte button ke sath
            fb += (combat.call("_fire_stick") as Vector2) * 55.0 if down else Vector2.ZERO
            ty = 24.0
        _word(ui, fb + Vector2(0, ty), t, 22 if ty < 30.0 else 26, Color(1.0, 0.9, 0.4))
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
    return true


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


# gaari ke andar do joystick: baayan mudne ka, daayan gas/brake ka (teer ke nishan ke saath)
func _draw_pad() -> void:
    var drive: Node = main_node.get("drive")
    var pad: Control = drive.get("pad")
    var state: Dictionary = drive.call("_pad_state")
    _draw_speedo(drive, pad)
    if bool(drive.call("_wheel_mode")):
        _draw_wheel(drive, pad, state)
        return
    if bool(drive.call("_button_mode")):
        _draw_buttons(drive, pad, state)
        return
    var names: Array = ["one"] if bool(drive.call("_one_hand")) else ["steer", "gas"]
    for side_name in names:
        var c: Vector2 = drive.call("_base", side_name)
        var big := 110.0      # drive.gd ka STICK_R
        var v: Vector2 = drive.call("_stick", side_name)
        _ring(pad, c, big, Color(0.04, 0.06, 0.09, 0.25), Color(1, 1, 1, 0.4))
        var keys: Array = ["left", "right"] if side_name == "steer" else ["up", "down"]
        if side_name == "one":
            keys = ["up", "down", "left", "right"]
        for k in keys:
            var d: Vector2 = {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}[k]
            var at := c + d * (big - 36.0)
            var side := Vector2(-d.y, d.x)
            var col := Color(1.0, 0.65, 0.15, 1.0) if state[k] else Color(1, 1, 1, 0.8)
            pad.draw_colored_polygon(PackedVector2Array([at + d * 24.0, at - d * 14.0 + side * 24.0, at - d * 14.0 - side * 24.0]), col)
        var held: bool = v != Vector2.ZERO
        _ring(pad, c + v * 60.0, 42.0, Color(1.0, 0.6, 0.15, 0.6) if held else Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.8))


# purane 4 gol arrow button
func _draw_buttons(drive: Node, pad: Control, state: Dictionary) -> void:
    var zones: Dictionary = drive.call("_zones")
    var dirs := {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}
    for k in zones:
        var rect: Rect2 = zones[k]
        var at := rect.get_center()
        var on: bool = state[k]
        _ring(pad, at, 80.0, Color(1.0, 0.6, 0.15, 0.55) if on else Color(0.04, 0.06, 0.09, 0.3), Color(1, 1, 1, 0.45))
        var d: Vector2 = dirs[k]
        var side := Vector2(-d.y, d.x)
        pad.draw_colored_polygon(PackedVector2Array([at + d * 30.0, at - d * 18.0 + side * 27.0, at - d * 18.0 - side * 27.0]), Color(1, 1, 1, 0.85))


# steering wheel, do pedals aur D / R gear
func _draw_wheel(drive: Node, pad: Control, state: Dictionary) -> void:
    var c: Vector2 = drive.call("_wheel_base")
    var a: float = drive.get("wheel_a")
    var dark := Color(0.07, 0.07, 0.08, 0.92)
    var red := Color(0.85, 0.1, 0.08, 0.95)
    pad.draw_arc(c, 150.0, 0.0, TAU, 64, dark, 40.0, true)
    for mid in [PI, 0.0]:          # dono haathon ki jagah lal
        pad.draw_arc(c, 150.0, a + mid - 0.45, a + mid + 0.45, 24, red, 40.0, true)
    for spoke in [0.0, PI / 2.0, PI]:
        var d := Vector2.from_angle(a + spoke)
        pad.draw_line(c + d * 40.0, c + d * 134.0, dark, 34.0, true)
    _ring(pad, c, 55.0, dark, Color(0.75, 0.77, 0.8, 0.9))

    _pedal(pad, drive.call("_gas_rect"), bool(state["up"]), "GAS")
    _pedal(pad, drive.call("_brake_rect"), bool(state["down"]), "BRAKE")
    var g: Vector2 = drive.call("_gear_base")
    var back: bool = drive.get("gear_r")
    _ring(pad, g, 60.0, Color(0.8, 0.15, 0.1, 0.7) if back else Color(0.04, 0.06, 0.09, 0.5), Color(1, 1, 1, 0.7))
    _word(pad, g, "R" if back else "D", 56)


func _pedal(pad: Control, box: Rect2, on: bool, name_text: String) -> void:
    var r := box.grow(-6.0) if on else box
    var bg := Color(1.0, 0.6, 0.15, 0.85) if on else Color(0.72, 0.74, 0.78, 0.8)
    pad.draw_style_box(_box(bg, Color(0.1, 0.1, 0.12, 0.9), 20.0), r)
    var y := r.position.y + 30.0
    while y < r.end.y - 55.0:
        pad.draw_line(Vector2(r.position.x + 18.0, y), Vector2(r.end.x - 18.0, y), Color(0.15, 0.15, 0.17, 0.75), 9.0)
        y += 30.0
    _word(pad, Vector2(r.get_center().x, r.end.y - 26.0), name_text, 24)


# neeche beech mein gol speedometer
func _draw_speedo(drive: Node, pad: Control) -> void:
    var car = drive.get("car")
    if car == null or not is_instance_valid(car):
        return
    var vp := get_viewport().get_visible_rect().size
    var c := Vector2(vp.x / 2.0, vp.y - 85.0)
    var kmh := absf(float(car.get("speed"))) * 3.6
    pad.draw_set_transform(c * 0.3, 0.0, Vector2.ONE * 0.7)    # chhota meter
    _ring(pad, c, 100.0, Color(0.03, 0.05, 0.09, 0.6), Color(0.75, 0.8, 0.9, 0.8))
    var from := PI * 0.75
    var sweep := PI * 1.5
    for i in 9:
        var d := Vector2.from_angle(from + sweep * i / 8.0)
        pad.draw_line(c + d * 78.0, c + d * 94.0, Color(1.0, 0.3, 0.2) if i >= 7 else Color.WHITE, 4.0)
    var n := Vector2.from_angle(from + sweep * clampf(kmh / 160.0, 0.0, 1.0))
    pad.draw_line(c, c + n * 82.0, Color(1.0, 0.25, 0.15), 6.0, true)
    pad.draw_circle(c, 11.0, Color.WHITE)
    _word(pad, c + Vector2(0, 42), str(int(kmh)), 40)
    _word(pad, c + Vector2(0, 76), "km/h", 20)
    pad.draw_set_transform(Vector2.ZERO)


# upar daayen: Vice City jaisa kona. Naqshe ke neeche: jagah ka naam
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
            head = "From: " + str(map.get("last_city"))
        var base := Vector2(46, RADAR_TOP + 360.0 * RADAR_SCALE + 28)
        map.call("_text", h, base, head, 22)
        if bool(map.get("has_dest")):
            map.call("_text", h, base + Vector2(0, 28), "To: %s  %.1f km" % [map.get("dest_name"), float(map.get("route_len")) / 1000.0], 21, Color(1.0, 0.9, 0.3))

    _north(h)
    h.draw_set_transform(Vector2(h.size.x * (1.0 - CORNER_SCALE), 0.0), 0.0, Vector2.ONE * CORNER_SCALE)
    _draw_corner(map, h)
    h.draw_set_transform(Vector2.ZERO)


# Vice City jaisa kona: waqt, paise, dil + hathiyar, stars
func _draw_corner(map: Node, h: Control) -> void:
    var right := h.size.x - 56.0
    var now := Time.get_time_dict_from_system()
    var hr := int(now["hour"])
    var h12 := 12 if hr % 12 == 0 else hr % 12      # phone ka asli waqt
    _right(h, "%d:%02d %s" % [h12, int(now["minute"]), "AM" if hr < 12 else "PM"], right, 66.0, 42, Color(0.92, 0.95, 1.0))
    var eco = main_node.get("economy")
    if eco:
        _right(h, "Rs %08d" % int(eco.get("money")), right, 120.0, 52, Color(0.5, 0.92, 0.5))

    _weapon(h, Rect2(right - 180.0, 138.0, 180.0, 96.0))
    var pink := Color(1.0, 0.5, 0.72)
    _right(h, str(int(ceil(maxf(float(main_node.get("health")), 0.0)))), right - 200.0, 204.0, 48, pink)
    var heart := Vector2(right - 322.0, 182.0)
    for off in [Vector2(-10, -7), Vector2(10, -7)]:
        h.draw_circle(heart + off, 13.0, pink)
    h.draw_colored_polygon(PackedVector2Array([heart + Vector2(-22, -3), heart + Vector2(22, -3), heart + Vector2(0, 23)]), pink)

    var wanted := int(Engine.get_meta("wanted", 0))
    var hide_s := int(Engine.get_meta("wanted_hide", 0))
    var dim := hide_s > 0 and Time.get_ticks_msec() % 600 < 300
    for k in 6:
        var at := Vector2(right - 20.0 - (5 - k) * 46.0, 268.0)
        map.call("_star", h, at, 22.0, Color.BLACK)
        map.call("_star", h, at, 17.0, Color(1.0, 0.85, 0.2) if k < wanted and not dim else Color(0.35, 0.55, 0.75, 0.65))
    if wanted > 0 and hide_s > 0:
        _right(h, "HIDE %d" % hide_s, right - 290.0, 281.0, 36, Color(0.55, 0.85, 1.0))

    if eco and float(eco.get("pop_t")) > 0.0:
        _right(h, str(eco.get("pop_text")), right, 330.0, 36, Color(1.0, 0.92, 0.4))


func _right(on: Control, t: String, right: float, y: float, fs: int, color: Color) -> void:
    var font := ThemeDB.fallback_font
    var from := Vector2(right - font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, y)
    on.draw_string_outline(font, from, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, Color(0, 0, 0, 0.9))
    on.draw_string(font, from, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _shape(on: Control, o: Vector2, pts: Array) -> void:
    var out := PackedVector2Array()
    for v in pts:
        out.append(o + (v as Vector2))
    on.draw_colored_polygon(out, Color.WHITE)


# hathiyar ka dabba: rifle, rocket ya khali haath, neeche goliyan
func _weapon(h: Control, box: Rect2) -> void:
    h.draw_style_box(_box(Color(0.45, 0.2, 0.5, 0.55), Color(1.0, 0.7, 0.9, 0.9), 14.0), box)
    var o := box.position
    var combat = main_node.get("combat")
    var rocket := _rocket()
    var gun := get_tree().get_first_node_in_group("gun")
    var text := ""
    var shelf := _part("weapons_menu.gd")
    var pic: Texture2D = null
    if rocket and rocket.get("on"):
        pic = shelf.get("rocket_pic") if shelf else null
        text = str(int(rocket.get("left")))
    elif get_tree().get_first_node_in_group("axe") and get_tree().get_first_node_in_group("axe").get("on"):
        var k := int(get_tree().get_first_node_in_group("axe").get("kind"))
        pic = shelf.get("axe_pics")[k] if shelf else null
        text = "MELEE"
    elif gun and gun.get("holstered"):
        _word(h, o + Vector2(90, 40), "EMPTY", 32)
    else:
        pic = shelf.get("rifle_pic") if shelf else null
        if combat:
            text = "%d / %d" % [int(combat.get("ammo")), int(combat.get("w_mag"))]
    if pic:       # 3D model ki asal tasveer
        h.draw_texture_rect(pic, Rect2(o.x + 20.0, o.y - 2.0, 140.0, 70.0), false)
    if text != "":
        _word(h, o + Vector2(90, 80), text, 26, Color(1.0, 0.92, 0.5))


# chhote naqshe par shumal (N)
func _north(h: Control) -> void:
    var r := 180.0 * RADAR_SCALE
    var mid := Vector2(36, RADAR_TOP) + Vector2(r, r)
    var yaw: float = main_node.get("cam_yaw")
    var turn := -Vector2(-sin(yaw), -cos(yaw)).angle() - PI / 2.0
    var at := mid + Vector2(0, -1).rotated(turn) * (r - 6.0)
    _ring(h, at, 19.0, Color(0.04, 0.06, 0.09, 0.9), Color(1, 1, 1, 0.8))
    _word(h, at, "N", 26)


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
