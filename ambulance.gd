extends CanvasLayer

# Mission: AMBULANCE. Mareez uthao, siren ke saath hospital pohanchao.
# Takkar se mareez ki halat girti hai. Jitni achhi halat, utna zyada inaam.

const Roads := preload("res://roads.gd")
const AvatarScript := preload("res://avatar.gd")

const REACH := 12.0
const LOAD_TIME := 2.5
const MODEL := "three_suv"

enum { OFF, GO, LOADING, CARRY, DONE }

var main_node: Node
var state := OFF
var btn: Button
var info: Label
var patient: Node3D
var beacon: MeshInstance3D
var hospital: Node3D
var van: Node3D              # jo ambulance is mission ne di
var lamps: Array = []
var siren: AudioStreamPlayer3D
var health := 100.0
var drain := 1.0
var pay := 0
var saved := 0
var wait := 0.0
var was_in := false
var last_speed := 0.0
var tick := 0.0
var clock := 0.0


func _ready() -> void:
    main_node = get_parent()
    layer = 9    # menus (10+) ke neeche
    process_mode = Node.PROCESS_MODE_ALWAYS    # pause par likhai chhupa sake
    var root := Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    btn = Button.new()
    btn.text = "STOP AMBULANCE"
    btn.focus_mode = Control.FOCUS_NONE
    btn.add_theme_font_size_override("font_size", 26)
    root.add_child(btn)
    btn.anchor_left = 0.5
    btn.anchor_right = 0.5
    btn.offset_left = -540.0
    btn.offset_right = -290.0
    btn.offset_top = 240.0
    btn.offset_bottom = 306.0
    btn.pressed.connect(_stop.bind("Ambulance job stopped"))
    btn.visible = false
    info = Label.new()
    info.mouse_filter = Control.MOUSE_FILTER_IGNORE
    info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    info.add_theme_font_size_override("font_size", 34)
    info.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
    info.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
    info.add_theme_constant_override("outline_size", 8)
    root.add_child(info)
    info.anchor_left = 0.5
    info.anchor_right = 0.5
    info.offset_left = -420.0
    info.offset_right = 420.0
    info.offset_top = 310.0
    info.offset_bottom = 360.0


# ---------------- ambulance gaari ----------------

func call_vehicle() -> void:
    var car := _car()
    if car and car.has_meta("ambulance"):
        return
    var city := main_node.get("city") as Node3D
    var taxi := _part("taxi.gd")
    if city == null or taxi == null:
        return
    var here := _here() + Roads.offset()
    var i: int = taxi.call("_city_at", here)
    if i < 0:
        _toast("Go to the city first")
        return
    var c: Vector3 = Roads.CITY_POS[i]
    var line := c.x + roundf((here.x - c.x + 32.5) / 65.0) * 65.0 - 32.5
    var at := Vector3(line + (4.1 if here.x > line else -4.1), 0.1, here.z + 8.0) - Roads.offset()
    if van and is_instance_valid(van) and van != car:
        van.queue_free()
    if not city.call("_make_model_vehicle", MODEL, city.to_local(at), 0.0):
        _toast("Ambulance is not available")
        return
    van = city.get("last_vehicle") as Node3D
    _convert(van)
    _toast("Ambulance is on the road. Sit in it to start")


func _flat(c: Color, glow := false) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    m.roughness = 0.35
    if glow:
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    return m


func _part_box(to: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    bm.material = mat
    mi.mesh = bm
    mi.position = at
    mi.visibility_range_end = 160.0
    mi.set_meta("lod", true)
    to.add_child(mi)
    return mi


func _whiten(n: Node, white: Material) -> void:
    var mi := n as MeshInstance3D
    if mi and mi.mesh:
        if mi.mesh is BoxMesh:
            (mi.mesh as BoxMesh).material = white
        else:
            for s in mi.mesh.get_surface_count():
                var m := mi.mesh.surface_get_material(s)
                if m and m.resource_name.begins_with("Paint"):
                    mi.set_surface_override_material(s, white)
    for c in n.get_children():
        _whiten(c, white)


# gaari ki body ke tikon, gaari ke apne hisaab (coordinates) mein
func _body_faces(car: Node3D) -> PackedVector3Array:
    var out := PackedVector3Array()
    var inv := car.global_transform.affine_inverse()
    for n in car.find_children("*", "MeshInstance3D", true, false):
        var mi := n as MeshInstance3D
        if mi.mesh:
            var xf := inv * mi.global_transform
            for v in mi.mesh.get_faces():
                out.append(xf * v)
    return out


# is unchai aur jagah par body bahar se kitni chaurai par hai
func _surface(tris: PackedVector3Array, side: float, y: float, z: float, size: Vector3) -> float:
    var from := Vector3(side * size.x, y, z)
    var dir := Vector3(-side, 0.0, 0.0)
    var best := 0.0
    for i in range(0, tris.size() - 2, 3):
        var a := tris[i]
        var b := tris[i + 1]
        var c := tris[i + 2]
        if minf(a.y, minf(b.y, c.y)) > y or maxf(a.y, maxf(b.y, c.y)) < y:
            continue
        if minf(a.z, minf(b.z, c.z)) > z or maxf(a.z, maxf(b.z, c.z)) < z:
            continue
        var hit = Geometry3D.ray_intersects_triangle(from, dir, a, b, c)
        if hit != null:
            best = maxf(best, hit.x * side)
    return best


# aam SUV ko ambulance banao: safed rang, lal patti, cross, batti aur naam
func _convert(car: Node3D) -> void:
    car.set_meta("ambulance", true)
    car.set("max_speed", 30.0)
    car.set("accel", 12.0)
    _whiten(car, _flat(Color(0.95, 0.96, 0.97)))
    var red := _flat(Color(0.8, 0.04, 0.04), true)
    var size: Vector3 = car.get("size")
    var tris := _body_faces(car)    # apne hisse lagane se pehle asal body
    var stripe := size.z * 0.62
    for side in [-1.0, 1.0]:
        # patti chhote tukron mein, har tukra body ki golai ke saath
        for i in 12:
            var z := -stripe / 2.0 + stripe * (i + 0.5) / 12.0
            var x := _surface(tris, side, 0.8, z, size)
            if x > 0.0:
                _part_box(car, Vector3(0.02, 0.12, stripe / 12.0), Vector3((x + 0.008) * side, 0.8, z), red)
        var cx := maxf(_surface(tris, side, 1.05, 1.05, size), _surface(tris, side, 1.05, 0.75, size))
        if cx > 0.0:
            _part_box(car, Vector3(0.012, 0.34, 0.1), Vector3((cx + 0.008) * side, 1.05, 0.9), red)
            _part_box(car, Vector3(0.012, 0.1, 0.34), Vector3((cx + 0.008) * side, 1.05, 0.9), red)
        var tx := 0.0
        for k in 7:
            tx = maxf(tx, _surface(tris, side, 1.02, -0.75 + 0.2 * k, size))
        if tx <= 0.0:
            tx = size.x / 2.0 - 0.2
        var name_tag := Label3D.new()
        name_tag.text = "AMBULANCE"
        name_tag.font_size = 64
        name_tag.pixel_size = 0.0032
        name_tag.modulate = Color(0.75, 0.02, 0.02)
        name_tag.outline_modulate = Color.WHITE
        name_tag.position = Vector3((tx + 0.012) * side, 1.02, -0.15)
        name_tag.rotation.y = PI / 2.0 * side
        name_tag.visibility_range_end = 80.0
        name_tag.set_meta("lod", true)
        car.add_child(name_tag)
    var top := size.y + 0.03
    _part_box(car, Vector3(1.2, 0.07, 0.3), Vector3(0, top, -0.2), _flat(Color(0.1, 0.1, 0.11)))
    lamps = [_part_box(car, Vector3(0.45, 0.14, 0.24), Vector3(-0.33, top + 0.09, -0.2), _flat(Color(1.0, 0.1, 0.05), true)),
        _part_box(car, Vector3(0.45, 0.14, 0.24), Vector3(0.33, top + 0.09, -0.2), _flat(Color(0.1, 0.35, 1.0), true))]
    siren = AudioStreamPlayer3D.new()
    siren.stream = _siren_sound()
    siren.unit_size = 12.0
    siren.max_distance = 90.0
    if AudioServer.get_bus_index("Horn") >= 0:
        siren.bus = "Horn"
    car.add_child(siren)


# do sur wala siren
func _siren_sound() -> AudioStreamWAV:
    var rate := 22050
    var n := rate
    var data := PackedByteArray()
    data.resize(n * 2)
    var phase := 0.0
    for i in n:
        phase += (960.0 if i < n / 2 else 720.0) / rate
        data.encode_s16(i * 2, int(sin(phase * TAU) * 6500.0))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = rate
    wav.data = data
    wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
    wav.loop_end = n
    return wav


# ---------------- hospital aur mareez ----------------

func _hospital_spot() -> Vector3:
    var taxi := _part("taxi.gd")
    var i: int = maxi(int(taxi.call("_city_at", _here() + Roads.offset())), 0)
    return Roads.CITY_POS[i] + Vector3(-65.0, 0.08, -36.5) - Roads.offset()


func _show_hospital() -> void:
    if hospital == null:
        hospital = Node3D.new()
        main_node.add_child(hospital)
        var white := _flat(Color(0.93, 0.94, 0.95))
        var red := _flat(Color(0.85, 0.05, 0.05), true)
        _part_box(hospital, Vector3(0.25, 6.0, 0.25), Vector3(0, 3.0, 0), white)
        _part_box(hospital, Vector3(0.2, 1.9, 3.6), Vector3(0, 6.6, 0), white)
        for x in [-0.12, 0.12]:
            _part_box(hospital, Vector3(0.03, 1.2, 0.36), Vector3(x, 7.0, 0), red)
            _part_box(hospital, Vector3(0.03, 0.36, 1.2), Vector3(x, 7.0, 0), red)
            var word := Label3D.new()
            word.text = "HOSPITAL"
            word.font_size = 96
            word.pixel_size = 0.005
            word.modulate = Color(0.75, 0.02, 0.02)
            word.position = Vector3(x * 1.2, 5.95, 0)
            word.rotation.y = PI / 2.0 if x > 0.0 else -PI / 2.0
            hospital.add_child(word)
    hospital.global_position = _hospital_spot() + Vector3(7.0, 0, -4.5)    # sadak ke kinare
    hospital.visible = true


func _new_patient() -> void:
    _clear()
    var taxi := _part("taxi.gd")
    var spot: Array = taxi.call("_spot", 120.0, 500.0)
    var at: Vector3 = spot[0]
    patient = AvatarScript.new()
    patient.call("configure", {"kameez": Color(0.75, 0.75, 0.7), "shalwar": Color(0.3, 0.3, 0.35), "headwear": 0, "beard": randf() < 0.5})
    main_node.add_child(patient)
    patient.global_position = at + Vector3(0, 0.18, 0)
    patient.rotation = Vector3(-PI / 2.0, randf() * TAU, 0)     # sadak par leta hua
    _mark(at, "Patient", Color(1.0, 0.15, 0.1, 0.3))
    health = 100.0
    var far := _dist(_here(), at) + _dist(at, _hospital_spot())
    drain = 100.0 / (45.0 + far / 9.0)        # waqt faasle ke hisab se
    pay = 300 + int(far * 0.7)
    state = GO
    _toast("Emergency! A patient needs help")


func _mark(at: Vector3, title: String, color: Color) -> void:
    if beacon == null:
        var cm := CylinderMesh.new()
        cm.top_radius = 1.6
        cm.bottom_radius = 1.6
        cm.height = 1.4
        cm.cap_top = false
        cm.cap_bottom = false
        beacon = MeshInstance3D.new()
        beacon.mesh = cm
        beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        main_node.add_child(beacon)
    var m := _flat(color, true)
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    beacon.material_override = m
    beacon.global_position = at + Vector3(0, 0.7, 0)
    beacon.visible = true
    var map := _part("map.gd")
    if map:
        var real := at + Roads.offset()
        map.set("dest", Vector2(real.x, real.z))
        map.set("dest_name", title)
        map.set("has_dest", true)
        var me: Array = map.call("_me")
        if not me.is_empty():
            map.call("_make_route", me[0])


func _clear() -> void:
    if patient and is_instance_valid(patient):
        patient.queue_free()
    patient = null
    if beacon:
        beacon.visible = false
    var map := _part("map.gd")
    if map and map.get("has_dest") and str(map.get("dest_name")) in ["Patient", "Hospital"]:
        map.call("_clear_dest")


# ---------------- madad ----------------

func _part(file: String) -> Node:
    for c in main_node.get_children():
        var sc: Script = c.get_script()
        if sc and sc.resource_path == "res://" + file:
            return c
    return null


func _car() -> Node3D:
    if not bool(main_node.get("driving")):
        return null
    var drive = main_node.get("drive")
    if drive == null or not is_instance_valid(drive.get("car")):
        return null
    return drive.get("car") as Node3D


func _here() -> Vector3:
    var car := _car()
    var who: Node3D = car if car else (main_node.get("player") as Node3D)
    return who.global_position


func _dist(a: Vector3, b: Vector3) -> float:
    return Vector2(a.x - b.x, a.z - b.z).length()


func _toast(msg: String) -> void:
    var sv = main_node.get("survival")
    if sv:
        sv.call("_show_toast", msg)


func _stop(msg: String) -> void:
    state = OFF
    _clear()
    if hospital:
        hospital.visible = false
    if siren and is_instance_valid(siren):
        siren.stop()
    _toast(msg)


# siren sun kar saamne wali gaariyan kinare ho jati hain
func _clear_road(car: Node3D) -> void:
    var front := -car.global_transform.basis.z
    for v in get_tree().get_nodes_in_group("vehicles"):
        var other := v as Node3D
        if other == null or other == car:
            continue
        var to := other.global_position - car.global_position
        var ahead := to.dot(front)
        if ahead > 0.0 and ahead < 35.0 and (to - front * ahead).length() < 6.0 \
                and (-other.global_transform.basis.z).dot(front) > 0.3:
            other.set("yield_t", 3.0)


func _process(delta: float) -> void:
    var paused := get_tree().paused
    btn.visible = false    # ON/OFF ab MISSION menu mein
    info.visible = not paused and state != OFF
    if paused:
        return
    var car := _car()
    var inside := car != null and car.has_meta("ambulance") and not car.has_meta("wreck")
    if not inside:
        was_in = false
        if state != OFF:
            _stop("You left the ambulance. Job stopped")
        return
    if not was_in:
        was_in = true
        if state == OFF and _part("taxi.gd") != null:
            saved = 0
            _show_hospital()
            _new_patient()
    if state == OFF:
        return
    if bool(main_node.get("dying")):
        _stop("Mission over")
        return

    var speed := float(car.get("speed"))
    var on := state == CARRY or state == GO
    clock += delta
    for i in lamps.size():
        if is_instance_valid(lamps[i]):
            (lamps[i] as Node3D).visible = not on or (int(clock * 5.0) % 2) == i
    if siren and is_instance_valid(siren):
        if on and not siren.playing:
            siren.play()
        elif not on and siren.playing:
            siren.stop()
    tick -= delta
    if on and tick <= 0.0:
        tick = 0.5
        _clear_road(car)

    var stopped := absf(speed) < 2.0
    var d := _dist(_here(), beacon.global_position)
    match state:
        GO:
            health -= drain * delta
            info.text = "Patient %d m   |   Condition %d%%" % [int(d), int(maxf(health, 0.0))]
            if stopped and d < REACH:
                state = LOADING
                wait = LOAD_TIME
        LOADING:
            wait -= delta
            info.text = "Loading the patient... keep still"
            if not stopped:
                state = GO
            elif wait <= 0.0:
                if patient and is_instance_valid(patient):
                    patient.visible = false
                _mark(_hospital_spot(), "Hospital", Color(0.1, 0.9, 0.35, 0.3))
                state = CARRY
                _toast("Patient is in. Drive to the hospital, carefully")
        CARRY:
            health -= drain * delta
            if absf(last_speed) - absf(speed) > 8.0:      # takkar
                health -= 15.0
                _toast("Crash! The patient is hurt")
            info.text = "Hospital %d m   |   Condition %d%%" % [int(d), int(maxf(health, 0.0))]
            if stopped and d < REACH and health > 0.0:
                saved += 1
                var money := int(pay * (0.5 + health / 200.0))
                if saved % 5 == 0:
                    money += 2000
                var eco = main_node.get("economy")
                if eco:
                    eco.call("add_money", money)
                    eco.call("save_game")
                _toast("Patient saved! Rs %d%s" % [money, "  (5 saved bonus)" if saved % 5 == 0 else ""])
                _clear()
                state = DONE
                wait = 4.0
        DONE:
            info.text = "Patients saved: %d" % saved
            wait -= delta
            if wait <= 0.0:
                _new_patient()
    if health <= 0.0 and (state == GO or state == CARRY):
        _toast("We lost the patient. Be faster next time")
        _clear()
        state = DONE
        wait = 4.0
    last_speed = speed
