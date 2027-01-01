extends CanvasLayer

# ENTER / EXIT button, gaari chalane ka control aur speed dikhana.
# Chalate waqt: bayen angoothe se LEFT/RIGHT, daayen se GAS/BRAKE (alag alag ungli).

const NEAR_DIST := 2.2

var main_node: Node
var btn: Button
var speed_label: Label
var car: CharacterBody3D = null
var near_car: CharacterBody3D = null
var scan_t := 0.0
var pad: Control
var pad_touches: Dictionary = {}
var steer_v := 0.0
var wheel_a := 0.0          # steering wheel kitna ghooma (radian)
var gear_r := false         # gear: false = D (aage), true = R (peeche)
var hero_hip := Vector3.INF     # gaari ke andar hero ke koolhon ki jagah
var hero_scale := Vector3.ZERO

const WHEEL_R := 170.0
const WHEEL_MAX := 2.2
const PAD_R := 300.0


func _ready() -> void:
    layer = 9
    main_node = get_parent()
    var root := Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    pad = Control.new()
    pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(pad)
    pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pad.visible = false
    pad.draw.connect(_draw_pad)

    btn = Button.new()
    btn.text = "ENTER"
    btn.add_theme_font_size_override("font_size", 38)
    btn.anchor_left = 1.0
    btn.anchor_right = 1.0
    btn.anchor_top = 1.0
    btn.anchor_bottom = 1.0
    btn.offset_left = -440.0
    btn.offset_right = -140.0
    btn.offset_top = -700.0
    btn.offset_bottom = -590.0
    btn.visible = false
    btn.pressed.connect(_on_btn)
    root.add_child(btn)

    speed_label = Label.new()
    speed_label.add_theme_font_size_override("font_size", 52)
    speed_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
    speed_label.add_theme_constant_override("outline_size", 8)
    speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    speed_label.visible = false
    root.add_child(speed_label)
    speed_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    speed_label.offset_top = -130.0
    speed_label.offset_bottom = -40.0


func _arm() -> SpringArm3D:
    var cp := main_node.get("cam_pivot") as Node3D
    if cp == null:
        return null
    for c in cp.get_children():
        if c is SpringArm3D:
            return c as SpringArm3D
    return null


func _set_player_collision(on: bool) -> void:
    var p := main_node.get("player") as Node3D
    if p == null:
        return
    for c in p.get_children():
        if c is CollisionShape3D:
            c.set_deferred("disabled", not on)


func _reset_main_input() -> void:
    main_node.set("stick", Vector2.ZERO)
    main_node.set("stick_touch", -1)
    main_node.set("look_touch", -1)
    main_node.set("run_touch", -1)
    main_node.set("run_on", false)


func _toast(msg: String) -> void:
    var sv = main_node.get("survival")
    if sv:
        sv.call("_show_toast", msg)


var near_police: Node3D


func _find_near(player: Node3D) -> CharacterBody3D:
    var best: CharacterBody3D = null
    var best_d := NEAR_DIST
    for n in get_tree().get_nodes_in_group("vehicles"):
        var v := n as CharacterBody3D
        if v == null or not v.call("can_enter"):
            continue
        var sz: Vector3 = v.get("size")
        var lp := v.to_local(player.global_position)
        var dx := maxf(absf(lp.x) - sz.x / 2.0, 0.0)
        var dz := maxf(absf(lp.z) - sz.z / 2.0, 0.0)
        var d := Vector2(dx, dz).length()
        if absf(lp.y) < 2.5 and d < best_d:
            best_d = d
            best = v
    near_police = null
    for n in get_tree().get_nodes_in_group("police_car"):
        var p := n as Node3D
        var lp := p.to_local(player.global_position)
        var d := Vector2(maxf(absf(lp.x) - 1.0, 0.0), maxf(absf(lp.z) - 2.3, 0.0)).length()
        if absf(lp.y) < 2.5 and d < best_d:
            best_d = d
            best = null
            near_police = p       # ENTER dabane par hi li jayegi
    return best


# police gaari ko chalane wali gaari bana do
func _take_police(p: Node3D) -> CharacterBody3D:
    var city: Node3D = main_node.get("city")
    var v: CharacterBody3D = city.call("_vehicle_body", Vector3.ZERO, Vector3(2.0, 1.6, 4.6), 0.0)
    v.global_position = p.global_position + Vector3(0, 0.1, 0)
    v.global_rotation.y = p.global_rotation.y
    for c in p.get_children():
        if c is Node3D and not (c is CollisionObject3D or c is AudioStreamPlayer3D):
            c.reparent(v, false)
    for n in main_node.get_children():
        var sc: Script = n.get_script()
        if sc and sc.resource_path == "res://police.gd":
            (n.get("cars") as Array).erase(p)
    p.remove_from_group("police_car")
    p.queue_free()
    return v


func _process(delta: float) -> void:
    pad.visible = car != null
    if pad.visible:
        pad.queue_redraw()
    if car != null and not is_instance_valid(car):
        _after_exit()
    var player := main_node.get("player") as Node3D
    if player == null:
        return
    if car != null:
        if hero_hip != Vector3.INF:
            _hold_hero()
        btn.text = "EXIT"
        btn.visible = true
        speed_label.text = "%d km/h" % int(absf(float(car.get("speed"))) * 3.6)
        speed_label.visible = true
        return
    speed_label.visible = false
    scan_t -= delta
    if scan_t <= 0.0:
        scan_t = 0.12
        near_car = _find_near(player)
    btn.text = "ENTER"
    btn.visible = (near_car != null and is_instance_valid(near_car)) or (near_police != null and is_instance_valid(near_police))


func _on_btn() -> void:
    if car != null:
        _exit()
    elif near_police != null and is_instance_valid(near_police):
        var taken := _take_police(near_police)
        near_police = null
        _enter(taken)
    elif near_car != null and is_instance_valid(near_car):
        _enter(near_car)


func _enter(v: CharacterBody3D) -> void:
    car = v
    var ejected = v.call("eject_driver")
    v.call("take_control")
    main_node.set("driving", true)
    _reset_main_input()
    pad_touches.clear()
    steer_v = 0.0
    wheel_a = 0.0
    gear_r = false
    var avatar := main_node.get("avatar") as Node3D
    if avatar:
        avatar.visible = true
        var lift := Vector3.ZERO
        if avatar.has_method("sit_in"):
            lift = avatar.call("sit_in")
        avatar.position = _seat(v) + lift
        _sit_hero(v, avatar)
    if ejected:
        var au := get_tree().get_first_node_in_group("audio")
        if au:
            au.call("play2d", "punch", -2.0)
    if (v.get("size") as Vector3).x >= 1.5:
        _door()
    _set_player_collision(false)
    var arm := _arm()
    if arm:
        arm.add_excluded_object(v.get_rid())
        arm.spring_length = 12.0 if preload("res://tank_fire.gd").is_tank(v) else 7.5
    if ejected:
        _toast("You pulled the driver out!")
    else:
        _toast("One hand: 4 buttons" if _one_side() > 0 else "One joystick: up = gas, down = brake, sides = steer" if _one_hand() else "Steering wheel + pedals" if _wheel_mode() else ("Left: steer   Right: gas / brake"))


# tank ke andar hero chhupa rehta hai; baqi har gaari aur bike mein seat par baitha nazar aata hai
func _sit_hero(v: Node3D, avatar: Node3D) -> void:
    hero_hip = Vector3.INF
    if preload("res://tank_fire.gd").is_tank(v):
        avatar.visible = false
        return
    if hero_scale == Vector3.ZERO:
        hero_scale = avatar.scale
    if (v.get("size") as Vector3).x >= 1.5:
        avatar.scale = hero_scale * 0.85
    if v.has_method("hip_point"):
        hero_hip = v.call("hip_point")


# animation koolhon ko hilati hai, is liye har frame seat par wapas laao
func _hold_hero() -> void:
    var avatar := main_node.get("avatar") as Node3D
    if avatar == null:
        return
    var found := avatar.find_children("*", "Skeleton3D", true, false)
    if found.is_empty():
        return
    var sk := found[0] as Skeleton3D
    var i := sk.find_bone("Hips")
    if i < 0:
        return
    var rel := avatar.to_local(sk.global_transform * sk.get_bone_global_pose(i).origin)
    avatar.position = hero_hip - avatar.basis * rel


func _door() -> void:
    var au := get_tree().get_first_node_in_group("audio")
    if au:
        au.call("play2d", "door", -4.0)


func _exit() -> void:
    var v := car
    var spot := _exit_spot(v)
    v.call("release")
    if (v.get("size") as Vector3).x >= 1.5:
        _door()
    var arm := _arm()
    if arm:
        arm.remove_excluded_object(v.get_rid())
    _after_exit()
    var player := main_node.get("player") as CharacterBody3D
    if player:
        player.global_position = Vector3(spot.x, 0.1, spot.z)
        player.velocity = Vector3.ZERO


func _after_exit() -> void:
    car = null
    main_node.set("driving", false)
    _reset_main_input()
    pad_touches.clear()
    var avatar := main_node.get("avatar") as Node3D
    if avatar:
        avatar.visible = true
        avatar.position = Vector3.ZERO
        if hero_scale != Vector3.ZERO:
            avatar.scale = hero_scale
        if avatar.has_method("stand_out"):
            avatar.call("stand_out")
    _set_player_collision(true)
    var arm := _arm()
    if arm:
        arm.spring_length = 5.0
    speed_label.visible = false


func _exit_spot(v: Node3D) -> Vector3:
    var sz: Vector3 = v.get("size")
    var b := v.global_transform.basis
    var c := v.global_position
    var dirs := [-b.x, b.x, b.z, -b.z]
    var dists := [sz.x / 2.0 + 1.1, sz.x / 2.0 + 1.1, sz.z / 2.0 + 1.1, sz.z / 2.0 + 1.1]
    var space := v.get_world_3d().direct_space_state
    for i in 4:
        var d: Vector3 = dirs[i]
        var spot := c + d.normalized() * float(dists[i])
        var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.9, 0), spot + Vector3(0, 0.9, 0))
        q.exclude = [v.get_rid()]
        if space.intersect_ray(q).is_empty():
            return spot
    return c + Vector3(0, 2.5, 0)


func _physics_process(delta: float) -> void:
    if car == null or not is_instance_valid(car):
        return
    var s := _pad_state()
    var gas: float = (1.0 if s["up"] else 0.0) - (1.0 if s["down"] else 0.0)
    var steer_t := (1.0 if s["right"] else 0.0) - (1.0 if s["left"] else 0.0)
    steer_v = move_toward(steer_v, steer_t * 0.6, (1.6 if steer_t != 0.0 else 4.0) * delta)
    if _wheel_mode():
        if not _held("wheel"):
            wheel_a = move_toward(wheel_a, 0.0, 8.0 * delta)
        steer_v = wheel_a / WHEEL_MAX * 0.6
        var speed := float(car.get("speed"))
        gas = 0.0
        if s["down"]:           # brake: sirf rokta hai, ulta nahi chalata
            gas = -1.0 if speed > 0.5 else (1.0 if speed < -0.5 else 0.0)
        elif s["up"]:
            gas = -1.0 if gear_r else 1.0
    car.set("throttle", gas)
    car.set("steer", steer_v)

    var player := main_node.get("player") as CharacterBody3D
    if player:
        player.global_position = car.global_position
        player.rotation.y = car.rotation.y
        player.velocity = Vector3.ZERO
    var tank: bool = preload("res://tank_fire.gd").is_tank(car)
    var cp := main_node.get("cam_pivot") as Node3D
    if cp:
        cp.global_position = car.global_position + Vector3(0, 5.2 if tank else 2.2, 0)
    if int(main_node.get("look_touch")) == -1:
        var yaw: float = main_node.get("cam_yaw")
        main_node.set("cam_yaw", lerp_angle(yaw, car.rotation.y + float(car.get_meta("aim_yaw", 0.0)), clampf(1.8 * delta, 0.0, 1.0)))
        var pitch: float = main_node.get("cam_pitch")
        main_node.set("cam_pitch", lerpf(pitch, -0.3 if tank else -0.16, clampf(1.5 * delta, 0.0, 1.0)))


# ------------------------------------------------------------ do joystick (gaari ke andar)
# Bayan joystick: LEFT / RIGHT (mudna). Daayan joystick: upar GAS, neeche BRAKE.
# Har ungli alag sunni jati hai, isliye mudte hue gas bhi dabi rehti hai.
const Layout := preload("res://layout.gd")
const STICK_R := 150.0
const STICK_DEAD := 0.22


func _base(which: String) -> Vector2:
    var vp := get_viewport().get_visible_rect().size
    if which == "one":
        return Vector2(vp.x - 240.0, vp.y - 230.0) + Layout.off("one")    # FIRE button wali jagah
    if which == "steer":
        return Vector2(300.0, vp.y - 240.0) + Layout.off("steer")
    return Vector2(vp.x - 210.0, vp.y - 210.0) + Layout.off("gasstick")


# ungli joystick ko kahan tak khisaka rahi hai (-1..1)
func _stick(which: String) -> Vector2:
    for t in pad_touches:
        var held: Array = pad_touches[t]
        if held[0] == which:
            var v: Vector2 = ((held[1] as Vector2) - _base(which)) / (STICK_R * 0.65)
            if which == "one":
                return Vector2(clampf(v.x, -1.0, 1.0), clampf(v.y, -1.0, 1.0))
            if which == "steer":
                return Vector2(clampf(v.x, -1.0, 1.0), 0.0)
            return Vector2(0.0, clampf(v.y, -1.0, 1.0))
    return Vector2.ZERO


# ek haath: ek hi joystick se mudna, gas aur brake
func _one_hand() -> bool:
    return bool(Engine.get_meta("car_one", false))


func _wheel_mode() -> bool:
    return not _one_hand() and int(Engine.get_meta("drive_mode", 1)) == 2


func _button_mode() -> bool:
    if _one_hand():
        return _one_side() > 0
    return int(Engine.get_meta("drive_mode", 1)) == 0


# ek haath ke 4 button kis taraf: 0 = nahi (joystick), 1 = right, 2 = left
func _one_side() -> int:
    return int(Engine.get_meta("one_btn", 0)) if _one_hand() else 0


# purane 4 button: baayen mudna, daayen gas / brake
func _zones() -> Dictionary:
    var vp := get_viewport().get_visible_rect().size
    if _one_side() > 0:
        # plus (+) shakal: upar gas, neeche brake; kone par angootha = gas + mod
        var c := Vector2(vp.x - 340.0 if _one_side() == 1 else 340.0, vp.y - 345.0)
        var size := Vector2(230.0, 230.0)
        var at := {"up": Vector2(0, -180), "down": Vector2(0, 180), "left": Vector2(-180, 0), "right": Vector2(180, 0)}
        var out := {}
        for k in at:
            out[k] = Rect2(c + at[k] - size / 2.0 + Layout.off("plus_" + k), size)
        return out
    var two := {
        "left": Rect2(50.0, vp.y - 310.0, 250.0, 260.0),
        "right": Rect2(300.0, vp.y - 310.0, 250.0, 260.0),
        "up": Rect2(vp.x - 340.0, vp.y - 330.0, 280.0, 280.0),
        "down": Rect2(vp.x - 660.0, vp.y - 330.0, 280.0, 280.0),
    }
    for k in two:
        var r: Rect2 = two[k]
        r.position += Layout.off("pad_" + k)
        two[k] = r
    return two


func _zone_state() -> Dictionary:
    var s := {"up": false, "down": false, "left": false, "right": false}
    var z := _zones()
    for t in pad_touches:
        var pos: Vector2 = pad_touches[t][1]
        for k in z:
            var r: Rect2 = z[k]
            if r.has_point(pos):
                s[k] = true
    return s


func _wheel_base() -> Vector2:
    return Vector2(300.0, get_viewport().get_visible_rect().size.y - 260.0) + Layout.off("wheel")


func _gas_rect() -> Rect2:
    var vp := get_viewport().get_visible_rect().size
    return Rect2(Vector2(vp.x - 205.0, vp.y - 320.0) + Layout.off("pedal_gas"), Vector2(110.0, 260.0))


func _brake_rect() -> Rect2:
    var vp := get_viewport().get_visible_rect().size
    return Rect2(Vector2(vp.x - 385.0, vp.y - 270.0) + Layout.off("brake"), Vector2(150.0, 200.0))


func _gear_base() -> Vector2:
    var vp := get_viewport().get_visible_rect().size
    return Vector2(vp.x - 480.0, vp.y - 130.0) + Layout.off("gear")


func _held(which: String) -> bool:
    for t in pad_touches:
        if pad_touches[t][0] == which:
            return true
    return false


func _wheel_input(event: InputEvent) -> void:
    var t := event as InputEventScreenTouch
    if t:
        if t.pressed:
            var which := ""
            if t.position.distance_to(_wheel_base()) < WHEEL_R * 1.2:
                which = "wheel"
            elif _gas_rect().grow(10.0).has_point(t.position):
                which = "pgas"
            elif _brake_rect().grow(10.0).has_point(t.position):
                which = "pbrake"
            elif t.position.distance_to(_gear_base()) < 70.0:
                gear_r = not gear_r
                get_viewport().set_input_as_handled()
                return
            if which != "":
                pad_touches[t.index] = [which, t.position]
                get_viewport().set_input_as_handled()
        elif pad_touches.has(t.index):
            pad_touches.erase(t.index)
            get_viewport().set_input_as_handled()
        return
    var dr := event as InputEventScreenDrag
    if dr and pad_touches.has(dr.index):
        var held: Array = pad_touches[dr.index]
        if held[0] == "wheel":
            var c := _wheel_base()
            var turn := wrapf((dr.position - c).angle() - ((held[1] as Vector2) - c).angle(), -PI, PI)
            wheel_a = clampf(wheel_a + turn, -WHEEL_MAX, WHEEL_MAX)
        held[1] = dr.position
        get_viewport().set_input_as_handled()


func _pad_state() -> Dictionary:
    if _wheel_mode():
        return {"left": wheel_a < -0.1, "right": wheel_a > 0.1, "up": _held("pgas"), "down": _held("pbrake")}
    if _button_mode():
        return _zone_state()
    if _one_hand():
        var v := _stick("one")
        return {"left": v.x < -0.3, "right": v.x > 0.3, "up": v.y < -0.3, "down": v.y > 0.3}
    var x := _stick("steer").x
    var y := _stick("gas").y
    return {"left": x < -STICK_DEAD, "right": x > STICK_DEAD, "up": y < -STICK_DEAD, "down": y > STICK_DEAD}


func _draw_pad() -> void:
    pass          # hud.gd banata hai


func _input(event: InputEvent) -> void:
    if car == null:
        pad_touches.clear()
        return
    if _wheel_mode():
        _wheel_input(event)
        return
    var t := event as InputEventScreenTouch
    if t:
        if t.pressed:
            if _button_mode():
                var z := _zones()
                for k in z:
                    var r: Rect2 = z[k]
                    if r.has_point(t.position):
                        pad_touches[t.index] = ["btn", t.position]
                        get_viewport().set_input_as_handled()
                        break
                return
            for which in (["one"] if _one_hand() else ["steer", "gas"]):
                if t.position.distance_to(_base(which)) < STICK_R * 1.2:
                    pad_touches[t.index] = [which, t.position]
                    get_viewport().set_input_as_handled()
                    break
        elif pad_touches.has(t.index):
            pad_touches.erase(t.index)
            get_viewport().set_input_as_handled()
        return
    var dr := event as InputEventScreenDrag
    if dr and pad_touches.has(dr.index):
        pad_touches[dr.index][1] = dr.position
        get_viewport().set_input_as_handled()


# Gaari mein baithne ki jagah (player ka model neeche kiya jata hai taaki baitha hua lage)
func _seat(v: Node3D) -> Vector3:
    var sz: Vector3 = v.get("size")
    if sz.x < 1.0:
        return Vector3(0.0, -0.15, 0.1)
    if sz.x < 1.5:
        return Vector3(0.0, -0.35, -0.5)
    if sz.z > 6.0:
        return Vector3(0.95, 0.45, -2.6)
    if sz.x > 2.3:
        return Vector3(0.62, 0.0, -0.25)
    if sz.y < 1.3:
        return Vector3(0.36, -0.78, -0.05)
    return Vector3(0.40, -0.65, -0.15)
