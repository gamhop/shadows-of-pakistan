extends CanvasLayer

# Tope gaari chalate waqt TOPE button. Dhamaka rocket wala hi istemaal hota hai.

# gaari ka size (city.gd ka collider) : agle gole tak intezar
const TANKS := [[Vector3(3.4, 2.8, 6.6), 0.35], [Vector3(3.7, 3.0, 9.0), 1.5]]
const SPEED := 80.0

var main_node: Node
var panel: Panel
var finger := -1
var wait := 0.0
var shots: Array = []        # [node, rukh, umar, gaari ka rid]


func _ready() -> void:
    main_node = get_parent()
    layer = 10
    panel = Panel.new()
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var box := StyleBoxFlat.new()
    box.bg_color = Color(0.8, 0.2, 0.1, 0.55)
    box.border_color = Color(1, 1, 1, 0.7)
    box.set_border_width_all(3)
    box.set_corner_radius_all(90)
    panel.add_theme_stylebox_override("panel", box)
    add_child(panel)
    panel.anchor_left = 0.5
    panel.anchor_right = 0.5
    panel.anchor_top = 1.0
    panel.anchor_bottom = 1.0
    panel.offset_left = -90.0
    panel.offset_right = 90.0
    panel.offset_top = -340.0
    panel.offset_bottom = -160.0
    var word := Label.new()
    word.text = "CANNON"
    word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    word.add_theme_font_size_override("font_size", 40)
    panel.add_child(word)
    word.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    panel.visible = false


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
        return
    if event is InputEventScreenTouch:
        if event.pressed and panel.get_global_rect().has_point(event.position):
            finger = event.index
            get_viewport().set_input_as_handled()
        elif not event.pressed and event.index == finger:
            finger = -1
            get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
    var tank := _tank()
    panel.visible = not tank.is_empty() and not get_tree().paused
    wait = maxf(wait - delta, 0.0)
    if panel.visible and finger != -1 and wait <= 0.0:
        wait = tank[1]
        _fire(tank[0])


func _fire(car: Node3D) -> void:
    var size: Vector3 = car.get("size")
    var front := -car.global_transform.basis.z.normalized()
    var dir := (front + Vector3(0, -0.035, 0)).normalized()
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
    shot.global_position = car.global_position + Vector3(0, size.y * 0.75, 0) + front * (size.z * 0.5 + 0.5)
    var rid := (car as CollisionObject3D).get_rid() if car is CollisionObject3D else RID()
    shots.append([shot, dir, 0.0, rid])
    Input.vibrate_handheld(120)


func _physics_process(delta: float) -> void:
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
