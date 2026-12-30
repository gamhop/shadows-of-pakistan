extends CanvasLayer

# Tope gaari chalate waqt TOPE button. Dhamaka rocket wala hi istemaal hota hai.

# gaari ka size (city.gd ka collider) : agle gole tak intezar
const TANKS := [[Vector3(3.4, 2.8, 6.6), 0.35], [Vector3(3.7, 3.0, 9.0), 1.5]]
const SPEED := 80.0
const RANGE := 26.0      # gola nali se itni door zameen par girta hai


static func is_tank(n: Node) -> bool:
    if n == null:
        return false
    var size = n.get("size")
    if size == null:
        return false
    for t in TANKS:
        if (size as Vector3).is_equal_approx(t[0]):
            return true
    return false

var main_node: Node
var panel: Panel
var finger := -1
var wait := 0.0
var want := false          # CANNON ek dafa dabaya: ek hi gola
var shots: Array = []        # [node, rukh, umar, gaari ka rid]
var sight: Control           # nishan: gola yahin lagega
var sight_at := Vector3.ZERO
var aim_finger := -1
var aim_pos := Vector2.ZERO

const AIM_R := 80.0             # chota joystick (nali ghumane ka)
const TURN_SPEED := 1.1         # radian fi second
const LIFT_SPEED := 0.4
const LOW := -0.14
const HIGH := 0.45
const REST := -0.08             # seedhi haalat mein gola taqreeban 26 m par


# chota joystick EXIT button ke saamne
func _aim_base() -> Vector2:
    var vp := get_viewport().get_visible_rect().size
    return Vector2(vp.x - 400.0, vp.y - 650.0) + preload("res://layout.gd").off("aim")


func _aim_stick() -> Vector2:
    if aim_finger == -1:
        return Vector2.ZERO
    var v := ((aim_pos - _aim_base()) / (AIM_R * 0.8)).limit_length(1.0)
    return Vector2(v.x if absf(v.x) > 0.2 else 0.0, v.y if absf(v.y) > 0.35 else 0.0)


# tank ki nali wale hisse (AA tank: do bandooqen, tope: Main_Gun)
func _guns(car: Node3D) -> Array:
    var out: Array = []
    for nm in ["Main_Gun", "Guns_L", "Guns_R"]:
        var g := car.find_child(nm, true, false) as Node3D
        if g:
            out.append(g)
    return out


# joystick ke mutabik turret aur nali ghumao
func _turn_gun(car: Node3D, delta: float) -> void:
    var v := _aim_stick()
    var yaw := float(car.get_meta("aim_yaw", 0.0))
    var lift := float(car.get_meta("aim_lift", REST))
    if v != Vector2.ZERO:
        for p in car.find_children("*", "AnimationPlayer", true, false):
            (p as AnimationPlayer).stop()      # CHALAO wali harkat nali na roke
        yaw = wrapf(yaw - v.x * TURN_SPEED * delta, -PI, PI)
        lift = clampf(lift - v.y * LIFT_SPEED * delta, LOW, HIGH)
    car.set_meta("aim_yaw", yaw)
    car.set_meta("aim_lift", lift)
    var turret := car.find_child("Turret", true, false) as Node3D
    if turret:
        turret.rotation.y = yaw
    for g in _guns(car):
        (g as Node3D).rotation.x = -lift


func _ready() -> void:
    main_node = get_parent()
    layer = 10
    panel = Panel.new()
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var box := StyleBoxFlat.new()
    box.bg_color = Color(0.8, 0.2, 0.1, 0.55)
    box.border_color = Color(1, 1, 1, 0.7)
    box.set_border_width_all(3)
    box.set_corner_radius_all(75)
    panel.add_theme_stylebox_override("panel", box)
    add_child(panel)
    panel.anchor_left = 1.0
    panel.anchor_right = 1.0
    panel.anchor_top = 1.0
    panel.anchor_bottom = 1.0
    panel.offset_left = -445.0
    panel.offset_right = -295.0
    panel.offset_top = -555.0
    panel.offset_bottom = -405.0
    var word := Label.new()
    word.text = "CANNON"
    word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    word.add_theme_font_size_override("font_size", 28)
    panel.add_child(word)
    word.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    panel.visible = false

    sight = Control.new()
    sight.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(sight)
    sight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    sight.draw.connect(_draw_sight)
    sight.visible = false


func _muzzle(car: Node3D) -> Vector3:
    var sum := Vector3.ZERO
    var count := 0
    for nm in ["Main_Gun_Flash", "Guns_L_Flash", "Guns_R_Flash"]:
        var tip := car.find_child(nm, true, false) as Node3D
        if tip:
            sum += tip.global_position
            count += 1
    if count > 0:
        return sum / float(count) + _aim_dir(car) * 0.4
    var size: Vector3 = car.get("size")
    var front := -car.global_transform.basis.z.normalized()
    return car.global_position + Vector3(0, size.y * 0.75, 0) + front * (size.z * 0.5 + 0.5)


func _aim_dir(car: Node3D) -> Vector3:
    var guns := _guns(car)
    if not guns.is_empty():       # jidhar nali, udhar gola (model ki nali +Z par hai)
        return (guns[0] as Node3D).global_transform.basis.z.normalized()
    var size: Vector3 = car.get("size")
    var front := -car.global_transform.basis.z.normalized()
    return (front * RANGE + Vector3(0, -size.y * 0.75, 0)).normalized()


# gole wale raaste par pehli rukawat (ya zameen)
func _aim_point(car: Node3D) -> Vector3:
    var from := _muzzle(car)
    var dir := _aim_dir(car)
    var reach := (from.y - 0.05) / maxf(-dir.y, 0.01)
    var to := from + dir * minf(reach, 80.0)
    var q := PhysicsRayQueryParameters3D.create(from, to)
    var skip: Array[RID] = [(car as CollisionObject3D).get_rid()]
    var player := main_node.get("player") as CharacterBody3D
    if player:
        skip.append(player.get_rid())
    q.exclude = skip
    var hit := car.get_world_3d().direct_space_state.intersect_ray(q)
    if hit.is_empty():
        return to
    return hit["position"]


func _draw_aim_stick() -> void:
    var c := _aim_base()
    var v := _aim_stick()
    var white := Color(1, 1, 1, 0.85)
    sight.draw_circle(c, AIM_R, Color(0.04, 0.06, 0.09, 0.3))
    sight.draw_arc(c, AIM_R, 0.0, TAU, 40, Color(1, 1, 1, 0.45), 3.0, true)
    for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
        var at: Vector2 = c + d * (AIM_R - 16.0)
        var side := Vector2(-d.y, d.x)
        sight.draw_colored_polygon(PackedVector2Array([at + d * 11.0, at - d * 7.0 + side * 12.0, at - d * 7.0 - side * 12.0]), white)
    var knob := c + v * 40.0
    sight.draw_circle(knob, 30.0, Color(1.0, 0.6, 0.15, 0.7) if aim_finger != -1 else Color(1, 1, 1, 0.4))
    sight.draw_arc(knob, 30.0, 0.0, TAU, 32, white, 3.0, true)


func _draw_sight() -> void:
    _draw_aim_stick()
    var cam := main_node.get("cam") as Camera3D
    if cam == null or cam.is_position_behind(sight_at):
        return
    var p := cam.unproject_position(sight_at)
    var red := Color(1.0, 0.2, 0.1, 0.95)
    sight.draw_arc(p, 34.0, 0.0, TAU, 32, Color(0, 0, 0, 0.7), 8.0)
    sight.draw_arc(p, 34.0, 0.0, TAU, 32, red, 4.0)
    for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
        sight.draw_line(p + d * 18.0, p + d * 52.0, red, 4.0)
    sight.draw_circle(p, 5.0, red)


# tank se jo gaari takraye woh tabah
func _crush(car: Node3D) -> void:
    var asar := get_tree().get_first_node_in_group("asar")
    if asar == null:
        return
    var size: Vector3 = car.get("size")
    var mine := car.global_transform.basis.orthonormalized()
    var my_speed := absf(float(car.get("speed")))
    for g in ["vehicles", "police_car"]:
        for n in get_tree().get_nodes_in_group(g):
            var other := n as Node3D
            if other == null or other == car or other.has_meta("wreck") or is_tank(other):
                continue
            var v = other.get("speed")
            if my_speed < 0.5 and (v == null or absf(float(v)) < 0.5):
                continue
            var s = other.get("size")
            var os: Vector3 = s if s != null else Vector3(1.9, 1.7, 4.3)
            var theirs := other.global_transform.basis.orthonormalized()
            var rel := other.global_position - car.global_position
            if absf(rel.y) > 2.5:
                continue
            var ex := absf(theirs.x.dot(mine.x)) * os.x / 2.0 + absf(theirs.z.dot(mine.x)) * os.z / 2.0
            var ez := absf(theirs.x.dot(mine.z)) * os.x / 2.0 + absf(theirs.z.dot(mine.z)) * os.z / 2.0
            if absf(rel.dot(mine.x)) > size.x / 2.0 + ex + 0.6 or absf(rel.dot(mine.z)) > size.z / 2.0 + ez + 0.6:
                continue
            # tank malbe par se guzar jaye, atke nahi
            if car is PhysicsBody3D and other is PhysicsBody3D:
                (car as PhysicsBody3D).add_collision_exception_with(other)
            asar.call("_explode_car", other)


# abhi jo gaari chala rahe hain woh tope gaari ho to [gaari, intezar]
func _tank() -> Array:
    if not bool(main_node.get("driving")):
        return []
    var drive = main_node.get("drive")
    if drive == null or not is_instance_valid(drive.get("car")):
        return []
    var car := drive.get("car") as Node3D
    var size: Vector3 = car.get("size")
    for t in TANKS:
        if size.is_equal_approx(t[0]):
            return [car, t[1]]
    return []


func _input(event: InputEvent) -> void:
    if not panel.visible:
        finger = -1
        aim_finger = -1
        want = false
        return
    if event is InputEventScreenDrag and event.index == aim_finger:
        aim_pos = event.position
        get_viewport().set_input_as_handled()
    elif event is InputEventScreenTouch:
        if event.pressed and panel.get_global_rect().has_point(event.position):
            finger = event.index
            want = true
            get_viewport().set_input_as_handled()
        elif event.pressed and event.position.distance_to(_aim_base()) < AIM_R * 1.1:
            aim_finger = event.index
            aim_pos = event.position
            get_viewport().set_input_as_handled()
        elif not event.pressed and event.index == aim_finger:
            aim_finger = -1
            get_viewport().set_input_as_handled()
        elif not event.pressed and event.index == finger:
            finger = -1
            get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
    var tank := _tank()
    panel.visible = not tank.is_empty() and not get_tree().paused
    wait = maxf(wait - delta, 0.0)
    var moved: Vector2 = preload("res://layout.gd").off("cannon")
    panel.offset_left = -445.0 + moved.x
    panel.offset_right = -295.0 + moved.x
    panel.offset_top = -555.0 + moved.y
    panel.offset_bottom = -405.0 + moved.y
    sight.visible = panel.visible
    if sight.visible:
        sight.queue_redraw()
    if panel.visible and want and wait <= 0.0:
        want = false
        wait = tank[1]
        _fire(tank[0])


func _fire(car: Node3D) -> void:
    var dir := _aim_dir(car)
    var shot := MeshInstance3D.new()
    var ball := SphereMesh.new()
    ball.radius = 0.22
    ball.height = 0.44
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = Color(1.0, 0.75, 0.2)
    ball.material = mat
    shot.mesh = ball
    add_child(shot)
    shot.global_position = _muzzle(car)
    var rid := (car as CollisionObject3D).get_rid() if car is CollisionObject3D else RID()
    shots.append([shot, dir, 0.0, rid])
    Input.vibrate_handheld(120)


func _physics_process(delta: float) -> void:
    var tank := _tank()
    if not tank.is_empty():
        _turn_gun(tank[0], delta)
        _crush(tank[0])
        sight_at = _aim_point(tank[0])
    if shots.is_empty():
        return
    var rocket := get_tree().get_first_node_in_group("rocket")
    var player := main_node.get("player") as CharacterBody3D
    var space := (main_node.get("player") as Node3D).get_world_3d().direct_space_state
    for f in shots.duplicate():
        var shot: MeshInstance3D = f[0]
        f[2] += delta
        var from := shot.global_position
        var to: Vector3 = from + f[1] * SPEED * delta
        var q := PhysicsRayQueryParameters3D.create(from, to)
        var skip: Array[RID] = [f[3]]
        if player:
            skip.append(player.get_rid())
        q.exclude = skip
        var hit := space.intersect_ray(q)
        var boom: bool = f[2] > 2.5 or to.y <= 0.05 or not hit.is_empty()
        var at: Vector3 = hit["position"] if not hit.is_empty() else to
        shot.global_position = at
        if boom:
            shots.erase(f)
            shot.queue_free()
            if rocket:
                rocket.call("_explode", at)
