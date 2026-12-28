extends Node

# Police: jurm par wanted stars, police ki gaariyan sadak par peechha karti hain,
# qareeb aa kar sipahi utarte hain. 1 star par pakarte hain, 2+ par goli chalate hain.
# Nazar se door raho to stars utarte jate hain.

const Roads := preload("res://roads.gd")
const EnemyScript := preload("res://enemy.gd")

const PITCH := 65.0
const LANE := 2.2
const SPAWN_DIST := 90.0
const LOST_DIST := 60.0      # itni door koi police na ho to "out of sight"
const COOL_TIME := 20.0      # itni der ojhal = ek star kam

var main_node: Node
var holder: Node3D                 # police ki gaariyan
var cars: Array = []
var officers: Array = []
var wanted := 0
var quiet := 0.0
var spawn_t := 0.0
var last_ammo := -1
var last_mag := -1
var shots := 0
var shots_t := 0.0
var jack_car: Node = null
var was_driving := false
var bust_t := 0.0
var flash_t := 0.0
var siren: AudioStream


func _ready() -> void:
    main_node = get_parent()
    add_to_group("police")
    Engine.set_meta("wanted", 0)
    holder = Node3D.new()
    main_node.add_child.call_deferred(holder)
    siren = _make_siren()


func _set_wanted(n: int) -> void:
    wanted = clampi(n, 0, 6)
    Engine.set_meta("wanted", wanted)


# jurm hua: kam az kam "level" star, ya "add" star aur
func crime(level: int, add: int = 0) -> void:
    var before := wanted
    _set_wanted(maxi(wanted + add, level))
    quiet = 0.0
    if wanted > before and before == 0:
        _toast("The police are after you!")


func _toast(text: String) -> void:
    var sv = main_node.get("survival")
    if sv:
        sv.call("_show_toast", text)


func _physics_process(delta: float) -> void:
    var player := main_node.get("player") as Node3D
    if player == null or not holder.is_inside_tree():
        return
    var driving := bool(main_node.get("driving"))
    var me := player.global_position
    var drive = main_node.get("drive")
    if driving and drive:
        var c = drive.get("car")
        if c != null and is_instance_valid(c):
            me = c.global_position

    officers = officers.filter(func(o): return is_instance_valid(o))
    cars = cars.filter(func(c): return is_instance_valid(c))
    _watch(delta, me, driving, drive)
    was_driving = driving

    flash_t += delta
    var red := fmod(flash_t, 0.5) < 0.25
    for c in cars:
        var on: bool = not c.get_meta("empty")
        c.get_meta("red").visible = on and red
        c.get_meta("blue").visible = on and not red
        _drive_car(c, me, driving, delta)

    var seen := false
    for c in cars:
        if not c.get_meta("empty") and c.global_position.distance_to(me) < LOST_DIST:
            seen = true
    for o in officers.duplicate():
        if o.get("dead"):
            officers.erase(o)
            continue
        var d: float = o.global_position.distance_to(me)
        if d < LOST_DIST:
            seen = true
        if d > 100.0 or wanted == 0:
            officers.erase(o)
            o.queue_free()
            continue
        var hp: float = o.get("health")
        if hp < float(o.get_meta("hp")):
            crime(2)
        o.set_meta("hp", hp)
        o.set("holds_fire", wanted < 2)

    if wanted == 0:
        for c in cars:
            c.queue_free()
        cars.clear()
        return

    quiet = 0.0 if seen else quiet + delta
    if quiet >= COOL_TIME:
        quiet = 0.0
        _set_wanted(wanted - 1)
        if wanted == 0:
            _toast("You escaped the police")
    _arrest(delta, me, driving)

    spawn_t -= delta
    var want_cars := 1 if wanted <= 2 else (2 if wanted <= 4 else 3)
    if spawn_t <= 0.0 and _active_cars() < want_cars:
        spawn_t = 6.0
        _spawn_car(me)


# kaun sa jurm hua
func _watch(delta: float, me: Vector3, driving: bool, drive) -> void:
    # chalti gaari cheenna
    if drive and not driving:
        var near = drive.get("near_car")
        if near != null and is_instance_valid(near) and int(near.get("mode")) == 1:
            jack_car = near
    if driving and not was_driving and drive and jack_car != null and drive.get("car") == jack_car:
        crime(1, 1)
        jack_car = null

    # goli chalana
    var combat = main_node.get("combat")
    if combat == null:
        return
    var ammo: int = combat.get("ammo")
    # bandook badalne par goliyon ka farq "goli chalana" nahi
    if int(combat.get("w_mag")) != last_mag:
        last_mag = int(combat.get("w_mag"))
        last_ammo = ammo
    shots_t -= delta
    if shots_t <= 0.0:
        shots = 0
    if last_ammo >= 0 and ammo < last_ammo:
        if _police_near(me, 45.0):
            crime(2)
        elif not _enemy_near(me, 45.0):
            shots += last_ammo - ammo
            shots_t = 8.0
            if shots >= 3:
                crime(1)
    last_ammo = ammo


func _police_near(me: Vector3, r: float) -> bool:
    for o in officers:
        if not o.get("dead") and o.global_position.distance_to(me) < r:
            return true
    for c in cars:
        if not c.get_meta("empty") and c.global_position.distance_to(me) < r:
            return true
    return false


# dushman se larai ho to goli chalana jurm nahi
func _enemy_near(me: Vector3, r: float) -> bool:
    var combat = main_node.get("combat")
    var h = combat.get("holder") if combat else null
    if h == null or not is_instance_valid(h):
        return false
    for e in h.get_children():
        if e is Node3D and e.get("uniform") == "dushman" and not e.get("dead") and e.global_position.distance_to(me) < r:
            return true
    return false


func _arrest(delta: float, me: Vector3, driving: bool) -> void:
    var player := main_node.get("player") as CharacterBody3D
    var close := false
    if not driving and wanted <= 1 and player and player.velocity.length() < 1.0:
        for o in officers:
            if o.global_position.distance_to(me) < 2.4:
                close = true
    bust_t = bust_t + delta if close else 0.0
    if bust_t < 2.5:
        return
    bust_t = 0.0
    var eco = main_node.get("economy")
    var fine := 0
    if eco:
        fine = mini(int(eco.get("money")), 100)
        if fine > 0:
            eco.call("spend", fine)
    _set_wanted(0)
    for o in officers:
        o.queue_free()
    officers.clear()
    _toast("BUSTED! Rs %d fine. You are free now" % fine)


# ------------------------------------------------------------ gaari
func _city_of(real: Vector3) -> int:
    for i in Roads.CITY_POS.size():
        var p: Vector3 = Roads.CITY_POS[i]
        var h: float = Roads.half(i)
        if absf(real.x - p.x) <= h and absf(real.z - p.z) <= h:
            return i
    return -1


# shehar ki sab se qareeb sadak (x ya z)
func _road(value: float, centre: float, grid: int) -> float:
    var first := centre - grid / 2.0 * PITCH
    return first + clampf(roundf((value - first) / PITCH), 0.0, grid) * PITCH


func _spawn_car(me: Vector3) -> void:
    var off := Roads.offset()
    var real := me + off
    var sgn := 1.0 if randf() < 0.5 else -1.0
    var at := real + Vector3(0, 0, sgn * SPAWN_DIST)
    var dir := Vector3(0, 0, -sgn)
    var city := _city_of(real)
    if city >= 0:
        var p: Vector3 = Roads.CITY_POS[city]
        var grid: int = Roads.CITY_GRID[city]
        if randf() < 0.5:
            at = Vector3(_road(real.x, p.x, grid), 0.0, real.z + sgn * SPAWN_DIST)
        else:
            at = Vector3(real.x + sgn * SPAWN_DIST, 0.0, _road(real.z, p.z, grid))
            dir = Vector3(-sgn, 0, 0)
    at.y = 0.0
    var car := _make_car()
    _make_solid(car)
    car.set_meta("crew_n", 2)
    car.set_meta("crew", [])
    car.set_meta("empty", false)
    holder.add_child(car)
    car.global_position = at - off
    car.set_meta("dir", dir)
    car.set_meta("deployed", false)
    cars.append(car)
    if siren and _active_cars() == 0:
        var s := AudioStreamPlayer3D.new()
        s.stream = siren
        s.unit_size = 8.0
        s.max_distance = 140.0
        s.volume_db = -6.0
        car.add_child(s)
        s.play()


func _drive_car(car: Node3D, me: Vector3, driving: bool, delta: float) -> void:
    var off := Roads.offset()
    var to := me - car.global_position
    to.y = 0.0
    var dist := to.length()
    if dist > 260.0:
        cars.erase(car)
        car.queue_free()
        return
    if car.get_meta("empty"):
        if dist > 120.0:
            cars.erase(car)
            car.queue_free()
        return
    if car.get_meta("deployed"):
        var alive := _crew_alive(car)
        if alive.is_empty():
            _empty(car)
            return
        # khilari bhaag gaya: zinda sipahi wapas baithte hain, phir gaari chalti hai
        var far := dist > 45.0 and alive.all(func(o): return o.global_position.distance_to(me) > 30.0)
        if far or (driving and dist > 20.0):
            for o in alive:
                officers.erase(o)
                o.queue_free()
            car.set_meta("crew_n", alive.size())
            car.set_meta("crew", [])
            car.set_meta("deployed", false)
        else:
            return
    var stop := 7.0 if driving else 16.0
    if dist <= stop:
        if not driving:
            _deploy(car)
        return
    var step := minf((15.0 + wanted) * float(Engine.get_meta("car_speed", 0.7)) * delta, dist)
    var pos := car.global_position + off
    var city := _city_of(pos)
    var dir: Vector3 = car.get_meta("dir")
    if city < 0 or dist < 22.0:
        dir = to / dist
        pos += dir * step
    else:
        var p: Vector3 = Roads.CITY_POS[city]
        var grid: int = Roads.CITY_GRID[city]
        var along_x := absf(dir.x) > absf(dir.z)
        # sadak ki lakeer par raho
        if along_x:
            dir = Vector3(signf(dir.x), 0, 0)
            pos.z = move_toward(pos.z, _road(pos.z, p.z, grid), 8.0 * float(Engine.get_meta("car_speed", 0.7)) * delta)
        else:
            dir = Vector3(0, 0, signf(dir.z) if dir.z != 0.0 else 1.0)
            pos.x = move_toward(pos.x, _road(pos.x, p.x, grid), 8.0 * float(Engine.get_meta("car_speed", 0.7)) * delta)
        var first := (p.x if along_x else p.z) - grid / 2.0 * PITCH
        var a := pos.x if along_x else pos.z
        var b := a + (dir.x if along_x else dir.z) * step
        var k := floorf((a - first) / PITCH)
        var k2 := floorf((b - first) / PITCH)
        if k != k2:
            # chorahe par khilari ki taraf mur jao
            var cross := first + maxf(k, k2) * PITCH
            var rest := me + off - pos
            var side := rest.z if along_x else rest.x
            var ahead := (rest.x if along_x else rest.z) * (dir.x if along_x else dir.z)
            if absf(side) > PITCH * 0.6 and (absf(side) > absf(ahead) or ahead < 10.0):
                if along_x:
                    pos.x = cross
                    dir = Vector3(0, 0, signf(side))
                else:
                    pos.z = cross
                    dir = Vector3(signf(side), 0, 0)
            elif ahead < -10.0:
                dir = -dir
        pos += dir * step
    car.set_meta("dir", dir)
    car.global_position = pos - off
    car.rotation.y = atan2(-dir.x, -dir.z)


func _deploy(car: Node3D) -> void:
    var combat = main_node.get("combat")
    if combat == null:
        return
    var h = combat.get("holder")
    if h == null or not is_instance_valid(h) or not h.is_inside_tree():
        return
    var most := mini(1 + wanted, 5)
    var crew: Array = []
    for i in int(car.get_meta("crew_n")):
        if officers.size() >= most:
            break
        var e = EnemyScript.new()
        e.set("uniform", "police")
        e.set("hunter", true)
        e.set("holds_fire", wanted < 2)
        e.died.connect(_on_officer_died)
        h.add_child(e)
        var side := car.global_transform.basis.x * (2.2 if i == 0 else -2.2)
        e.global_position = car.global_position + side + Vector3(0, 0.1, 0)
        e.set_meta("hp", e.get("health"))
        officers.append(e)
        crew.append(e)
    if not crew.is_empty():
        car.set_meta("crew", crew)
        car.set_meta("deployed", true)


func _crew_alive(car: Node3D) -> Array:
    var out: Array = []
    for o in car.get_meta("crew"):
        if is_instance_valid(o) and officers.has(o) and not o.get("dead"):
            out.append(o)
    return out


# amla maara gaya: siren aur batti band, gaari wahin khari
func _empty(car: Node3D) -> void:
    car.set_meta("empty", true)
    car.get_meta("red").visible = false
    car.get_meta("blue").visible = false
    for c in car.get_children():
        if c is AudioStreamPlayer3D:
            c.stop()


func _active_cars() -> int:
    var n := 0
    for c in cars:
        if not c.get_meta("empty"):
            n += 1
    return n


# gaari ke aar paar na guzar sakein
func _make_solid(car: Node3D) -> void:
    var body := AnimatableBody3D.new()
    body.sync_to_physics = false
    var shape := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = Vector3(1.9, 1.4, 4.3)
    shape.shape = box
    shape.position.y = 0.75
    body.add_child(shape)
    car.add_child(body)


func _on_officer_died() -> void:
    crime(2, 1)


func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, glow: bool = false) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = 0.4
    if glow:
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    bm.material = m
    mi.mesh = bm
    mi.position = pos
    parent.add_child(mi)
    return mi


# neeli-safed police gaari, upar laal aur neeli batti. Aage ka rukh -Z
func _make_car() -> Node3D:
    var real: Node3D = preload("res://police_car.gd").build()
    if real:
        return real
    var car := Node3D.new()
    car.add_to_group("police_car")
    var blue := Color(0.05, 0.09, 0.25)
    var white := Color(0.92, 0.93, 0.95)
    _box(car, Vector3(0, 0.65, 0), Vector3(1.85, 0.55, 4.3), blue)
    _box(car, Vector3(0, 0.67, 0.1), Vector3(1.88, 0.5, 1.7), white)
    _box(car, Vector3(0, 1.2, 0.25), Vector3(1.6, 0.55, 2.0), Color(0.12, 0.16, 0.2))
    _box(car, Vector3(0, 1.5, 0.25), Vector3(1.62, 0.1, 1.7), white)
    for x in [-0.85, 0.85]:
        for z in [-1.4, 1.4]:
            _box(car, Vector3(x, 0.36, z), Vector3(0.28, 0.7, 0.7), Color(0.03, 0.03, 0.03))
    car.set_meta("red", _box(car, Vector3(-0.35, 1.65, 0.25), Vector3(0.6, 0.2, 0.35), Color(1.0, 0.1, 0.1), true))
    car.set_meta("blue", _box(car, Vector3(0.35, 1.65, 0.25), Vector3(0.6, 0.2, 0.35), Color(0.15, 0.35, 1.0), true))
    for x in [-0.95, 0.95]:
        var l := Label3D.new()
        l.text = "POLICE"
        l.font_size = 64
        l.pixel_size = 0.005
        l.modulate = blue
        l.outline_size = 0
        l.position = Vector3(x, 0.72, 0.1)
        l.rotation.y = PI / 2.0 if x > 0.0 else -PI / 2.0
        car.add_child(l)
    return car


# do sur wala siren
func _make_siren() -> AudioStreamWAV:
    var rate := 11025
    var n := rate
    var data := PackedByteArray()
    data.resize(n * 2)
    var ph := 0.0
    for i in n:
        var f := 700.0 if i < n / 2 else 950.0
        ph += f / float(rate)
        data.encode_s16(i * 2, int(sin(TAU * ph) * 9000.0))
    var w := AudioStreamWAV.new()
    w.format = AudioStreamWAV.FORMAT_16_BITS
    w.mix_rate = rate
    w.loop_mode = AudioStreamWAV.LOOP_FORWARD
    w.loop_end = n
    w.data = data
    return w
