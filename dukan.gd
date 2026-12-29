extends CanvasLayer

# Qareeb wali dukanein khulti hain (door wali band, taake phone halka rahe)

const SHOW := 38.0
const HIDE := 52.0
const MOST := 5
const FOOD := ["BURGER", "BIRYANI", "TIKKA", "KARAHI", "KABAB", "CHAI", "LASSI", "NAN", "PIZZA",
    "CAFE", "BAKERY", "SWEETS", "ICE CREAM", "PAYE", "FOOD", "PULAO", "GREEN TEA", "SNACKS", "FRUITS", "PHARMACY"]

var main_node: Node
var open_fronts: Dictionary = {}     # plate -> dukaan
var workers: Array = []              # [bazu, raftar, shuru]
var mats: Dictionary = {}
var scan := 0.0
var clock := 0.0
var btn: Button
var near_name := ""


func _ready() -> void:
    main_node = get_parent()
    layer = 10
    btn = Button.new()
    btn.focus_mode = Control.FOCUS_NONE
    btn.add_theme_font_size_override("font_size", 28)
    btn.pressed.connect(_buy)
    add_child(btn)
    btn.anchor_left = 0.5
    btn.anchor_right = 0.5
    btn.offset_left = -300.0
    btn.offset_right = 300.0
    btn.offset_top = 560.0
    btn.offset_bottom = 640.0
    btn.visible = false


func _mat(c: Color) -> StandardMaterial3D:
    if not mats.has(c):
        var m := StandardMaterial3D.new()
        m.albedo_color = c
        m.roughness = 0.9
        mats[c] = m
    return mats[c]


func _add(to: Node3D, mesh: Mesh, at: Vector3, c: Color) -> MeshInstance3D:
    var m := MeshInstance3D.new()
    m.mesh = mesh
    m.material_override = _mat(c)
    m.position = at
    m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    to.add_child(m)
    return m


func _box(to: Node3D, size: Vector3, at: Vector3, c: Color) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = size
    return _add(to, mesh, at, c)


func _round(to: Node3D, radius: float, height: float, at: Vector3, c: Color) -> MeshInstance3D:
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    mesh.radial_segments = 10
    mesh.rings = 1
    return _add(to, mesh, at, c)


# karigar: qameez, shalwar, sar, do bazu (bazu hilte hain)
func _man(to: Node3D, at: Vector3, shirt: Color, speed: float) -> void:
    var man := Node3D.new()
    man.position = at
    to.add_child(man)
    var skin := Color(0.72, 0.52, 0.38)
    for x in [-0.11, 0.11]:
        _box(man, Vector3(0.15, 0.8, 0.17), Vector3(x, 0.4, 0), shirt.darkened(0.45))
    _box(man, Vector3(0.46, 0.66, 0.24), Vector3(0, 1.13, 0), shirt)
    _round(man, 0.13, 0.26, Vector3(0, 1.61, 0), skin)
    _round(man, 0.14, 0.09, Vector3(0, 1.76, 0), Color(0.09, 0.07, 0.06))
    var arms: Array = []
    for x in [-0.30, 0.30]:
        var arm := Node3D.new()
        arm.position = Vector3(x, 1.40, 0)
        man.add_child(arm)
        _box(arm, Vector3(0.11, 0.34, 0.12), Vector3(0, -0.15, 0), shirt)
        _box(arm, Vector3(0.09, 0.30, 0.10), Vector3(0, -0.45, 0), skin)
        arms.append(arm)
    workers.append([arms, speed, randf() * 6.0, man])


func _build(plate: Label3D) -> Node3D:
    var front := Node3D.new()
    main_node.add_child(front)
    var out := plate.global_transform.basis.z.normalized()
    var at := plate.global_position - out * 0.32
    at.y = 0.08
    front.global_transform = Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), at)
    var title := plate.text
    var h := absi(title.hash())
    var paint := Color.from_hsv(float(h % 100) / 100.0, 0.55, 0.75)

    _box(front, Vector3(4.2, 2.6, 0.04), Vector3(0, 1.3, 0.03), Color(0.09, 0.08, 0.07))   # andar ka andhera
    _box(front, Vector3(4.3, 0.3, 0.12), Vector3(0, 2.72, 0.08), Color(0.45, 0.46, 0.48))  # utha hua shutter
    for x in [-2.15, 2.15]:
        _box(front, Vector3(0.14, 2.7, 0.14), Vector3(x, 1.35, 0.08), paint)

    if "TYRE" in title:
        for x in [-1.55, 1.55]:
            for i in 4:
                var tyre := TorusMesh.new()
                tyre.inner_radius = 0.2
                tyre.outer_radius = 0.42
                tyre.rings = 14
                tyre.ring_segments = 6
                _add(front, tyre, Vector3(x, 0.12 + i * 0.2, 0.75), Color(0.05, 0.05, 0.055))
        _box(front, Vector3(0.9, 0.5, 0.5), Vector3(0, 0.25, 1.1), Color(0.55, 0.12, 0.1))
        _man(front, Vector3(0.0, -0.25, 0.6), Color(0.2, 0.25, 0.4), 9.0)    # hathora
        _man(front, Vector3(-0.85, 0.0, 0.45), Color(0.35, 0.3, 0.2), 2.0)
    else:
        _box(front, Vector3(3.3, 0.95, 0.42), Vector3(0, 0.47, 1.1), paint.darkened(0.25))
        _box(front, Vector3(3.45, 0.08, 0.55), Vector3(0, 0.98, 1.1), Color(0.75, 0.72, 0.65))
        for row in 3:
            _box(front, Vector3(3.6, 0.05, 0.2), Vector3(0, 1.25 + row * 0.42, 0.16), Color(0.35, 0.24, 0.14))
            for i in 8:
                var goods := Color.from_hsv(float((h + row * 17 + i * 29) % 100) / 100.0, 0.6, 0.8)
                _box(front, Vector3(0.24, 0.22 + 0.04 * (i % 3), 0.14), Vector3(-1.55 + i * 0.44, 1.40 + row * 0.42, 0.18), goods)
        if _is_food(title):
            for x in [-1.2, -0.55]:
                _round(front, 0.24, 0.3, Vector3(x, 1.17, 1.1), Color(0.6, 0.62, 0.66))     # degh
            for i in 4:
                _round(front, 0.09, 0.08, Vector3(0.35 + i * 0.26, 1.06, 1.15), Color(0.82, 0.55, 0.22))
        else:
            for i in 4:
                _box(front, Vector3(0.3, 0.2, 0.25), Vector3(-1.2 + i * 0.8, 1.12, 1.1), paint.lightened(0.3))
        _named(front, title)
        _man(front, Vector3(-0.5, 0.0, 0.6), Color.from_hsv(float((h + 40) % 100) / 100.0, 0.4, 0.8), 5.0)
        _man(front, Vector3(0.95, 0.0, 0.6), Color(0.85, 0.85, 0.82), 2.0)
        var body := StaticBody3D.new()
        var shape := CollisionShape3D.new()
        var solid := BoxShape3D.new()
        solid.size = Vector3(3.4, 1.0, 0.5)
        shape.shape = solid
        shape.position = Vector3(0, 0.5, 1.1)
        body.add_child(shape)
        front.add_child(body)
    front.set_meta("title", title)
    return front


# board par jo naam, wahi saamaan
func _named(front: Node3D, title: String) -> void:
    if "BAKERY" in title or "SWEETS" in title:
        for i in 6:
            var loaf := _round(front, 0.09, 0.32, Vector3(-1.4 + i * 0.26, 1.11, 1.02), Color(0.72, 0.45, 0.18))
            loaf.rotation.z = PI / 2.0
        _round(front, 0.22, 0.18, Vector3(0.6, 1.11, 1.05), Color(0.93, 0.8, 0.75))     # cake
    elif "BURGER" in title:
        for i in 4:
            var x := 0.3 + i * 0.3
            _round(front, 0.12, 0.06, Vector3(x, 1.16, 1.05), Color(0.8, 0.52, 0.2))
            _round(front, 0.13, 0.04, Vector3(x, 1.21, 1.05), Color(0.3, 0.14, 0.08))
            _round(front, 0.12, 0.07, Vector3(x, 1.27, 1.05), Color(0.85, 0.58, 0.25))
    elif "CHAI" in title or "GREEN TEA" in title or "LASSI" in title or "CAFE" in title:
        for i in 6:
            _round(front, 0.05, 0.12, Vector3(0.2 + i * 0.2, 1.08, 1.0), Color(0.95, 0.95, 0.92))
    elif "MOBILE" in title:
        for i in 7:
            _box(front, Vector3(0.14, 0.02, 0.28), Vector3(-1.3 + i * 0.42, 1.04, 1.1), Color(0.05, 0.06, 0.09))


func _is_food(title: String) -> bool:
    for word in FOOD:
        if word in title:
            return true
    return false


func _buy() -> void:
    var eco = main_node.get("economy")
    var survival = main_node.get("survival")
    if eco == null or survival == null:
        return
    var medicine := "PHARMACY" in near_name
    var price := 400 if medicine else 160
    var gain := 50.0 if medicine else 20.0
    if float(main_node.get("health")) >= 100.0:
        survival.call("_show_toast", "Health is already full")
    elif not eco.call("spend", price):
        survival.call("_show_toast", "Not enough money: you need Rs %d" % price)
    else:
        main_node.set("health", minf(float(main_node.get("health")) + gain, 100.0))
        survival.call("_show_toast", "%s  Health +%d" % [near_name, int(gain)])


func _rescan(me: Vector3) -> void:
    for plate in open_fronts.keys():
        if not is_instance_valid(plate) or plate.global_position.distance_to(me) > HIDE:
            open_fronts[plate].queue_free()
            open_fronts.erase(plate)
    var close: Array = []
    for plate in get_tree().get_nodes_in_group("dukan"):
        if not open_fronts.has(plate) and plate.global_position.distance_to(me) < SHOW:
            close.append(plate)
    close.sort_custom(func(x, y): return x.global_position.distance_squared_to(me) < y.global_position.distance_squared_to(me))
    for plate in close:
        if open_fronts.size() >= MOST:
            break
        open_fronts[plate] = _build(plate)


func _process(delta: float) -> void:
    var player := main_node.get("player") as Node3D
    if player == null:
        return
    var me := player.global_position
    scan -= delta
    if scan <= 0.0:
        scan = 0.7
        _rescan(me)
    clock += delta
    for w in workers.duplicate():
        if not is_instance_valid(w[3]):
            workers.erase(w)
            continue
        var swing := sin(clock * w[1] + w[2])
        w[0][0].rotation.x = -0.9 + swing * 0.25
        w[0][1].rotation.x = -0.9 - swing * 0.55

    near_name = ""
    if not bool(main_node.get("driving")) and not get_tree().paused:
        for front in open_fronts.values():
            var counter: Vector3 = front.global_transform * Vector3(0, 0.5, 1.6)
            if counter.distance_to(me) < 2.4 and _is_food(front.get_meta("title")):
                near_name = front.get_meta("title")
    btn.visible = near_name != ""
    if btn.visible:
        var medicine := "PHARMACY" in near_name
        btn.text = "%s:  %s  Rs %d" % [near_name, "medicine" if medicine else "eat", 400 if medicine else 160]
