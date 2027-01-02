extends Node

# Track loop: gaari aap khud chalate hain: gas, brake aur mor aap ke haath mein.
# Ooper raftar kam ho to gaari gir jati hai.
# Gaari ki aam physics seedha ooper nahi charh sakti, is liye raasta yahan se chalta hai.

const R := 6.435          # chakkar ka radius (model se naapa)
const CY := 6.735         # chakkar ke markaz ki unchai
const LANE_X := 3.85      # andar aane wali lane ka beech
const FLOOR := 0.3        # model mein sadak ki unchai
const RUN_OUT := 11.5
const MIN_SPEED := 7.0    # taqreeban 25 km/h
const GAS := 10.0         # gas dabane par raftar kitni tez barhe
const BRAKE := 18.0
const HILL := 9.0         # charhai par raftar ghatti, utrai par barhti hai
const HOLD := 6.0         # ulti taraf is se kam raftar ho to gir jayen
const SIDE := 1.5         # lane ke andar daayen baayen kitna ja sakte hain

var main_node: Node
var car: CharacterBody3D = null
var frame := Transform3D.IDENTITY
var d := 0.0
var x0 := 0.0
var z0 := 0.0
var v := 12.0
var off := 0.0            # lane ke beech se daayen (+) ya baayen (-)
var old_mask := 1
var warn_t := 0.0
var riding := false


func _ready() -> void:
    main_node = get_parent()
    process_physics_priority = 50     # drive ke baad


func _toast(text: String) -> void:
    var survival = main_node.get("survival")
    if survival:
        survival.call("_show_toast", text)


func _arm() -> SpringArm3D:
    var cp := main_node.get("cam_pivot") as Node3D
    if cp:
        for c in cp.get_children():
            if c is SpringArm3D:
                return c as SpringArm3D
    return null


func _driven() -> CharacterBody3D:
    var drive = main_node.get("drive")
    if not bool(main_node.get("driving")) or drive == null:
        return null
    var c = drive.get("car")
    if c == null or not is_instance_valid(c):
        return null
    return c as CharacterBody3D


func _physics_process(delta: float) -> void:
    warn_t = maxf(warn_t - delta, 0.0)
    if riding:
        _ride(delta)
        return
    var c := _driven()
    if c == null:
        return
    var sz: Vector3 = c.get("size")
    if sz.x > 2.3 or sz.z > 6.0:      # tank aur truck loop mein nahi aate
        return
    for n in get_tree().get_nodes_in_group("loop_track"):
        var track := n as Node3D
        # dono sire se andar ja sakte hain
        for turn in [0.0, PI]:
            var f: Transform3D = track.global_transform * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
            var lp: Vector3 = f.affine_inverse() * c.global_position
            var fwd: Vector3 = f.basis.inverse() * (-c.global_transform.basis.z)
            if lp.x < 0.6 or lp.x > 7.0 or lp.z < -12.0 or lp.z > -3.0 or absf(lp.y) > 1.6 or fwd.z < 0.8:
                continue
            var speed: float = c.get("speed")
            if speed >= MIN_SPEED:
                _start(c, f, lp, speed)
                return
            if warn_t <= 0.0 and speed > 0.5:
                warn_t = 3.0
                _toast("Go faster for the loop (over 25 km/h)")


func _start(c: CharacterBody3D, f: Transform3D, lp: Vector3, speed: float) -> void:
    riding = true
    car = c
    frame = f
    d = 0.0
    x0 = lp.x
    z0 = lp.z
    v = clampf(speed, MIN_SPEED, 20.0)
    off = 0.0
    _toast("Hold GAS all the way up! Steer to move")
    car.set_physics_process(false)
    car.velocity = Vector3.ZERO
    var drive = main_node.get("drive")
    (drive.get("btn") as Button).disabled = true
    var arm := _arm()
    if arm:
        old_mask = arm.collision_mask
        arm.collision_mask = 0


func _ride(delta: float) -> void:
    if not is_instance_valid(car) or _driven() != car:
        _finish(false)
        return
    var run_in := -z0
    var ring := TAU * R
    # aap ke button: throttle (gas / brake) aur steer
    var gas := float(car.get("throttle"))
    var turn := float(car.get("steer"))
    if gas > 0.05:
        v += GAS * gas * delta
    elif gas < -0.05:
        v -= (BRAKE if v > 0.5 else 5.0) * absf(gas) * delta
    if d >= run_in and d < run_in + ring:
        v -= HILL * sin((d - run_in) / R) * delta
    v = clampf(move_toward(v, 0.0, 1.2 * delta), -12.0, 24.0)
    off = clampf(off + turn * 3.0 * delta * clampf(v / 8.0, -1.0, 1.0), -SIDE, SIDE)
    d += v * delta
    if d < 0.0:          # peeche lurhak kar bahar
        _finish(false, true)
        return
    if d >= run_in and d < run_in + ring and cos((d - run_in) / R) < -0.2 and v < HOLD:
        _toast("Too slow! You fell. Hold GAS")
        _finish(false, true)
        return
    var th := 0.0
    var p := Vector3.ZERO
    if d < run_in:
        p = Vector3(lerpf(x0, LANE_X, clampf(d / 3.0, 0.0, 1.0)), FLOOR, z0 + d)
    elif d < run_in + ring:
        th = (d - run_in) / R
        p = Vector3(LANE_X * cos(th / 2.0), CY - R * cos(th), R * sin(th))
    elif d < run_in + ring + RUN_OUT:
        p = Vector3(-LANE_X, FLOOR, d - run_in - ring)
    else:
        _finish(true)
        return
    p.x -= off      # track mein gaari ka daayan -x hai
    var up := Vector3(0.0, cos(th), -sin(th))
    var back := Vector3(0.0, -sin(th), -cos(th))
    car.global_transform = frame * Transform3D(Basis(up.cross(back), up, back), p)
    car.set("speed", v)
    var player := main_node.get("player") as CharacterBody3D
    if player:
        player.global_transform = car.global_transform
    # side se camera, taaki poora chakkar nazar aaye
    var side := frame.basis.x
    var yaw := atan2(side.x, side.z)
    main_node.set("cam_yaw", yaw)
    main_node.set("cam_pitch", -0.05)
    var cp := main_node.get("cam_pivot") as Node3D
    if cp:
        cp.global_position = frame * Vector3(0.0, CY, 0.0)
        cp.rotation = Vector3(-0.05, yaw, 0.0)
    var arm := _arm()
    if arm:
        arm.spring_length = 18.0


func _finish(done: bool, at_start: bool = false) -> void:
    var drive = main_node.get("drive")
    (drive.get("btn") as Button).disabled = false
    riding = false
    var still := is_instance_valid(car) and _driven() == car
    var arm := _arm()
    if arm:
        arm.collision_mask = old_mask
        arm.spring_length = 7.5 if still else 5.0
    if is_instance_valid(car):
        var spot := Vector3(x0, FLOOR + 0.02, z0 - 1.0) if at_start else Vector3(-LANE_X - off, FLOOR + 0.02, RUN_OUT)
        car.global_transform = frame * Transform3D(Basis(Vector3.UP, PI), spot)
        car.set("speed", v if done else 0.0)
        car.set_physics_process(true)
        var player := main_node.get("player") as CharacterBody3D
        if player:
            player.rotation = Vector3(0.0, car.rotation.y, 0.0)
        if still:
            main_node.set("cam_yaw", car.rotation.y)
    car = null
    if done:
        var eco = main_node.get("economy")
        if eco:
            eco.call("add_money", 200)
        _toast("Loop complete!  +Rs 200")
