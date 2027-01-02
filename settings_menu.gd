extends CanvasLayer

const Layout := preload("res://layout.gd")

const SAVE_PATH := "user://settings.cfg"
const PRESETS := ["Low", "Medium", "High", "Ultra"]
const AA_NAMES := ["Off", "2x", "4x"]
const FPS_VALUES := [30, 60, 0]
const FPS_NAMES := ["30", "60", "Max"]
const SENS_VALUES := [0.5, 0.75, 1.0, 1.5, 2.0]

var preset := 1
var shadows := true
var shadow_dist := 20.0
var shadow_size := 1024
var aa := 0
var fps_idx := 1
var show_fps := false
var sens_idx := 2
const DRIVE_NAMES := ["4 Buttons", "Joystick", "Steering Wheel"]
const SPEED_VALUES := [0.5, 0.7, 1.0]
const SPEED_NAMES := ["Slow", "Medium", "Fast"]
var drive_mode := 1         # 0 = 4 button, 1 = joystick, 2 = steering wheel
var speed_idx := 1          # gaariyon ki raftar
var fire_stick := false     # FIRE: false = sada button, true = joystick (khiskao = nishana)
var btn_wheel: Button
var walk_right := false    # paidal joystick: false = baayen, true = FIRE ke baayen
var car_one := false       # gaari: ek haath wala joystick (FIRE ki jagah)
var btn_walk: Button
var btn_one: Button
var recorder: CanvasLayer
var one_btn := 0           # ek haath: 0 = joystick, 1 = 4 button right, 2 = 4 button left
var btn_restart: Button
var restart_pakka := false   # ghalti se na ho: do dafa dabana parta hai
var btn_speed: Button
var btn_fire: Button
var btn_smoke: Button
var btn_vib: Button
var vib := false           # takkar par phone ka hilna
var smoke := true           # dhund: true = mausam jaisa, false = bilkul saaf
var fast := true            # TEZ (FPS): kam resolution, door ki gaariyan sada
var btn_fast: Button
const TIME_NAMES := ["Auto", "Always Day", "Always Night"]
var time_mode := 0
var btn_time: Button

var sun: DirectionalLight3D
var menu: Control
var gear: Button
var fps_label: Label
var btn_preset: Button
var btn_shadows: Button
var btn_aa: Button
var btn_fps: Button
var btn_showfps: Button
var btn_sens: Button


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    layer = 10
    for c in get_parent().get_children():
        if c is DirectionalLight3D:
            sun = c as DirectionalLight3D
    _load()
    _build_ui()
    _prettify()
    _apply()


# do khane wali tarteeb, gol kinare: poora menu screen mein aa jata hai
func _prettify() -> void:
    var box := btn_preset.get_parent() as VBoxContainer
    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 14)
    grid.add_theme_constant_override("v_separation", 10)
    var close: Button = null
    for c in box.get_children():
        if c is Button and (c as Button).text == "Close":
            close = c
        elif c is Button:
            box.remove_child(c)
            grid.add_child(c)
            (c as Button).custom_minimum_size = Vector2(540, 72)
            (c as Button).add_theme_font_size_override("font_size", 30)
            _style(c, Color(0.13, 0.16, 0.22))
    box.add_child(grid)
    box.add_theme_constant_override("separation", 10)
    if close:
        box.move_child(close, -1)
        close.custom_minimum_size = Vector2(540, 72)
        close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        _style(close, Color(0.6, 0.2, 0.14))
    var n: Node = box
    while n and not (n is PanelContainer):
        n = n.get_parent()
    if n:
        var bg := StyleBoxFlat.new()
        bg.bg_color = Color(0.05, 0.07, 0.1, 0.95)
        bg.border_color = Color(1.0, 0.65, 0.2, 0.8)
        bg.set_border_width_all(3)
        bg.set_corner_radius_all(28)
        (n as PanelContainer).add_theme_stylebox_override("panel", bg)


func _style(b: Button, color: Color) -> void:
    for st in ["normal", "hover", "pressed"]:
        var s := StyleBoxFlat.new()
        s.bg_color = color.lightened(0.2) if st == "pressed" else color
        s.set_corner_radius_all(20)
        b.add_theme_stylebox_override(st, s)
    b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _make_button(text: String, min_size: Vector2) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = min_size
    b.add_theme_font_size_override("font_size", 30)
    b.focus_mode = Control.FOCUS_NONE
    for st in ["normal", "hover", "pressed"]:
        var box := StyleBoxFlat.new()
        box.bg_color = Color(0.93, 0.55, 0.1) if st == "pressed" else Color(0.09, 0.13, 0.2, 0.96)
        box.border_color = Color(0.93, 0.6, 0.2, 0.75)
        box.set_border_width_all(2)
        box.set_corner_radius_all(14)
        b.add_theme_stylebox_override(st, box)
    return b


func _build_ui() -> void:
    var root := Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    fps_label = Label.new()
    fps_label.position = Vector2(700, 20)
    fps_label.add_theme_font_size_override("font_size", 36)
    root.add_child(fps_label)

    gear = _make_button("Settings", Vector2(260, 90))
    gear.anchor_left = 1.0
    gear.anchor_right = 1.0
    gear.anchor_top = 0.0
    gear.anchor_bottom = 0.0
    gear.offset_left = -300.0
    gear.offset_right = -40.0
    gear.offset_top = 30.0
    gear.offset_bottom = 120.0
    gear.pressed.connect(_open)
    root.add_child(gear)

    menu = Control.new()
    menu.visible = false
    root.add_child(menu)
    menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var dim := ColorRect.new()
    dim.color = Color(0, 0, 0, 0.55)
    menu.add_child(dim)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var center := CenterContainer.new()
    menu.add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var panel := PanelContainer.new()
    center.add_child(panel)
    var margin := MarginContainer.new()
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 20)
    panel.add_child(margin)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 5)
    margin.add_child(box)

    var title := Label.new()
    title.text = "SETTINGS"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 44)
    title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.3))
    box.add_child(title)

    var bsize := Vector2(760, 62)
    btn_fast = _make_button("", bsize)
    btn_fast.pressed.connect(_on_fast)
    box.add_child(btn_fast)
    btn_time = _make_button("", bsize)
    btn_time.pressed.connect(_on_time)
    box.add_child(btn_time)
    btn_preset = _make_button("", bsize)
    btn_preset.visible = false
    btn_preset.pressed.connect(_on_preset)
    box.add_child(btn_preset)
    btn_shadows = _make_button("", bsize)
    btn_shadows.pressed.connect(_on_shadows)
    box.add_child(btn_shadows)
    btn_shadows.visible = false     # saye hamesha band hain, jagah bachao
    btn_aa = _make_button("", bsize)
    btn_aa.visible = false
    btn_aa.pressed.connect(_on_aa)
    box.add_child(btn_aa)
    btn_fps = _make_button("", bsize)
    btn_fps.visible = false
    btn_fps.pressed.connect(_on_fps)
    box.add_child(btn_fps)
    btn_showfps = _make_button("", bsize)
    btn_showfps.pressed.connect(_on_showfps)
    box.add_child(btn_showfps)
    btn_sens = _make_button("", bsize)
    btn_sens.pressed.connect(_on_sens)
    box.add_child(btn_sens)
    btn_walk = _make_button("", bsize)
    btn_walk.pressed.connect(_on_walk)
    box.add_child(btn_walk)
    btn_one = _make_button("", bsize)
    btn_one.pressed.connect(_on_one)
    box.add_child(btn_one)
    btn_wheel = _make_button("", bsize)
    btn_wheel.pressed.connect(_on_wheel)
    box.add_child(btn_wheel)
    btn_speed = _make_button("", bsize)
    btn_speed.pressed.connect(_on_speed)
    box.add_child(btn_speed)
    btn_fire = _make_button("", bsize)
    btn_fire.pressed.connect(_on_fire)
    box.add_child(btn_fire)
    btn_smoke = _make_button("", bsize)
    btn_smoke.pressed.connect(_on_smoke)
    box.add_child(btn_smoke)
    btn_vib = _make_button("", bsize)
    btn_vib.pressed.connect(_on_vib)
    box.add_child(btn_vib)
    var btn_layout := _make_button("Edit Button Layout", bsize)
    btn_layout.pressed.connect(_on_layout)
    box.add_child(btn_layout)
    var btn_rec := _make_button("Performance Log: Off", bsize)
    btn_rec.pressed.connect(_on_rec.bind(btn_rec))
    _on_rec.call_deferred(btn_rec)    # starts recording by itself
    box.add_child(btn_rec)
    btn_restart = _make_button("Restart Game", bsize)
    btn_restart.pressed.connect(_on_restart)
    box.add_child(btn_restart)
    var btn_close := _make_button("Close", bsize)
    btn_close.pressed.connect(_close)
    box.add_child(btn_close)


func _on_rec(b: Button) -> void:
    if recorder:
        recorder.queue_free()
        recorder = null
    else:
        recorder = preload("res://recorder.gd").new()
        recorder.main_node = get_parent()
        add_child(recorder)
    b.text = "Performance Log: " + ("On" if recorder else "Off")


func _on_layout() -> void:
    _close()
    get_tree().paused = true
    add_child(Layout.new())


func _on_time() -> void:
    time_mode = (time_mode + 1) % 3
    _apply()


func _on_fast() -> void:
    fast = not fast
    _apply()


func _on_preset() -> void:
    preset = (preset + 1) % 4
    fast = preset < 2      # High / Ultra: poori resolution (saaf tasveer)
    match preset:
        0:
            shadows = false
            shadow_dist = 20.0
            shadow_size = 1024
            aa = 0
        1:
            shadows = true
            shadow_dist = 20.0
            shadow_size = 1024
            aa = 0
        2:
            shadows = true
            shadow_dist = 40.0
            shadow_size = 2048
            aa = 1
        3:
            shadows = true
            shadow_dist = 40.0
            shadow_size = 2048
            aa = 1
    _apply()


func _on_shadows() -> void:
    shadows = not shadows
    preset = -1
    _apply()


func _on_aa() -> void:
    aa = (aa + 1) % 3
    preset = -1
    _apply()


func _on_fps() -> void:
    fps_idx = (fps_idx + 1) % 3
    _apply()


func _on_showfps() -> void:
    show_fps = not show_fps
    _apply()


func _on_sens() -> void:
    sens_idx = (sens_idx + 1) % 5
    _apply()


func _on_speed() -> void:
    speed_idx = (speed_idx + 1) % 3
    _apply()


func _on_fire() -> void:
    fire_stick = not fire_stick
    _apply()


func _on_smoke() -> void:
    smoke = not smoke
    _apply()


# game shuru se load hoti hai; paise, gaariyan aur hathiyar save rehte hain
func _on_vib() -> void:
    vib = not vib
    _apply()


func _on_restart() -> void:
    if not restart_pakka:
        restart_pakka = true
        btn_restart.text = "Restart? Tap again"
        return
    get_tree().paused = false
    get_tree().reload_current_scene()


func _on_walk() -> void:
    walk_right = not walk_right
    _apply()


func _on_one() -> void:
    # Off -> Joystick -> 4 Buttons Right -> 4 Buttons Left -> Off
    if not car_one:
        car_one = true
        one_btn = 0
    elif one_btn < 2:
        one_btn += 1
    else:
        car_one = false
        one_btn = 0
    _apply()


func _on_wheel() -> void:
    drive_mode = (drive_mode + 1) % 3
    _apply()


func _apply() -> void:
    Engine.set_meta("drive_mode", drive_mode)
    Engine.set_meta("walk_right", walk_right)
    Engine.set_meta("car_one", car_one)
    Engine.set_meta("one_btn", one_btn)
    Engine.set_meta("car_speed", SPEED_VALUES[speed_idx])
    Engine.set_meta("fire_stick", fire_stick)
    Engine.set_meta("smoke", smoke)
    Engine.set_meta("vibrate", vib)
    if sun:
        sun.shadow_enabled = false   # saye hamesha band
        sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
        sun.directional_shadow_max_distance = shadow_dist
    RenderingServer.directional_shadow_atlas_set_size(shadow_size, true)
    var vp := get_viewport()
    match aa:
        0:
            vp.msaa_3d = Viewport.MSAA_DISABLED
        1:
            vp.msaa_3d = Viewport.MSAA_2X
        2:
            vp.msaa_3d = Viewport.MSAA_4X
    # TEZ: 3D kam resolution par banta hai (buttons aur likhai saaf rehte hain)
    Engine.set_meta("fast", fast)
    Engine.set_meta("time_mode", time_mode)
    vp.scaling_3d_scale = 0.6 if fast else 0.8
    var env = get_parent().get("env")
    if env:
        env.glow_enabled = not fast
    if fast:
        vp.msaa_3d = Viewport.MSAA_DISABLED
    var cam = get_parent().get("cam")
    if cam:
        cam.far = 300.0 if fast else 400.0
    preload("res://sedan.gd").zoom_range(get_tree(), 1.0)
    Engine.max_fps = FPS_VALUES[fps_idx]
    Engine.set_meta("cam_sens", SENS_VALUES[sens_idx])
    fps_label.visible = show_fps
    _refresh()
    _save()


func _refresh() -> void:
    btn_time.text = "Day / Night: " + TIME_NAMES[time_mode]
    btn_fast.text = "Graphics: " + ("Low (more FPS)" if fast else "High (HD)")
    btn_walk.text = "Walk Stick: " + ("Right" if walk_right else "Left")
    btn_one.text = "One-Hand Driving: " + (["Joystick", "4 Buttons Right", "4 Buttons Left"][one_btn] if car_one else "Off")
    btn_wheel.text = "Steering Type: " + DRIVE_NAMES[drive_mode]
    btn_speed.text = "Vehicle Speed: " + SPEED_NAMES[speed_idx]
    btn_fire.text = "Fire Control: " + ("Joystick" if fire_stick else "Button")
    btn_smoke.text = "Fog: " + ("On" if smoke else "Off")
    btn_vib.text = "Vibration: " + ("On" if vib else "Off")
    btn_preset.text = "Graphics Quality: " + (PRESETS[preset] if preset >= 0 else "Custom")
    btn_shadows.text = "Shadows: Off"
    btn_shadows.disabled = true
    btn_aa.text = "Smooth Edges: " + AA_NAMES[aa]
    btn_fps.text = "Max FPS: " + FPS_NAMES[fps_idx]
    btn_showfps.text = "FPS Counter: " + ("On" if show_fps else "Off")
    btn_sens.text = "Camera Speed: " + str(SENS_VALUES[sens_idx]) + "x"


func _process(_delta: float) -> void:
    if show_fps:
        fps_label.text = "FPS: " + str(Engine.get_frames_per_second())


func _reset_main_input() -> void:
    var p := get_parent()
    p.set("stick", Vector2.ZERO)
    p.set("stick_touch", -1)
    p.set("look_touch", -1)
    p.set("run_touch", -1)


func _open() -> void:
    _reset_main_input()
    restart_pakka = false
    btn_restart.text = "Restart Game"
    get_tree().paused = true
    menu.visible = true
    gear.visible = false


func _close() -> void:
    menu.visible = false
    gear.visible = true
    _reset_main_input()
    get_tree().paused = false


func _save() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("g", "preset", preset)
    cfg.set_value("g", "shadows", shadows)
    cfg.set_value("g", "shadow_dist", shadow_dist)
    cfg.set_value("g", "shadow_size", shadow_size)
    cfg.set_value("g", "aa", aa)
    cfg.set_value("g", "fps_idx", fps_idx)
    cfg.set_value("g", "show_fps", show_fps)
    cfg.set_value("g", "sens_idx", sens_idx)
    cfg.set_value("g", "drive_mode", drive_mode)
    cfg.set_value("g", "walk_right", walk_right)
    cfg.set_value("g", "car_one", car_one)
    cfg.set_value("g", "one_btn", one_btn)
    cfg.set_value("g", "speed_idx", speed_idx)
    cfg.set_value("g", "fire_stick", fire_stick)
    cfg.set_value("g", "smoke", smoke)
    cfg.set_value("g", "vibrate", vib)
    cfg.set_value("g", "fast", fast)
    cfg.set_value("g", "time_mode", time_mode)
    cfg.save(SAVE_PATH)


func _load() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) != OK:
        return
    preset = cfg.get_value("g", "preset", preset)
    shadows = cfg.get_value("g", "shadows", shadows)
    shadow_dist = cfg.get_value("g", "shadow_dist", shadow_dist)
    shadow_size = cfg.get_value("g", "shadow_size", shadow_size)
    aa = cfg.get_value("g", "aa", aa)
    fps_idx = cfg.get_value("g", "fps_idx", fps_idx)
    show_fps = cfg.get_value("g", "show_fps", show_fps)
    sens_idx = cfg.get_value("g", "sens_idx", sens_idx)
    drive_mode = cfg.get_value("g", "drive_mode", 2 if cfg.get_value("g", "wheel", false) else 1)
    walk_right = cfg.get_value("g", "walk_right", walk_right)
    car_one = cfg.get_value("g", "car_one", car_one)
    one_btn = clampi(int(cfg.get_value("g", "one_btn", one_btn)), 0, 2)
    speed_idx = cfg.get_value("g", "speed_idx", speed_idx)
    fire_stick = cfg.get_value("g", "fire_stick", fire_stick)
    smoke = cfg.get_value("g", "smoke", smoke)
    vib = cfg.get_value("g", "vibrate", vib)
    fast = cfg.get_value("g", "fast", fast)
    time_mode = cfg.get_value("g", "time_mode", time_mode)
    # graphics ab sirf High / Low: baqi purani settings ek jaisi
    preset = 1
    aa = 0
    fps_idx = 1
    shadows = false
