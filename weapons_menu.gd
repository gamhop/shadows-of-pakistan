extends CanvasLayer

const Layout := preload("res://layout.gd")

# RUN ke upar gol GUN button. Dabane par upar se neeche ruler jaisi chhoti patti khulti
# hai: gol tasveerein. Upar neeche khiskao (beech wali chuni jati hai), jo beech mein aaye woh lag jati hai. Naya hathiyar showroom.gd ke
# WEAPONS mein daalein to yahan khud aa jayega.

const Showroom := preload("res://showroom.gd")
const AxeKit := preload("res://axe_kit.gd")
const AxeHand := preload("res://axe.gd")
const BTN_SIZE := 115.0
const SLOT := 140.0          # ek bandook ki jagah (upar se neeche)
const WIDE := 180.0
const VIEW := 3.0 * SLOT     # ek waqt mein teen nazar aati hain
const HIGH := VIEW + 10.0
const AUTO_CLOSE := 7.0

var main_node: Node
var btn: Button
var strip: Control
var tag: Label
var rifle_pic: Texture2D
var rocket_pic: Texture2D
var axe_pics: Array = []
var axe: Node3D
var sel := 0                 # ruler par chuni hui jagah
var scroll := 0.0
var open_t := 0.0            # 0..1 khulne ki animation
var opened := false
var idle := 0.0
var finger := -1
var moved := 0.0


func _ready() -> void:
    layer = 10
    main_node = get_parent()
    var root := Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    rifle_pic = _make_pic("res://assets/models/rifle.glb")
    rocket_pic = _make_pic("res://assets/models/rocket_launcher.glb")
    for k in AxeKit.KINDS:
        axe_pics.append(_make_pic(str(k["path"]), true))
    axe = AxeHand.new()
    main_node.add_child.call_deferred(axe)

    tag = Label.new()
    tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
    tag.size = Vector2(400, 30)
    tag.add_theme_font_size_override("font_size", 22)
    tag.add_theme_constant_override("outline_size", 6)
    tag.add_theme_color_override("font_outline_color", Color.BLACK)
    root.add_child(tag)

    strip = Control.new()
    strip.visible = false
    strip.clip_contents = true
    strip.mouse_filter = Control.MOUSE_FILTER_STOP
    strip.draw.connect(_draw_strip)
    root.add_child(strip)

    btn = Button.new()
    btn.text = "GUN"
    btn.focus_mode = Control.FOCUS_NONE
    btn.size = Vector2(BTN_SIZE, BTN_SIZE)
    btn.add_theme_font_size_override("font_size", 32)
    btn.add_theme_constant_override("outline_size", 6)
    btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
    for st in ["normal", "hover", "pressed"]:
        var box := StyleBoxFlat.new()
        box.bg_color = Color(1.0, 0.6, 0.15, 0.65) if st == "pressed" else Color(0.04, 0.06, 0.09, 0.38)
        box.border_color = Color(1, 1, 1, 0.5)
        box.set_border_width_all(3)
        box.set_corner_radius_all(int(BTN_SIZE / 2.0))
        box.corner_detail = 16
        btn.add_theme_stylebox_override(st, box)
    btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
    btn.pressed.connect(_toggle)
    root.add_child(btn)


# 3D model ko side se "photo" le kar button ki tasveer banao
func _make_pic(path: String, from_top: bool = false) -> Texture2D:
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
    if from_top:     # kulhari chapti hai: ooper se photo
        side = Vector3.UP
        cam.size = maxf(box.size.z, box.size.x / 2.0) * 1.1
        cam.look_at_from_position(mid + side * reach, mid, Vector3.FORWARD)
    var sun := DirectionalLight3D.new()
    view.add_child(sun)
    sun.look_at_from_position(mid + (side + Vector3(0.4, 1.0, 0.4)) * reach, mid)
    var env := Environment.new()
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.7, 0.7, 0.7)
    cam.environment = env
    view.render_target_update_mode = SubViewport.UPDATE_ONCE
    return view.get_texture()


func _rocket() -> Node:
    return get_tree().get_first_node_in_group("rocket")


func _rocket_on() -> bool:
    var r := _rocket()
    return r != null and bool(r.get("on"))


func _axe_on() -> bool:
    return axe != null and bool(axe.get("on"))


func _empty_hand() -> bool:
    var gun := get_tree().get_first_node_in_group("gun")
    return not _rocket_on() and not _axe_on() and gun != null and bool(gun.get("holstered"))


func _current() -> String:
    if _rocket_on():
        return "Rocket Launcher"
    if _axe_on():
        return str(AxeKit.KINDS[int(axe.get("kind"))]["name"])
    if _empty_hand():
        return "No gun"
    var eco = main_node.get("economy")
    if eco == null:
        return "GUN"
    return str(Showroom.WEAPONS[clampi(int(eco.get("weapon")), 0, Showroom.WEAPONS.size() - 1)]["name"])


# ruler par kaun kaun: har rifle, aur rocket launcher
func _items() -> Array:
    var list: Array = []
    var eco = main_node.get("economy")
    var owned: Array = eco.get("weapons_owned") if eco else [0]
    var now := _current()
    list.append({"i": -2, "name": "No gun", "price": 0, "own": true, "on": _empty_hand(), "pic": null})
    for i in Showroom.WEAPONS.size():
        var w: Dictionary = Showroom.WEAPONS[i]
        list.append({"i": i, "name": str(w["name"]), "price": int(w["price"]), "own": owned.has(i), "on": str(w["name"]) == now, "pic": rifle_pic})
    for k in AxeKit.KINDS.size():
        var label := str(AxeKit.KINDS[k]["name"])
        var cost := int(AxeKit.KINDS[k]["price"])
        var mine: bool = cost == 0 or (eco != null and bool(eco.call("has_arm", "axe%d" % k)))
        list.append({"i": -10 - k, "name": label, "price": cost, "own": mine, "on": label == now, "pic": axe_pics[k]})
    var r := _rocket()
    if r and r.call("ready_ok"):
        list.append({"i": -1, "name": "Rocket Launcher", "price": Showroom.ROCKET_PRICE, "own": eco != null and bool(eco.call("has_arm", "rocket")), "on": _rocket_on(), "pic": rocket_pic})
    return list


func _toggle() -> void:
    opened = not opened
    if not opened:
        return
    idle = 0.0
    finger = -1
    var list := _items()
    for n in list.size():
        if list[n]["on"]:
            sel = n
    scroll = sel * SLOT


func _draw_strip() -> void:
    var list := _items()
    var font := ThemeDB.fallback_font
    var back := StyleBoxFlat.new()
    back.bg_color = Color(0.04, 0.06, 0.09, 0.82)
    back.border_color = Color(1, 1, 1, 0.45)
    back.set_border_width_all(3)
    back.set_corner_radius_all(30)
    strip.draw_style_box(back, Rect2(Vector2.ZERO, strip.size))
    # beech wali jagah aur ruler ke nishan
    var mid_y := VIEW / 2.0
    strip.draw_rect(Rect2(6.0, mid_y - SLOT / 2.0, WIDE - 12.0, SLOT), Color(1.0, 0.8, 0.2, 0.14))
    var step := SLOT / 7.0
    var y := -fmod(scroll, step) + fmod(mid_y, step)
    while y < VIEW:
        strip.draw_line(Vector2(10, y), Vector2(22, y), Color(1, 1, 1, 0.5), 2.0)
        y += step
    strip.draw_line(Vector2(4, mid_y), Vector2(30, mid_y), Color(1.0, 0.8, 0.2), 5.0)
    var cx := WIDE / 2.0 + 10.0
    for n in list.size():
        var it: Dictionary = list[n]
        var cy: float = mid_y + n * SLOT - scroll - 12.0
        if cy < -SLOT or cy > VIEW:
            continue
        var chosen: bool = n == sel
        var r := 52.0 if chosen else 44.0
        var own: bool = it["own"]
        var at := Vector2(cx, cy)
        strip.draw_circle(at, r, Color(0.8, 0.83, 0.88) if own else Color(0.35, 0.37, 0.4))
        var pic: Texture2D = it["pic"]
        if pic:
            var w := r * 1.85
            strip.draw_texture_rect(pic, Rect2(cx - w / 2.0, cy - w / 4.0, w, w / 2.0), false, Color.WHITE if own else Color(0.6, 0.6, 0.6))
        if int(it["i"]) == -2:    # khali haath ka nishan
            strip.draw_line(at + Vector2(-20, -20), at + Vector2(20, 20), Color(0.75, 0.1, 0.1), 8.0)
            strip.draw_line(at + Vector2(20, -20), at + Vector2(-20, 20), Color(0.75, 0.1, 0.1), 8.0)
        var rim := Color(0.2, 0.8, 0.35) if it["on"] else (Color(1.0, 0.7, 0.15) if chosen else Color(1, 1, 1, 0.6))
        strip.draw_arc(at, r, 0.0, TAU, 48, rim, 5.0 if chosen else 3.0, true)
        var col := Color(1.0, 0.85, 0.4) if chosen else Color(1, 1, 1, 0.8)
        strip.draw_string(font, Vector2(4.0, cy + r + 18.0), str(it["name"]) if own else "Locked: Rs %d" % int(it["price"]), HORIZONTAL_ALIGNMENT_CENTER, WIDE - 8.0, 19, col)


# ungli: ruler ko khiskao, nishan ya LAGAO dabao
func _input(event: InputEvent) -> void:
    if not strip.visible:
        finger = -1
        return
    var last := maxf(0.0, (_items().size() - 1) * SLOT)
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        if t.pressed and finger == -1 and strip.get_global_rect().has_point(t.position):
            finger = t.index
            moved = 0.0
            idle = 0.0
            get_viewport().set_input_as_handled()
        elif not t.pressed and t.index == finger:
            finger = -1
            if moved < 20.0:
                _tap(t.position - strip.global_position)
            else:
                scroll = sel * SLOT      # beech mein jam jaye
            _auto()
            get_viewport().set_input_as_handled()
    elif event is InputEventScreenDrag:
        var d := event as InputEventScreenDrag
        if d.index == finger:
            moved += absf(d.relative.y)
            scroll = clampf(scroll - d.relative.y, 0.0, last)
            sel = int(roundf(scroll / SLOT))
            idle = 0.0
            get_viewport().set_input_as_handled()


func _tap(at: Vector2) -> void:
    var list := _items()
    if at.y < VIEW:
        var n := int(roundf((at.y - VIEW / 2.0 + scroll) / SLOT))
        if n >= 0 and n < list.size():
            sel = n
            scroll = sel * SLOT


# beech wali gun khud lag jati hai, thori der baad patti band
func _auto() -> void:
    var list := _items()
    if sel < list.size() and list[sel]["own"] and not list[sel]["on"]:
        _equip(int(list[sel]["i"]))
    idle = AUTO_CLOSE - 1.5


func _equip(i: int) -> void:
    if i <= -10:
        axe.call("equip", -10 - i)
        return
    if axe:
        axe.call("off")
    if i == -2:
        if _rocket_on():
            _rocket().call("toggle")
        var hand := get_tree().get_first_node_in_group("gun")
        if hand and not hand.get("holstered"):
            hand.call("_on_holster")
        return
    if i < 0:
        if not _rocket_on():
            _rocket().call("toggle")
        return
    var eco = main_node.get("economy")
    if eco == null:
        return
    if not (eco.get("weapons_owned") as Array).has(i):
        return       # pehle showroom se khareedein (button par daam likha hai)
    if _rocket_on():
        _rocket().call("toggle")
    var gun := get_tree().get_first_node_in_group("gun")
    if gun and gun.get("holstered"):
        gun.call("_on_holster")
    if int(eco.get("weapon")) != i:
        eco.set("weapon", i)
        eco.call("save_game")
        main_node.get("showroom").call("apply_weapon")


func _process(delta: float) -> void:
    var driving := bool(main_node.get("driving"))
    var shown := not driving and not get_tree().paused
    btn.visible = shown
    tag.visible = false
    if not shown:
        opened = false
        open_t = 0.0
        strip.visible = false
        return
    var run: Vector2 = main_node.call("_run_base")
    var at := run - Layout.off("run") + Vector2(0.0, -175.0) + Layout.off("gun")
    btn.position = at - btn.size / 2.0
    if opened and finger == -1:
        idle += delta
        if idle > AUTO_CLOSE:
            opened = false
    open_t = move_toward(open_t, 1.0 if opened else 0.0, delta * 6.0)
    strip.visible = open_t > 0.0
    if strip.visible:
        # GUN button ke baayen, upar se neeche khulti hai
        strip.size = Vector2(WIDE, HIGH * open_t)
        strip.position = Vector2(at.x - BTN_SIZE / 2.0 - 16.0 - WIDE, at.y - HIGH / 2.0)
        strip.queue_redraw()
    tag.text = _current()
    var combat = main_node.get("combat")
    if combat:
        var aim: Vector2 = combat.call("_aim_point")
        tag.position = aim + Vector2(-200.0, 40.0)
