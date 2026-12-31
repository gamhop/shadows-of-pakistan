extends CharacterBody3D

# Ek friend (purana Sardar gang, sardar.glb). Halat: home, follow, stay, attack.

const DakuRig := preload("res://daku_rig.gd")
const GRAVITY := 20.0
const SIGHT := 40.0
const SHOOT_RANGE := 22.0
const SHOT_DAMAGE := 14.0
const PUNCH_DAMAGE := 22.0
const MAG := 12
const SPOTS := [Vector3(-1.7, 0.0, 1.6), Vector3(1.7, 0.0, 1.6), Vector3(0.0, 0.0, 3.2)]

var look := 0
var title := ""
var price := 0
var owned := false
var mode := "home"
var home := Vector3.ZERO      # holder ke andar (asal naqshe wali jagah)
var slot := 0
var riding := false
var asleep := false           # door wale friend: chhupe aur ruke hue
var boss: Node                # friends.gd
var main_node: Node
var rig: Node3D
var tag: Label3D
var arrow: MeshInstance3D     # apne saathi ke sar par chhota teer
var arrow_t := 0.0
var ride_car: Node3D          # gaari jis mein baitha hai
var seat := Vector3.ZERO
var hip := 0.95
var target: Node3D
var look_t := 0.0
var cd := 0.0
var ammo := MAG
var reload_left := 0.0
var stuck := 0.0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
    add_to_group("insaan")
    main_node = get_tree().current_scene
    rng.randomize()
    collision_layer = 0       # goli aur camera friend se na takrayen
    collision_mask = 1
    var shape := CapsuleShape3D.new()
    shape.radius = 0.35
    shape.height = 1.8
    var cs := CollisionShape3D.new()
    cs.shape = shape
    cs.position.y = 0.9
    add_child(cs)
    var r := DakuRig.new()
    r.look = look
    r.suit = maxi(r.look, 0)      # kala / peela / safed
    if r.call("setup"):
        rig = r
        add_child(rig)
        if look == 0:
            rig.scale = Vector3.ONE * 1.1
    else:
        r.free()
        var mi := MeshInstance3D.new()
        var cap := CapsuleMesh.new()
        cap.radius = 0.35
        cap.height = 1.8
        mi.mesh = cap
        mi.position.y = 0.9
        add_child(mi)
    tag = Label3D.new()
    tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    tag.font_size = 28
    tag.pixel_size = 0.005
    tag.outline_size = 12
    tag.position.y = 2.45
    tag.visibility_range_end = 35.0
    add_child(tag)
    var cone := CylinderMesh.new()      # neeche ki taraf nok
    cone.top_radius = 0.05
    cone.bottom_radius = 0.0
    cone.height = 0.2
    cone.radial_segments = 4
    var glow := StandardMaterial3D.new()
    glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    glow.albedo_color = Color(0.3, 1.0, 0.4)
    cone.material = glow
    arrow = MeshInstance3D.new()
    arrow.mesh = cone
    arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    arrow.visibility_range_end = 45.0
    arrow.position.y = 2.25
    add_child(arrow)
    refresh_tag()
    rotation.y = PI


func refresh_tag() -> void:
    if tag == null:
        return
    tag.text = title if owned else "%s\nRs %d" % [title, price]
    tag.font_size = 22 if owned else 28
    tag.pixel_size = 0.0025 if owned else 0.005    # apne saathi ka naam aadha
    tag.position.y = 2.52 if owned else 2.45
    tag.modulate = Color(1.0, 0.9, 0.4)
    tag.visible = not riding
    if arrow:
        arrow.visible = owned and not riding


func put_at(at: Vector3) -> void:
    global_position = at
    velocity = Vector3.ZERO
    stuck = 0.0


# car = null ya seat na mile to andar chhupa rehta hai
func set_riding(on: bool, car: Node3D = null, at: Vector3 = Vector3.ZERO) -> void:
    riding = on
    ride_car = car if on else null
    seat = at
    visible = not on or ride_car != null
    velocity = Vector3.ZERO
    if rig and rig.has_method("sit"):
        if ride_car != null:
            global_transform = Transform3D(Basis(Vector3.UP, ride_car.global_rotation.y), ride_car.to_global(at))
            hip = rig.call("sit", true) * rig.scale.y
            _ride()
        else:
            rig.call("sit", false)
            rotation = Vector3(0.0, rotation.y, 0.0)
    refresh_tag()


# gaari ke saath saath chipke raho
func _ride() -> void:
    if ride_car == null or not is_instance_valid(ride_car):
        return
    var b := ride_car.global_transform.basis.orthonormalized()
    var car_size: Vector3 = ride_car.get("size")
    var shrink := 0.85 if car_size.x >= 1.5 else 1.0
    var drop := hip * shrink + (0.28 if car_size.x >= 1.5 else 0.15)
    var at := ride_car.to_global(seat) - b.y * drop
    global_transform = Transform3D(b.scaled(Vector3.ONE * shrink), at)


func _process(delta: float) -> void:
    if riding:
        _ride()
    elif arrow and arrow.visible:
        arrow_t += delta
        arrow.position.y = 2.25 + sin(arrow_t * 5.0) * 0.14
        arrow.rotate_y(delta * 2.0)


func _sleep(on: bool) -> void:
    if on == asleep:
        return
    asleep = on
    visible = not on
    if rig:
        rig.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


func _enemy_ok(e: Node3D) -> bool:
    if e == null or not is_instance_valid(e) or not e.has_method("take_damage") or e.get("dead"):
        return false
    # police par sirf tab jab police aap ke peeche ho
    return e.get("uniform") != "police" or int(Engine.get_meta("wanted", 0)) >= 2


func _find_enemy() -> Node3D:
    var combat = main_node.get("combat")
    if combat == null:
        return null
    var holder = combat.get("holder")
    if holder == null or not is_instance_valid(holder):
        return null
    var best: Node3D = null
    var best_d := SIGHT
    for n in holder.get_children():
        var e := n as Node3D
        if not _enemy_ok(e):
            continue
        var d := global_position.distance_to(e.global_position)
        if d < best_d:
            best_d = d
            best = e
    return best


func _can_see(e: Node3D, player: CharacterBody3D) -> bool:
    var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.5, 0), e.global_position + Vector3(0, 1.2, 0))
    q.exclude = [get_rid(), player.get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(q)
    return hit.is_empty() or hit["collider"] == e


func _face(v: Vector3, delta: float) -> void:
    if Vector2(v.x, v.z).length() > 0.05:
        rotation.y = lerp_angle(rotation.y, atan2(-v.x, -v.z), minf(1.0, 10.0 * delta))


func _physics_process(delta: float) -> void:
    if riding:
        return
    var player := main_node.get("player") as CharacterBody3D
    if player == null:
        return
    # dere wale / ruke hue friend: aap door hon to bilkul ruk jayen (na giren, na bojh banein)
    if mode == "home" or mode == "stay":
        var spot: Vector3 = (get_parent() as Node3D).to_global(home) if mode == "home" else global_position
        var far := player.global_position.distance_to(spot) > 90.0
        _sleep(far)
        if far:
            if mode == "home":
                global_position = spot
            velocity = Vector3.ZERO
            return
    else:
        _sleep(false)
    cd = maxf(cd - delta, 0.0)
    if reload_left > 0.0:
        reload_left = maxf(reload_left - delta, 0.0)
        if reload_left <= 0.0:
            ammo = MAG
    look_t -= delta
    if look_t <= 0.0:
        look_t = 0.4
        target = _find_enemy() if mode != "home" else null
    if target != null and not _enemy_ok(target):
        target = null

    # lagna: hamla ke hukm par, ya aap goli chalayen, ya dushman peeche ho
    var fight := false
    var see := false
    var away := 0.0
    if target != null:
        away = global_position.distance_to(target.global_position)
        fight = mode == "attack" or float(boss.get("fighting")) > 0.0 or bool(target.get("chasing"))
        see = fight and away < SHOOT_RANGE and _can_see(target, player)

    var goal := global_position
    var speed := 0.0
    var run := bool(main_node.get("run_on"))
    if mode == "home":
        var at: Vector3 = (get_parent() as Node3D).to_global(home)
        var d := Vector2(at.x - global_position.x, at.z - global_position.z).length()
        if d > 25.0:
            put_at(at)
        elif d > 0.4:
            goal = at
            speed = 2.6
    elif mode == "attack" and target != null and (not see or away > 14.0):
        goal = target.global_position
        speed = 6.0
    elif mode == "follow" or mode == "attack":
        goal = player.global_position + Basis(Vector3.UP, player.rotation.y) * (SPOTS[slot % SPOTS.size()] as Vector3)
        var d := Vector2(goal.x - global_position.x, goal.z - global_position.z).length()
        if d > 35.0 or stuck > 2.5:
            put_at(goal + Vector3(0, 0.2, 0))
        elif d > 0.8:
            speed = 7.5 if run or d > 5.0 else 3.6

    var to := goal - global_position
    to.y = 0.0
    var dir := to.normalized() if speed > 0.0 else Vector3.ZERO
    velocity.x = dir.x * speed
    velocity.z = dir.z * speed
    if is_on_floor():
        velocity.y = 0.0
    else:
        velocity.y -= GRAVITY * delta
    var before := global_position
    move_and_slide()
    var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length()
    if speed > 0.0 and mode != "home" and moved < speed * delta * 0.3:
        stuck += delta
    else:
        stuck = 0.0
    if global_position.y < -3.0:
        if mode == "follow" or mode == "attack":
            put_at(player.global_position + Vector3(0, 0.3, 1.5))
        else:
            put_at((get_parent() as Node3D).to_global(home) + Vector3(0, 0.3, 0))

    if see:
        _face(target.global_position - global_position, delta)
        if rig:
            rig.call("aim", target.global_position + Vector3(0, 1.2, 0))
        _strike(away)
    else:
        if rig:
            rig.call("lower")
        if speed > 0.0:
            _face(to, delta)
        elif mode == "follow":
            rotation.y = lerp_angle(rotation.y, player.rotation.y, minf(1.0, 6.0 * delta))
        elif mode == "home":
            rotation.y = lerp_angle(rotation.y, PI, minf(1.0, 4.0 * delta))
    if rig:
        rig.call("animate", Vector2(velocity.x, velocity.z).length(), delta)


func _strike(away: float) -> void:
    if cd > 0.0:
        return
    var end := target.global_position + Vector3(0, 1.2, 0)
    var push := (target.global_position - global_position).normalized()
    if away < 1.9:
        cd = 1.0
        if rig:
            rig.call("melee", "punch" if rng.randf() < 0.5 else "kick")
        target.set_meta("helper_hit", true)
        target.call("take_damage", PUNCH_DAMAGE, end, push, false)
        return
    if reload_left > 0.0:
        return
    cd = 0.7 + rng.randf() * 0.5
    ammo -= 1
    var combat = main_node.get("combat")
    if rig:
        rig.call("fire")
        if combat:
            combat.call("_tracer", rig.call("muzzle_pos"), end)
    if rng.randf() < 0.65:
        target.set_meta("helper_hit", true)
        target.call("take_damage", SHOT_DAMAGE, end, push, false)
    if ammo <= 0:
        reload_left = 1.8
        if rig:
            rig.call("reload")
