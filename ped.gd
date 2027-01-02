extends Node3D

const AvatarScript := preload("res://avatar.gd")
const AxeKit := preload("res://axe_kit.gd")
const GEAR_FAR := 45.0
const AsliLog := preload("res://asli_log.gd")
const KAMEEZ := [Color(0.92, 0.92, 0.88), Color(0.6, 0.75, 0.85), Color(0.55, 0.55, 0.55), Color(0.5, 0.38, 0.28), Color(0.2, 0.4, 0.3), Color(0.45, 0.15, 0.18), Color(0.2, 0.25, 0.4)]
const SKINS := [Color(0.86, 0.67, 0.52), Color(0.74, 0.54, 0.4), Color(0.62, 0.44, 0.32)]
const CAPS := [Color(0.46, 0.34, 0.21), Color(0.9, 0.9, 0.85), Color(0.2, 0.2, 0.22)]

var orient := 0
var line_c := 0.0
var lo := -90.0
var hi := 90.0
var t := 0.0
var dir := 1.0
var speed := 1.3
var seed_v := 1
var avatar: Node3D
var health := 100.0
var dead := false
var dead_t := 0.0
var gear := ""             # marne par yehi cheez sadak par girti hai
var panic_t := 0.0
var angry_t := 0.0
var punch_cd := 0.0
var off_path := false    # larai ke liye apni raah se hata hua
var body: Body
var asli: Node3D           # qareeb ho to haddiyon wala model (asli_log.gd)
var cloth := Color.WHITE


# goli ko lagne wala jism (layer 2: chalne mein rukawat nahi banta)
class Body extends StaticBody3D:
    var owner_ped: Node
    var dead := false

    func take_damage(amount: float, hit_pos: Vector3 = Vector3.ZERO, hit_dir: Vector3 = Vector3.ZERO, head: bool = false) -> void:
        owner_ped.hurt(amount * (3.0 if head else 1.0), hit_pos, hit_dir)


func _ready() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_v
    var k: Color = KAMEEZ[rng.randi() % KAMEEZ.size()]
    var sh: Color = k if rng.randf() < 0.7 else KAMEEZ[rng.randi() % KAMEEZ.size()]
    cloth = k
    avatar = AvatarScript.new()
    avatar.call("configure", {
        "kameez": k,
        "shalwar": sh,
        "skin": SKINS[rng.randi() % SKINS.size()],
        "cap_color": CAPS[rng.randi() % CAPS.size()],
        "headwear": rng.randi() % 2,
        "beard": rng.randf() < 0.5,
        "height_scale": rng.randf_range(0.93, 1.04),
    })
    add_child(avatar)
    avatar.visible = false
    speed = rng.randf_range(1.1, 1.6)
    _gear(rng.randf())
    body = Body.new()
    body.owner_ped = self
    body.collision_layer = 2
    body.collision_mask = 0
    var shape := CapsuleShape3D.new()
    shape.radius = 0.35
    shape.height = 1.8
    var cs := CollisionShape3D.new()
    cs.shape = shape
    cs.position.y = 0.9
    body.add_child(cs)
    add_child(body)
    add_to_group("civil")
    _place()


# har aadmi ke paas kuch nahi hota: kisi ke paas kulhari, lathi ya bandook
func _gear(roll: float) -> void:
    if roll >= 0.40:
        return
    var hand: Node3D = avatar.get("elbow_r")
    var back: Node3D = avatar.get("body")
    if hand == null or back == null:
        return
    var h := Vector3(0.0, 0.3, -1.0).normalized()
    var f := Vector3(0.0, -1.0, -0.3).normalized()
    var grip := Basis(h, f.cross(h), f)      # haath mein: sir aage ki taraf
    var up := Vector3(0.5, 0.866, 0.0)
    if roll < 0.18:
        var k := 2 if roll < 0.10 else 0
        gear = "axe:%d" % k
        var axe := AxeKit.make(k, GEAR_FAR)
        if axe:
            hand.add_child(axe)
            axe.transform = Transform3D(grip.scaled(axe.scale), Vector3(0, -0.27, 0))
    elif roll < 0.23:        # bari kulhari peeth par
        gear = "axe:1"
        var big := AxeKit.make(1, GEAR_FAR)
        if big:
            back.add_child(big)
            var b := Basis(up, Vector3.BACK, up.cross(Vector3.BACK))
            big.transform = Transform3D(b.scaled(big.scale), Vector3(0, 0.25, 0.18) - up * 0.5)
    elif roll < 0.27:        # hathora haath mein
        gear = "axe:3"
        var maul := AxeKit.make(3, GEAR_FAR)
        if maul:
            hand.add_child(maul)
            maul.transform = Transform3D(grip.scaled(maul.scale), Vector3(0, -0.27, 0))
    elif roll < 0.33:        # lathi
        gear = "lathi"
        var stick := MeshInstance3D.new()
        var cm := CylinderMesh.new()
        cm.top_radius = 0.022
        cm.bottom_radius = 0.022
        cm.height = 1.2
        cm.radial_segments = 6
        cm.rings = 1
        var m := StandardMaterial3D.new()
        m.albedo_color = Color(0.36, 0.23, 0.12)
        cm.material = m
        stick.mesh = cm
        stick.visibility_range_end = GEAR_FAR
        hand.add_child(stick)
        stick.transform = Transform3D(Basis(f, h, f.cross(h)), Vector3(0, -0.27, 0) + h * 0.3)
    elif ResourceLoader.exists("res://assets/models/rifle.glb"):     # bandook peeth par
        gear = "rifle:1"
        var gun := (load("res://assets/models/rifle.glb") as PackedScene).instantiate() as Node3D
        back.add_child(gun)
        var y := Vector3(0.866, -0.5, 0.0)
        var gb := Basis(y.cross(-up), y, -up)
        gun.transform = Transform3D(gb.scaled(Vector3.ONE * 0.8), Vector3(0, 0.25, 0.18))
        for mi in gun.find_children("*", "MeshInstance3D", true, false):
            (mi as MeshInstance3D).visibility_range_end = GEAR_FAR


func hurt(amount: float, hit_pos: Vector3, hit_dir: Vector3) -> void:
    if dead:
        return
    health -= amount
    get_tree().call_group("asar", "blood", hit_pos, hit_dir, global_position.y, health <= 0.0)
    get_tree().call_group("civil", "panic", global_position)
    var police := get_tree().get_first_node_in_group("police")
    if health <= 0.0:
        _die()
    if health > 0.0:
        angry_t = 15.0
    if health > 0.0 and police:
        police.call("report", "assault", global_position, self)


func _die() -> void:
    dead = true
    get_tree().call_group("paisa", "drop_ped", self)
    if asli:
        asli.call("die")
    body.dead = true
    body.collision_layer = 0
    dead_t = 25.0
    var tw := avatar.create_tween()
    tw.set_parallel(true)
    tw.tween_property(avatar, "rotation:x", -PI / 2.0, 0.35)
    tw.tween_property(avatar, "position:y", 0.18, 0.35)
    var police := get_tree().get_first_node_in_group("police")
    if police:
        police.call("report", "kill", global_position, self)


# goli ya dhamake ki awaz: door bhaago
func panic(from: Vector3) -> void:
    if dead or global_position.distance_to(from) > 30.0:
        return
    var me := global_position
    var away := me.z - from.z if orient == 0 else me.x - from.x
    dir = 1.0 if away >= 0.0 else -1.0
    panic_t = 7.0


func blast(at: Vector3) -> void:
    var d := global_position.distance_to(at)
    if d < 7.0:
        hurt(200.0, global_position + Vector3(0, 1.0, 0), (global_position - at).normalized())
    else:
        panic(at)


# aap ki tez gaari ke neeche aa gaye?
func _run_over() -> void:
    var main := get_tree().current_scene
    if not bool(main.get("driving")):
        return
    var drive = main.get("drive")
    var car = drive.get("car") if drive else null
    if car == null or not is_instance_valid(car) or absf(float(car.get("speed"))) < 4.0:
        return
    var lp: Vector3 = (car as Node3D).to_local(global_position)
    var sz: Vector3 = car.get("size")
    if absf(lp.x) < sz.x / 2.0 + 0.35 and absf(lp.z) < sz.z / 2.0 + 0.35 and absf(lp.y) < 2.0:
        hurt(200.0, global_position + Vector3(0, 0.9, 0), -(car as Node3D).global_transform.basis.z)


func _place() -> void:
    if orient == 0:
        position = Vector3(line_c, 0.08, t)
    else:
        position = Vector3(t, 0.08, line_c)


func _process(delta: float) -> void:
    if dead:
        dead_t -= delta
        if dead_t <= 15.0 and visible:     # marne ke 10 second baad lash saaf
            _sada()
            visible = false
        if dead_t <= 0.0:
            _respawn()
        return
    # raat ko teen mein se do log ghar chale jate hain
    if Engine.get_meta("night_on", false) and seed_v % 3 != 0:
        if body.collision_layer != 0:
            body.collision_layer = 0
            remove_from_group("civil")
        visible = false
        _sada()
        return
    if body.collision_layer == 0:
        body.collision_layer = 2
        add_to_group("civil")
    if angry_t > 0.0 or off_path:
        _fight(delta)
        return
    panic_t = maxf(panic_t - delta, 0.0)
    var pace := 4.8 if panic_t > 0.0 else speed
    t += dir * pace * delta
    if t > hi:
        t = hi
        dir = -1.0
    elif t < lo:
        t = lo
        dir = 1.0
    _place()
    # door ke log sirf hisaab mein chalte hain, qareeb aayen to dikhte hain
    var cam := get_viewport().get_camera_3d()
    visible = cam == null or cam.global_position.distance_squared_to(global_position) < 90.0 * 90.0
    if not visible:
        _sada()
        return
    _qareeb(cam)
    _run_over()
    if dead:
        return
    var dx := 0.0
    var dz := 0.0
    if orient == 0:
        dz = dir
    else:
        dx = dir
    rotation.y = lerp_angle(rotation.y, atan2(-dx, -dz), minf(1.0, 8.0 * delta))
    if asli:
        asli.call("animate", pace)
    else:
        avatar.call("animate", pace, panic_t > 0.0, delta)


# mara to palat kar aao aur mukke maro, baad mein apni raah par wapas
func _fight(delta: float) -> void:
    visible = true
    angry_t = maxf(angry_t - delta, 0.0)
    punch_cd = maxf(punch_cd - delta, 0.0)
    var main := get_tree().current_scene
    var player := main.get("player") as Node3D
    if player == null or global_position.distance_to(player.global_position) > 30.0:
        angry_t = 0.0
    var goal: Vector3
    if angry_t > 0.0:
        off_path = true
        goal = player.global_position
    else:
        var home_at := Vector3(line_c, 0.08, t) if orient == 0 else Vector3(t, 0.08, line_c)
        goal = (get_parent() as Node3D).to_global(home_at)
    goal.y = global_position.y
    var to := goal - global_position
    var pace := 0.0
    if to.length() > (1.3 if angry_t > 0.0 else 0.2):
        pace = 4.2
        global_position = global_position.move_toward(goal, pace * delta)
    elif angry_t <= 0.0:
        off_path = false
    elif punch_cd <= 0.0 and not bool(main.get("driving")):
        punch_cd = 1.2
        main.set("health", float(main.get("health")) - 4.0)
    if to.length() > 0.1:
        rotation.y = atan2(-to.x, -to.z)
    _qareeb(get_viewport().get_camera_3d())
    _run_over()
    if dead:
        return
    if asli:
        asli.call("animate", pace)
    else:
        avatar.call("animate", pace, false, delta)


# qareeb aaye to asli model lagao (ginti mehdood), door jaye to sada
func _qareeb(cam: Camera3D) -> void:
    if cam == null:
        return
    var d := cam.global_position.distance_to(global_position)
    if asli:
        if d > AsliLog.FAR:
            _sada()
        return
    if d > AsliLog.NEAR or get_tree().get_nodes_in_group("asli_log").size() >= AsliLog.MAX:
        return
    var n := AsliLog.new()
    add_child(n)
    if not n.setup(cloth, gear):
        n.queue_free()
        return
    n.add_to_group("asli_log")
    n.scale = Vector3.ONE * float(avatar.get("height_scale"))
    asli = n
    avatar.visible = false


func _sada() -> void:
    if asli == null:
        return
    asli.remove_from_group("asli_log")
    asli.queue_free()
    asli = null
    avatar.visible = false     # nakli (sada) banda kabhi nazar nahi aata


# kuch der baad door se naya aadmi
func _respawn() -> void:
    var cam := get_viewport().get_camera_3d()
    if cam and cam.global_position.distance_to(global_position) < 40.0:
        dead_t = 5.0
        return
    _sada()
    visible = true
    dead = false
    angry_t = 0.0
    off_path = false
    body.dead = false
    body.collision_layer = 2
    health = 100.0
    avatar.rotation.x = 0.0
    avatar.position.y = 0.0
    t = randf_range(lo, hi)
    _place()
