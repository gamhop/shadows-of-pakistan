extends CharacterBody3D

signal died

const GRAVITY := 20.0
const WALK_SPEED := 1.6
const CHASE_SPEED := 4.2
const SIGHT_RANGE := 22.0
const LOSE_RANGE := 36.0
const ATTACK_RANGE := 1.9
const ATTACK_DAMAGE := 8.0
const ATTACK_COOLDOWN := 1.0
const MAX_HEALTH := 100.0
# bandook: itni door tak ruk kar goli chalata hai
const SHOOT_RANGE := 18.0
const SHOOT_CD := 1.2
const SHOT_DAMAGE := 4.0
const MAG := 8
const SoldierRig := preload("res://soldier_rig.gd")
const AxeKit := preload("res://axe_kit.gd")

var health := MAX_HEALTH
var dead := false
var chasing := false
var home := Vector3.ZERO
var wander_target := Vector3.ZERO
var idle_time := 1.0
var walk_time := 0.0
var attack_cd := 0.0
var growl_cd := 0.0
var lost_time := 0.0
var main_node: Node
var player: Node3D
var col_shape: CollisionShape3D
var bar_bg: MeshInstance3D
var bar_fg: MeshInstance3D
var bar_mesh: QuadMesh
var body_mat: StandardMaterial3D
var head_mat: StandardMaterial3D
var body_mi: MeshInstance3D
var rig: Node3D
var knock := Vector3.ZERO
var stagger := 0.0
var flinch := 0.0
var was_head := false
var rng := RandomNumberGenerator.new()
var ammo := MAG
var reload_left := 0.0
var uniform := "dushman"    # "police" bhi
var hunter := false         # police: hamesha aap ke peeche
var holds_fire := false     # police 1 star par goli nahi chalati
var axe_man := false        # kuch dushman rifle ki jagah kulhari rakhte hain


func _ready() -> void:
    add_to_group("insaan")
    main_node = get_tree().current_scene
    rng.randomize()
    home = global_position
    wander_target = home

    var shape := CapsuleShape3D.new()
    shape.radius = 0.4
    shape.height = 2.0
    col_shape = CollisionShape3D.new()
    col_shape.shape = shape
    col_shape.position.y = 1.0
    add_child(col_shape)

    var r := SoldierRig.new()
    if r.call("setup", uniform):
        rig = r
        add_child(rig)
        if get_script().resource_path == "res://enemy.gd" and uniform == "dushman" and rng.randf() < 0.3:
            axe_man = bool(rig.call("use_axe", rng.randi() % AxeKit.KINDS.size()))
            holds_fire = axe_man
    else:
        r.free()
        _build_primitives()

    bar_bg = MeshInstance3D.new()
    var bg_mesh := QuadMesh.new()
    bg_mesh.size = Vector2(1.0, 0.12)
    bg_mesh.material = _bar_mat(Color(0, 0, 0))
    bar_bg.mesh = bg_mesh
    bar_bg.position = Vector3(0, 2.65, 0)
    bar_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(bar_bg)

    bar_fg = MeshInstance3D.new()
    bar_mesh = QuadMesh.new()
    bar_mesh.material = _bar_mat(Color(0.9, 0.1, 0.1))
    bar_fg.mesh = bar_mesh
    bar_fg.position = Vector3(0, 2.65, 0)
    bar_fg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(bar_fg)
    _update_bar()


func _build_primitives() -> void:
    var body := MeshInstance3D.new()
    var cap := CapsuleMesh.new()
    cap.radius = 0.4
    cap.height = 1.8
    body_mat = StandardMaterial3D.new()
    body_mat.albedo_color = Color(0.45, 0.1, 0.1)
    cap.material = body_mat
    body.mesh = cap
    body.position.y = 0.9
    add_child(body)
    body_mi = body

    var head := MeshInstance3D.new()
    var hs := SphereMesh.new()
    hs.radius = 0.2
    hs.height = 0.4
    hs.radial_segments = 10
    hs.rings = 5
    head_mat = StandardMaterial3D.new()
    head_mat.albedo_color = Color(0.75, 0.55, 0.4)
    hs.material = head_mat
    head.mesh = hs
    head.position = Vector3(0, 1.75, 0)
    add_child(head)

    var gun := MeshInstance3D.new()
    var gb := BoxMesh.new()
    gb.size = Vector3(0.1, 0.12, 0.6)
    gun.mesh = gb
    gun.position = Vector3(0.3, 1.1, -0.45)
    add_child(gun)


func _bar_mat(color: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    return m


func _update_bar() -> void:
    var w := 0.96 * clampf(health / MAX_HEALTH, 0.0, 1.0)
    bar_mesh.size = Vector2(maxf(w, 0.001), 0.08)
    bar_mesh.center_offset = Vector3(-(0.96 - w) / 2.0, 0.0, 0.01)


func _face(v: Vector3, delta: float) -> void:
    if v.length() < 0.01:
        return
    rotation.y = lerp_angle(rotation.y, atan2(-v.x, -v.z), 8.0 * delta)


func _has_line_of_sight() -> bool:
    var space := get_world_3d().direct_space_state
    var from := global_position + Vector3(0, 1.5, 0)
    var to := player.global_position + Vector3(0, 1.2, 0)
    var q := PhysicsRayQueryParameters3D.create(from, to)
    q.exclude = [get_rid()]
    var hit := space.intersect_ray(q)
    return hit.is_empty() or hit["collider"] == player


func _hit_player() -> void:
    var h: float = main_node.get("health")
    main_node.set("health", h - (14.0 if axe_man else ATTACK_DAMAGE))
    var combat := get_tree().get_first_node_in_group("combat")
    if combat:
        combat.call("flash")
    var au := get_tree().get_first_node_in_group("audio")
    if au:
        au.call("play2d", "punch", -2.0)


func _shoot(dist: float) -> void:
    attack_cd = SHOOT_CD + rng.randf() * 0.6
    ammo -= 1
    rig.call("fire")
    var hit := rng.randf() < lerpf(0.55, 0.2, clampf(dist / SHOOT_RANGE, 0.0, 1.0))
    var end := player.global_position + Vector3(0, 1.2, 0)
    if not hit:
        end += Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(-0.3, 1.0), rng.randf_range(-1.2, 1.2))
    var combat := get_tree().get_first_node_in_group("combat")
    if combat:
        combat.call("_tracer", rig.call("muzzle_pos"), end)
    if hit:
        var h: float = main_node.get("health")
        main_node.set("health", h - SHOT_DAMAGE)
        if combat:
            combat.call("flash")
    if ammo <= 0:
        reload_left = 1.8
        rig.call("reload")


func take_damage(amount: float, hit_pos: Vector3 = Vector3.ZERO, hit_dir: Vector3 = Vector3.ZERO, head: bool = false) -> void:
    if dead:
        return
    health -= amount
    get_tree().call_group("asar", "blood", hit_pos, hit_dir, global_position.y, health <= 0.0)
    chasing = true
    lost_time = 0.0
    was_head = head
    _update_bar()
    # hit reaction: small shove along the bullet, brief stagger, lean back, colour flash
    var push := Vector3(hit_dir.x, 0.0, hit_dir.z).normalized()
    knock = push * (4.5 if head else 2.8)
    stagger = 0.25 if head else 0.12
    flinch = 1.0
    if rig:
        rig.call("flash")
    else:
        var m: StandardMaterial3D = head_mat if head else body_mat
        m.emission_enabled = true
        m.emission = Color(1, 1, 1)
        m.emission_energy_multiplier = 1.6
        get_tree().create_timer(0.07).timeout.connect(_unflash.bind(m))
    if health > 0.0:
        _snd("e_hurt", 0.0)
    if health <= 0.0:
        _die()


func _unflash(m: StandardMaterial3D) -> void:
    if m:
        m.emission_enabled = false


func _snd(kind: String, vol: float) -> void:
    var au := get_tree().get_first_node_in_group("audio")
    if au:
        au.call("play3d", kind, global_position + Vector3(0, 1.6, 0), vol)


func _die() -> void:
    dead = true
    get_tree().call_group("paisa", "drop_enemy", self)
    _snd("e_die", 0.0)
    died.emit()
    col_shape.set_deferred("disabled", true)
    bar_bg.visible = false
    bar_fg.visible = false
    if rig:
        rotation.x = 0.0
    else:
        rotation_degrees.x = -90.0
        position.y += 0.4
    if was_head:
        velocity = Vector3.ZERO
    if rig:
        rig.call("die")
    elif body_mat:
        body_mat.emission_enabled = false
    get_tree().create_timer(10.0).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
    if dead:
        return
    if player == null:
        player = main_node.get("player") as Node3D
        if player == null:
            return
    attack_cd = maxf(attack_cd - delta, 0.0)
    if reload_left > 0.0:
        reload_left = maxf(reload_left - delta, 0.0)
        if reload_left <= 0.0:
            ammo = MAG
    growl_cd = maxf(growl_cd - delta, 0.0)
    stagger = maxf(stagger - delta, 0.0)
    flinch = maxf(flinch - delta * 6.0, 0.0)
    rotation.x = deg_to_rad(-9.0) * flinch
    knock = knock.move_toward(Vector3.ZERO, 14.0 * delta)
    var flat := player.global_position - global_position
    flat.y = 0.0
    var dist := flat.length()
    if chasing and attack_cd <= 0.0 and dist < 3.5 and bool(main_node.get("driving")):
        var drive = main_node.get("drive")
        var mine = drive.get("car") if drive else null
        if mine != null and absf(float(mine.get("speed"))) < 3.0:
            drive.call("_exit")      # ghaseet kar bahir
            attack_cd = 1.5
    if dist > 150.0:
        return          # bohot door: na soche na gire
    var sees := dist < (45.0 if hunter else SIGHT_RANGE) and _has_line_of_sight()
    if hunter:
        chasing = true
        lost_time = 0.0
    if sees:
        if not chasing and growl_cd <= 0.0:
            _snd("e_growl", 0.0)
            growl_cd = 6.0
        chasing = true
        lost_time = 0.0
    elif chasing:
        lost_time += delta
        if dist > LOSE_RANGE or lost_time > 5.0:
            chasing = false
            home = global_position
            idle_time = 1.0

    var shooting := rig != null and not holds_fire and chasing and sees and dist > ATTACK_RANGE and dist <= SHOOT_RANGE
    if rig:
        if chasing and sees:
            rig.call("aim", player.global_position + Vector3(0, 1.2, 0))
        else:
            rig.call("lower")

    if shooting:
        _face(flat, delta)
        velocity.x = 0.0
        velocity.z = 0.0
        if attack_cd <= 0.0 and reload_left <= 0.0 and stagger <= 0.0:
            _shoot(dist)
    elif chasing:
        _face(flat, delta)
        var dir := flat.normalized() if dist > ATTACK_RANGE * 0.8 else Vector3.ZERO
        velocity.x = dir.x * CHASE_SPEED
        velocity.z = dir.z * CHASE_SPEED
        if dist <= ATTACK_RANGE and attack_cd <= 0.0:
            attack_cd = ATTACK_COOLDOWN
            if rig:
                rig.call("melee", "kick" if rng.randf() < 0.5 else "punch")
            _hit_player()
    elif idle_time > 0.0:
        idle_time -= delta
        velocity.x = 0.0
        velocity.z = 0.0
        if idle_time <= 0.0:
            wander_target = home + Vector3(rng.randf_range(-4.0, 4.0), 0.0, rng.randf_range(-4.0, 4.0))
            walk_time = 0.0
    else:
        walk_time += delta
        var to_t := wander_target - global_position
        to_t.y = 0.0
        if to_t.length() < 0.6 or walk_time > 6.0:
            idle_time = rng.randf_range(1.5, 4.0)
            velocity.x = 0.0
            velocity.z = 0.0
        else:
            var d := to_t.normalized()
            _face(to_t, delta)
            velocity.x = d.x * WALK_SPEED
            velocity.z = d.z * WALK_SPEED

    if stagger > 0.0:
        velocity.x *= 0.25
        velocity.z *= 0.25
    velocity.x += knock.x
    velocity.z += knock.z
    if is_on_floor():
        velocity.y = 0.0
    else:
        velocity.y -= GRAVITY * delta
    move_and_slide()
    if rig:
        rig.call("animate", Vector2(velocity.x, velocity.z).length(), delta)
