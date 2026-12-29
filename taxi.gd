extends CanvasLayer

# Mission 1: TAXI. Peeli taxi mein sawari uthao, waqt par manzil pahunchao, kiraya lo.

const Roads := preload("res://roads.gd")
const AvatarScript := preload("res://avatar.gd")
const Sedan := preload("res://sedan.gd")

const PITCH := 65.0
const REACH := 12.0          # itne qareeb ruko to sawari baithti / utarti hai
const COLORS := [Color(0.92, 0.92, 0.88), Color(0.6, 0.75, 0.85), Color(0.2, 0.4, 0.3), Color(0.45, 0.15, 0.18), Color(0.2, 0.25, 0.4)]

enum { OFF, PICK, RIDE, DONE }

var main_node: Node
var btn: Button
var info: Label
var state := OFF
var rider: Node3D            # sawari (khari hui)
var beacon: MeshInstance3D   # manzil par peela minar
var taxi: Node3D             # jo taxi is mission ne di
var arrow: MeshInstance3D    # sawari ke sar par peela teer (saathiyon jaisa)
var arrow_t := 0.0
var time_left := 0.0
var fare := 0
var rides := 0
var wait := 0.0
var was_in := false         # taxi mein baithne ka lamha pakarne ke liye


func _ready() -> void:
    main_node = get_parent()
    layer = 9    # menus (10+) ke neeche
    process_mode = Node.PROCESS_MODE_ALWAYS    # pause par likhai chhupa sake
    var root := Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    btn = Button.new()
    btn.focus_mode = Control.FOCUS_NONE
    btn.add_theme_font_size_override("font_size", 28)
    root.add_child(btn)
    btn.anchor_left = 0.5
    btn.anchor_right = 0.5
    btn.offset_left = -520.0
    btn.offset_right = -290.0
    btn.offset_top = 165.0
    btn.offset_bottom = 231.0
    btn.pressed.connect(_on_btn)
    info = Label.new()
    info.mouse_filter = Control.MOUSE_FILTER_IGNORE
    info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    info.add_theme_font_size_override("font_size", 34)
    info.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
    info.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
    info.add_theme_constant_override("outline_size", 8)
    root.add_child(info)
    info.anchor_left = 0.5
    info.anchor_right = 0.5
    info.offset_left = -270.0
    info.offset_right = 430.0
    info.offset_top = 250.0
    info.offset_bottom = 300.0


func _on_btn() -> void:
    if state != OFF:
        _stop("Taxi job stopped")
        return
    var car := _car()
    if car == null or not car.has_meta("taxi"):
        if not _give_taxi():
            _toast("Go to the city first")
            return
        _toast("A yellow taxi is on the road. Sit in it to start")
        return
    _start()


func _start() -> void:
    rides = 0
    _new_rider()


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


# asal naqshe wali jagah p ke aas paas sadak (x lakeer): [shehar, markaz]
func _city_at(p: Vector3) -> int:
    for i in Roads.CITY_POS.size():
        var c: Vector3 = Roads.CITY_POS[i]
        if absf(p.x - c.x) < Roads.half(i) - 70.0 and absf(p.z - c.z) < Roads.half(i) - 70.0:
            return i
    return -1


# qareeb ki taxi: nazdeeki sadak ke kinare
func _give_taxi() -> bool:
    var city := main_node.get("city") as Node3D
    var here := _here() + Roads.offset()
    var i := _city_at(here)
    if city == null or i < 0:
        return false
    var c: Vector3 = Roads.CITY_POS[i]
    var line := c.x + roundf((here.x - c.x + PITCH / 2.0) / PITCH) * PITCH - PITCH / 2.0
    var side := 4.1 if here.x > line else -4.1
    var at := Vector3(line + side, 0.1, here.z + 6.0) - Roads.offset()
    if taxi and is_instance_valid(taxi) and taxi != _car():
        taxi.queue_free()
    if not Sedan.make(city, city.to_local(at), 0.0, 7):
        return false
    taxi = city.get("last_vehicle") as Node3D
    return true


# kisi bhi sadak (dono rukh) ke kinare jagah, abhi ki jagah se near..far meter door: [jagah, munh ka rukh]
func _spot(near: float, far: float) -> Array:
    var here := _here() + Roads.offset()
    var i := maxi(_city_at(here), 0)
    var c: Vector3 = Roads.CITY_POS[i]
    var lim := Roads.half(i) - 90.0
    var best := Vector3(c.x - PITCH / 2.0 + 6.0, 0.08, c.z)
    var face := PI / 2.0
    for n in 60:
        var across := randf() < 0.5          # true: sadak x ke rukh chalti hai
        var a := randf() * TAU
        var p := here + Vector3(cos(a), 0, sin(a)) * randf_range(near, far)
        p.x = clampf(p.x, c.x - lim, c.x + lim)
        p.z = clampf(p.z, c.z - lim, c.z + lim)
        var q := p - c
        if across:
            var lz := roundf((q.z + PITCH / 2.0) / PITCH) * PITCH - PITCH / 2.0
            var mx := roundf(q.x / PITCH) * PITCH + randf_range(-18.0, 18.0)
            best = Vector3(c.x + mx, 0.08, c.z + lz + 6.0)
            face = 0.0
        else:
            var lx := roundf((q.x + PITCH / 2.0) / PITCH) * PITCH - PITCH / 2.0
            var mz := roundf(q.z / PITCH) * PITCH + randf_range(-18.0, 18.0)
            best = Vector3(c.x + lx + 6.0, 0.08, c.z + mz)
            face = PI / 2.0
        var d := Vector2(best.x - here.x, best.z - here.z).length()
        if d >= near * 0.8 and d <= far * 1.2 and absf(best.x - c.x) <= lim and absf(best.z - c.z) <= lim:
            break
    return [best - Roads.offset(), face]


func _new_rider() -> void:
    _clear()
    var spot := _spot(70.0, 450.0)
    var at: Vector3 = spot[0]
    rider = AvatarScript.new()
    var k: Color = COLORS[randi() % COLORS.size()]
    rider.call("configure", {"kameez": k, "shalwar": k, "headwear": randi() % 2, "beard": randf() < 0.5})
    main_node.add_child(rider)
    rider.global_position = at
    rider.rotation.y = float(spot[1])     # sadak ki taraf munh
    var arm = rider.get("arm_r")
    if arm:
        (arm as Node3D).rotation.x = 2.7      # haath utha kar bula raha hai
    # sar ke ooper wahi teer jo saathiyon par hai, rang peela
    var cone := CylinderMesh.new()      # neeche ki taraf nok
    cone.top_radius = 0.05
    cone.bottom_radius = 0.0
    cone.height = 0.2
    cone.radial_segments = 4
    var glow := StandardMaterial3D.new()
    glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    glow.albedo_color = Color(1.0, 0.85, 0.1)
    cone.material = glow
    arrow = MeshInstance3D.new()
    arrow.mesh = cone
    arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    arrow.visibility_range_end = 150.0
    arrow.position.y = 2.25
    rider.add_child(arrow)
    _mark(at, "Passenger")
    state = PICK


# sawari gaari ke saath utar kar khari ho jaye
func _drop_rider() -> void:
    var car := _car()
    if rider and is_instance_valid(rider) and car:
        var side := car.global_transform.basis.x
        side.y = 0.0
        var at := car.global_position + side.normalized() * 1.9
        at.y = 0.08
        rider.global_position = at
        rider.visible = true
        if arrow and is_instance_valid(arrow):
            arrow.visible = false
        var arm = rider.get("arm_r")
        if arm:
            (arm as Node3D).rotation.x = 0.0
    if beacon:
        beacon.visible = false
    var map := _map()
    if map and map.get("has_dest") and str(map.get("dest_name")) in ["Passenger", "Drop-off"]:
        map.call("_clear_dest")


func _mark(at: Vector3, title: String) -> void:
    if beacon == null:
        var cm := CylinderMesh.new()
        cm.top_radius = 1.2
        cm.bottom_radius = 1.2
        cm.height = 1.0
        cm.cap_top = false
        cm.cap_bottom = false
        var m := StandardMaterial3D.new()
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        m.cull_mode = BaseMaterial3D.CULL_DISABLED
        m.albedo_color = Color(1.0, 0.8, 0.1, 0.28)
        cm.material = m
        beacon = MeshInstance3D.new()
        beacon.mesh = cm
        beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        main_node.add_child(beacon)
    beacon.global_position = at + Vector3(0, 0.5, 0)
    beacon.visible = true
    var map := _map()
    if map:
        var real := at + Roads.offset()
        map.set("dest", Vector2(real.x, real.z))
        map.set("dest_name", title)
        map.set("has_dest", true)
        var me: Array = map.call("_me")
        if not me.is_empty():
            map.call("_make_route", me[0])


func _map() -> Node:
    for c in main_node.get_children():
        var s: Script = c.get_script()
        if s and s.resource_path == "res://map.gd":
            return c
    return null


func _clear() -> void:
    if rider and is_instance_valid(rider):
        rider.queue_free()
    rider = null
    if beacon:
        beacon.visible = false
    var map := _map()
    if map and map.get("has_dest") and str(map.get("dest_name")) in ["Passenger", "Drop-off"]:
        map.call("_clear_dest")


func _stop(msg: String) -> void:
    state = OFF
    _clear()
    _toast(msg)


func _toast(msg: String) -> void:
    var sv = main_node.get("survival")
    if sv:
        sv.call("_show_toast", msg)


# zameen par faasla
func _dist(a: Vector3, b: Vector3) -> float:
    return Vector2(a.x - b.x, a.z - b.z).length()


func _process(delta: float) -> void:
    if arrow and is_instance_valid(arrow) and arrow.visible:
        arrow_t += delta
        arrow.position.y = 2.25 + sin(arrow_t * 5.0) * 0.14
        arrow.rotate_y(delta * 2.0)
    var paused := get_tree().paused
    btn.visible = false    # ON/OFF ab MISSION menu mein
    info.visible = not paused and state != OFF
    btn.text = "TAXI JOB" if state == OFF else "STOP TAXI"
    if paused:
        return
    var car := _car()
    var in_taxi := car != null and car.has_meta("taxi") and not car.has_meta("wreck")
    if not in_taxi:
        was_in = false
        if state != OFF:
            _stop("You left the taxi. Job stopped")
    elif not was_in and _city_at(_here() + Roads.offset()) >= 0:
        was_in = true
        if state == OFF:
            _start()       # baithte hi kaam khud shuru
    if state == OFF:
        return
    if bool(main_node.get("dying")):
        _stop("Mission khatam")
        return
    var stopped := in_taxi and absf(float(car.get("speed"))) < 2.0
    var target := beacon.global_position
    var d := _dist(_here(), target)
    match state:
        PICK:
            info.text = "Passenger %d m away" % int(d)
            if stopped and d < REACH:
                if rider and is_instance_valid(rider):
                    rider.visible = false
                var to: Vector3 = _spot(250.0, 900.0)[0]
                var way := absf(to.x - target.x) + absf(to.z - target.z)
                var pace := float(Engine.get_meta("car_speed", 0.7))
                time_left = 35.0 + way / (12.0 * pace)
                fare = 100 + int(way * 0.6)
                _mark(to, "Drop-off")
                state = RIDE
                _toast("Passenger is in. Fare Rs %d" % fare)
        RIDE:
            time_left -= delta
            info.text = "Drop-off %d m   |   %d sec   |   Rs %d" % [int(d), int(ceil(maxf(time_left, 0.0))), fare]
            if time_left <= 0.0:
                _toast("Too late, the passenger left")
                _clear()
                state = DONE
                wait = 3.0
            elif stopped and d < REACH:
                var eco = main_node.get("economy")
                if eco:
                    eco.call("add_money", fare)
                    eco.call("save_game")
                rides += 1
                _toast("You arrived! You got Rs %d" % fare)
                _drop_rider()
                state = DONE
                wait = 3.0
        DONE:
            info.text = "Sawariyan: %d" % rides
            wait -= delta
            if wait <= 0.0:
                _new_rider()
