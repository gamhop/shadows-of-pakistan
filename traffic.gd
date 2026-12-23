extends Node

# Chalti traffic ke do roop:
#   door   : sirf ek record (jagah, rukh, raftaar). Koi 3D model nahi.
#   qareeb : usi jagah asli gaari (vehicle.gd) ban jati hai.
# Door jane par model mit jata hai magar record chalta rehta hai.
# Jis gaari ko aap chala lein wo traffic se nikal kar wahin ki wahin rehti hai.
# main.gd load_city() mein respawn(city, lines, seed) bulata hai.

const VehicleScript := preload("res://vehicle.gd")
const NEAR_IN := 105.0     # is se qareeb: asli gaari
const NEAR_OUT := 135.0    # is se door: wapas record
const NO_POP := 45.0       # is se qareeb aur saamne nayi gaari achanak na bane
const MAX_REAL := 32       # ek waqt mein itni asli gaariyan (FPS ke liye)
const TICK := 0.2

var main_node: Node
var city_node: Node = null
var road_lines: Array = []
var bound := 105.0
var cars: Array = []
var rng := RandomNumberGenerator.new()
var tick_t := 0.0


func _ready() -> void:
    main_node = get_parent()


func respawn(city: Node, lines: Array, seed_v: int) -> void:
    cars.clear()
    city_node = city
    road_lines = lines
    if city == null or lines.size() < 2:
        return
    rng.seed = seed_v
    var consts: Dictionary = city.get_script().get_script_constant_map()
    if consts.has("HALF"):
        bound = float(consts["HALF"])
    var cfg: Dictionary = city.get("cfg")
    var total := int(clampf(90.0 * float(cfg.get("traffic", 1.0)), 45.0, 125.0))
    for i in total:
        cars.append(_new_record())
    _sync(MAX_REAL, true)


func _new_record() -> Dictionary:
    var axis_z := rng.randf() < 0.5
    var sgn := 1.0 if rng.randf() < 0.5 else -1.0
    var road: float = road_lines[rng.randi() % road_lines.size()]
    var along := rng.randf_range(-bound + 20.0, bound - 20.0)
    var roll := rng.randf()
    var kind := "car"
    var cruise := rng.randf_range(7.0, 11.0)
    if roll >= 0.35 and roll < 0.55:
        kind = "rickshaw"
        cruise = rng.randf_range(5.0, 8.0)
    elif roll >= 0.55 and roll < 0.88:
        kind = "bike"
        cruise = rng.randf_range(9.0, 13.0)
    elif roll >= 0.88:
        kind = "humvee"
        cruise = rng.randf_range(7.0, 10.0)
    return {
        "kind": kind, "cruise": cruise, "road": road, "along": along,
        "dir": Vector3(0, 0, sgn) if axis_z else Vector3(sgn, 0, 0),
        "look": rng.randi(), "node": null,
    }


func _pos_of(c: Dictionary) -> Vector3:
    var dir: Vector3 = c["dir"]
    var road: float = c["road"]
    var along: float = c["along"]
    var base := Vector3(road, 0.03, along) if absf(dir.z) > 0.5 else Vector3(along, 0.03, road)
    return base + Vector3.UP.cross(dir) * VehicleScript.LANE


# Door wali gaari: sadak par aage barhao, chauraahe par kabhi kabhi mur jao
func _advance(c: Dictionary, delta: float) -> void:
    var dir: Vector3 = c["dir"]
    var is_z := absf(dir.z) > 0.5
    var da := dir.z if is_z else dir.x
    var a: float = c["along"]
    var b := a + da * float(c["cruise"]) * delta
    if b * da > bound - 14.0:
        c["dir"] = -dir
        return
    c["along"] = b
    for l in road_lines:
        var lf: float = l
        if (lf - a) * da > 0.0 and (lf - b) * da <= 0.0:
            var r := rng.randf()
            if r < 0.4:
                var turn := Vector3.UP.cross(dir)
                if r >= 0.2:
                    turn = -turn
                var old_road: float = c["road"]
                c["dir"] = turn
                c["road"] = lf
                c["along"] = old_road
            return


func _process(delta: float) -> void:
    if city_node == null or not is_instance_valid(city_node):
        return
    tick_t += delta
    if tick_t < TICK:
        return
    var step := minf(tick_t, 0.5)
    tick_t = 0.0
    for c in cars:
        if c["node"] == null:
            _advance(c, step)
    _sync(2, false)


func _sync(budget: int, first: bool) -> void:
    var player := main_node.get("player") as Node3D
    if player == null:
        return
    var origin := player.global_position
    var cam := get_viewport().get_camera_3d()
    var real := 0

    # 1) asli gaariyan: chalayi gayi ko chhor do, door wali ko record bana do
    for i in cars.size():
        var c: Dictionary = cars[i]
        if c["node"] == null:
            continue
        if not is_instance_valid(c["node"]):
            cars[i] = _new_record()
            continue
        var v: Node3D = c["node"]
        if v.get("mode") != VehicleScript.Mode.AI:
            cars[i] = _new_record()
            continue
        var p := v.global_position
        if Vector2(p.x - origin.x, p.z - origin.z).length() > NEAR_OUT:
            var dir: Vector3 = v.get("ai_dir")
            c["dir"] = dir
            c["road"] = v.get("road")
            c["along"] = p.z if absf(dir.z) > 0.5 else p.x
            c["node"] = null
            v.queue_free()
        else:
            real += 1

    # 2) jo record qareeb aa gaye unki asli gaari banao
    var taken: Array = []
    for n in get_tree().get_nodes_in_group("vehicles"):
        if not n.is_queued_for_deletion():
            taken.append((n as Node3D).global_position)
    for c in cars:
        if budget <= 0 or real >= MAX_REAL:
            break
        if c["node"] != null:
            continue
        var pos := _pos_of(c)
        var d := Vector2(pos.x - origin.x, pos.z - origin.z).length()
        if d > NEAR_IN:
            continue
        if first and d < 30.0:
            continue
        if not first and d < NO_POP and (cam == null or not cam.is_position_behind(pos)):
            continue
        var empty := true
        for t in taken:
            if pos.distance_to(t) < 9.0:
                empty = false
                break
        if not empty:
            continue
        var v := _make_real(c, pos)
        if v == null:
            continue
        c["node"] = v
        taken.append(pos)
        budget -= 1
        real += 1
    Engine.set_meta("traffic_status", "%d/%d" % [real, cars.size()])


func _make_real(c: Dictionary, pos: Vector3) -> Node3D:
    var dir: Vector3 = c["dir"]
    var rot := atan2(-dir.x, -dir.z)
    var before = city_node.get("last_vehicle")
    # ek hi record har baar usi rang ka bane
    var city_rng: RandomNumberGenerator = city_node.get("rng")
    city_rng.seed = c["look"]
    match str(c["kind"]):
        "rickshaw":
            city_node.call("_make_rickshaw", pos, rot)
        "bike":
            city_node.call("_make_bike", pos, rot)
        "humvee":
            if not city_node.call("_make_model_vehicle", "humvee", pos, rot):
                city_node.call("_make_car", pos, rot)
        _:
            city_node.call("_make_car", pos, rot)
    var v = city_node.get("last_vehicle")
    if v == null or (is_instance_valid(before) and v == before):
        return null
    v.call("start_ai", dir, c["road"], road_lines, c["cruise"], bound)
    return v
