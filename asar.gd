extends Node

# Asar: khoon, aur gaariyon ka nuqsan (goli, takkar, dhamaka, dhuan, aag).

const CAR_HP := 100.0
const MAX_POOLS := 30

var main_node: Node
var holder: Node3D
var pools: Array = []
var burning: Array = []       # [gaari, fuse]
var last_health := 100.0
var last_car: Node = null
var last_speed := 0.0
var crash_wait := 0.0
var fire_t := 0.0
var drop_mat: StandardMaterial3D
var pool_mat: StandardMaterial3D


func _ready() -> void:
    add_to_group("asar")
    main_node = get_parent()
    holder = Node3D.new()
    main_node.add_child.call_deferred(holder)
    drop_mat = _flat(Color(0.62, 0.0, 0.0))
    pool_mat = _flat(Color(0.32, 0.0, 0.0, 0.85))


func _flat(c: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.albedo_color = c
    if c.a < 1.0:
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    return m


func _puffs(amount: int, life: float, size: float, color: Color) -> CPUParticles3D:
    var p := CPUParticles3D.new()
    p.amount = amount
    p.lifetime = life
    var bm := BoxMesh.new()
    bm.size = Vector3.ONE * size
    bm.material = _flat(color)
    p.mesh = bm
    p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return p


# ------------------------------------------------------------ khoon
func blood(at: Vector3, dir: Vector3, floor_y: float, killed: bool) -> void:
    if holder == null or not holder.is_inside_tree():
        return
    if at == Vector3.ZERO:
        return
    var p := _puffs(26 if killed else 16, 0.6, 0.075, drop_mat.albedo_color)
    p.one_shot = true
    p.explosiveness = 0.95
    p.direction = (dir + Vector3(0, 0.6, 0)).normalized()
    p.spread = 45.0
    p.initial_velocity_min = 1.5
    p.initial_velocity_max = 4.5
    p.gravity = Vector3(0, -12.0, 0)
    holder.add_child(p)
    p.global_position = at
    p.emitting = true
    get_tree().create_timer(1.0).timeout.connect(p.queue_free)

    var disc := CylinderMesh.new()
    var r := 0.75 if killed else 0.22
    disc.top_radius = r
    disc.bottom_radius = r
    disc.height = 0.01
    disc.radial_segments = 12
    disc.material = pool_mat
    var mi := MeshInstance3D.new()
    mi.mesh = disc
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    holder.add_child(mi)
    mi.global_position = Vector3(at.x + dir.x * 0.4, floor_y + 0.04 + randf() * 0.01, at.z + dir.z * 0.4)
    mi.scale = Vector3(0.2, 1.0, 0.2)
    mi.create_tween().tween_property(mi, "scale", Vector3.ONE, 1.2 if killed else 0.3)
    pools.append(mi)
    get_tree().create_timer(3.0).timeout.connect(mi.queue_free)    # nishan jaldi saaf
    while pools.size() > MAX_POOLS:
        var old = pools.pop_front()
        if is_instance_valid(old):
            old.queue_free()


# ------------------------------------------------------------ gaari
func _car_of(n: Node) -> Node3D:
    var steps := 0
    while n != null and steps < 3:
        if n.is_in_group("vehicles") or n.is_in_group("police_car"):
            return n as Node3D
        n = n.get_parent()
        steps += 1
    return null


# takkar par tootay hue tukre
func debris(at: Vector3) -> void:
    if holder == null or not holder.is_inside_tree():
        return
    var p := _puffs(18, 0.9, 0.12, Color(0.12, 0.12, 0.13))
    p.one_shot = true
    p.explosiveness = 1.0
    p.direction = Vector3.UP
    p.spread = 70.0
    p.initial_velocity_min = 2.0
    p.initial_velocity_max = 6.0
    p.gravity = Vector3(0, -14.0, 0)
    holder.add_child(p)
    p.global_position = at + Vector3(0, 0.4, 0)
    p.emitting = true
    get_tree().create_timer(1.5).timeout.connect(p.queue_free)


# nishan driver par ho to goli us ko lage (gaari ka ghaib dabba aage aa jata tha)
func shot_driver(from: Vector3, dir: Vector3, reach: float) -> bool:
    for n in get_tree().get_nodes_in_group("vehicles"):
        var d = n.get("driver")
        if d == null or not is_instance_valid(d):
            continue
        for part in [[0.55, 0.24], [0.1, 0.3]]:      # sar, dhar
            var at: Vector3 = (d as Node3D).global_position + Vector3(0, part[0], 0)
            var t := (at - from).dot(dir)
            if t < 0.0 or t > reach + 3.5 or (from + dir * t).distance_to(at) > part[1]:
                continue
            var car := n as Node3D
            blood(at, dir, car.global_position.y, true)
            car.call("eject_driver", false)
            car.set("mode", 3)              # COAST: gaari khud ruk jayegi
            car.set_process(false)
            car.set_physics_process(true)
            if is_instance_valid(d):
                get_tree().create_timer(3.0).timeout.connect(d.queue_free)
            var police := get_tree().get_first_node_in_group("police")
            if police:
                police.call("report", "driver", car.global_position)
            return true
    return false


# goli kisi cheez par lagi: gaari ho to true
func bullet(col: Object, at: Vector3, damage: float) -> bool:
    var car := _car_of(col as Node)
    if car == null:
        return false
    hurt_car(car, damage * 0.35)
    return true


func hurt_car(car: Node3D, amount: float) -> void:
    if car == null or not is_instance_valid(car) or car.has_meta("wreck"):
        return
    if preload("res://tank_fire.gd").is_tank(car):     # tank bakhtar band hai
        return
    var hp: float = float(car.get_meta("hp_car", CAR_HP)) - amount
    car.set_meta("hp_car", hp)
    if hp < 85.0 and car.is_in_group("vehicles"):
        preload("res://carfx.gd").damage(car, 3 if hp < 45.0 else 2 if hp < 65.0 else 1)
    if hp < 55.0 and not car.has_meta("smoke"):
        var smoke := _puffs(14, 1.6, 0.22, Color(0.22, 0.22, 0.22, 0.6))
        _rise(car, smoke, 1.2)
        car.set_meta("smoke", smoke)
    if hp <= 20.0 and not car.has_meta("fire"):
        var fire := _puffs(18, 0.55, 0.2, Color(1.0, 0.45, 0.05))
        _rise(car, fire, 2.0)
        car.set_meta("fire", fire)
        burning.append([car, 5.0 if hp > 0.0 else 1.5])


# takkar se gaari sirf kharab hoti aur dhuan deti hai, phatati nahi
func _crash(car: Node3D, amount: float) -> void:
    var hp: float = float(car.get_meta("hp_car", CAR_HP))
    var room := hp - 30.0
    if room > 0.0:
        hurt_car(car, minf(amount, room))


func _rise(car: Node3D, p: CPUParticles3D, speed: float) -> void:
    var sz = car.get("size")
    var long: float = (sz as Vector3).z if sz != null else 4.2
    p.local_coords = false
    p.direction = Vector3.UP
    p.spread = 18.0
    p.gravity = Vector3(0, 0.6, 0)
    p.initial_velocity_min = speed * 0.5
    p.initial_velocity_max = speed
    p.position = Vector3(0, 1.0, -long * 0.32)   # bonnet
    car.add_child(p)


func blast(at: Vector3) -> void:
    for g in ["vehicles", "police_car"]:
        for n in get_tree().get_nodes_in_group(g):
            var car := n as Node3D
            if car:
                var d := car.global_position.distance_to(at)
                if d < 7.0:
                    hurt_car(car, 120.0 - d * 10.0)


func _explode_car(car: Node3D) -> void:
    car.set_meta("wreck", true)
    var at := car.global_position + Vector3(0, 0.8, 0)
    var drive = main_node.get("drive")
    if drive and drive.get("car") == car:
        drive.call("_exit")
    if car.is_in_group("vehicles"):
        car.set("mode", 0)          # khari, ab nahi chalegi
        car.set("speed", 0.0)
        car.set_physics_process(false)
        car.set_process(false)
        var driver = car.get("driver")
        if driver != null and is_instance_valid(driver):
            driver.queue_free()
            car.set("driver", null)
        _burn(car, _flat(Color(0.07, 0.06, 0.05)))
        var fire = car.get_meta("fire", null)
        if fire and is_instance_valid(fire):
            fire.queue_free()
    get_tree().create_timer(3.0).timeout.connect(car.queue_free)    # malba saaf
    var rocket := get_tree().get_first_node_in_group("rocket")
    if rocket:
        rocket.call("_explode", at)   # dhamaka, awaz aur aas paas nuqsan


func _burn(n: Node, black: StandardMaterial3D) -> void:
    var mi := n as MeshInstance3D
    if mi and not mi.has_meta("no_burn"):
        mi.material_override = black
    for ch in n.get_children():
        if not ch is CPUParticles3D:
            _burn(ch, black)


func _physics_process(delta: float) -> void:
    # takkar: gaari ki raftar achanak giri
    var drive = main_node.get("drive")
    var car = drive.get("car") if drive else null
    if car != null and is_instance_valid(car):
        var speed := absf(float(car.get("speed")))
        crash_wait = maxf(crash_wait - delta, 0.0)
        if car == last_car and last_speed - speed > 6.0 and crash_wait <= 0.0:
            crash_wait = 1.0
            _crash(car, minf(last_speed - speed, 12.0))
            var au := get_tree().get_first_node_in_group("audio")
            if au:
                au.call("play2d", "crash", -3.0)
        last_car = car
        last_speed = speed
    else:
        last_car = null
        last_speed = 0.0

    for i in range(burning.size() - 1, -1, -1):
        var b: Array = burning[i]
        if not is_instance_valid(b[0]):
            burning.remove_at(i)
            continue
        b[1] -= delta
        if b[1] <= 0.0:
            burning.remove_at(i)
            _explode_car(b[0])


func _process(delta: float) -> void:
    var player := main_node.get("player") as Node3D
    if player == null:
        return
    # aap ko chot lagi to khoon
    var health: float = main_node.get("health")
    if health < last_health - 2.0 and not bool(main_node.get("driving")):
        var back := player.global_transform.basis.z
        blood(player.global_position + Vector3(0, 1.2, 0), back, player.global_position.y, health <= 0.0)
    last_health = health
    # goli chale to log bhaagen
    fire_t -= delta
    var combat = main_node.get("combat")
    if fire_t <= 0.0 and combat and int(combat.get("fire_touch")) != -1:
        fire_t = 0.5
        get_tree().call_group("civil", "panic", player.global_position)
