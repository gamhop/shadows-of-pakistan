extends Node3D

const AvatarScript := preload("res://avatar.gd")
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
var panic_t := 0.0
var body: Body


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
    speed = rng.randf_range(1.1, 1.6)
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


func hurt(amount: float, hit_pos: Vector3, hit_dir: Vector3) -> void:
    if dead:
        return
    health -= amount
    get_tree().call_group("asar", "blood", hit_pos, hit_dir, global_position.y, health <= 0.0)
    get_tree().call_group("civil", "panic", global_position)
    if health <= 0.0:
        _die()


func _die() -> void:
    dead = true
    body.dead = true
    body.collision_layer = 0
    dead_t = 25.0
    var tw := avatar.create_tween()
    tw.set_parallel(true)
    tw.tween_property(avatar, "rotation:x", -PI / 2.0, 0.35)
    tw.tween_property(avatar, "position:y", 0.18, 0.35)
    var police := get_tree().get_first_node_in_group("police")
    if police:
        police.call("crime", 1, 1)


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
        if dead_t <= 0.0:
            _respawn()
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
        return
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
    avatar.call("animate", pace, panic_t > 0.0, delta)


# kuch der baad door se naya aadmi
func _respawn() -> void:
    var cam := get_viewport().get_camera_3d()
    if cam and cam.global_position.distance_to(global_position) < 40.0:
        dead_t = 5.0
        return
    dead = false
    body.dead = false
    body.collision_layer = 2
    health = 100.0
    avatar.rotation.x = 0.0
    avatar.position.y = 0.0
    t = randf_range(lo, hi)
    _place()
