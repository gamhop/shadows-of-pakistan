extends Node

# Har chalti gaari ek record hai (jagah, rukh, raftaar, rang) jo hamesha yaad rehta hai.
# Aap ke saamne aaye to usi jagah asli gaari (vehicle.gd) ban jati hai.
# Door ya peechay chali jaye to model mit jata hai magar record chalta rehta hai,
# is liye us ke peechay jayen to wahi gaari wahin milti hai.
# Gaari ya to kisi shehar ki sadkon par hoti hai ya highway par.

const VehicleScript := preload("res://vehicle.gd")
const Roads := preload("res://roads.gd")
const Cities := preload("res://cities.gd")

const FRONT_IN := 140.0    # saamne: is se qareeb asli gaari
const FRONT_OUT := 165.0   # saamne: is se door wapas record
const BACK_IN := 45.0      # peechay: sirf bohat qareeb wali
const BACK_OUT := 65.0
const NO_POP := 45.0       # is se qareeb aur saamne nayi gaari achanak na bane
const MAX_REAL := 24       # ek waqt mein itni asli gaariyan (FPS ke liye)
const HW_GAP := 170.0      # highway par ausatan har itne meter par ek gaari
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
    var all: Array = Cities.get_all()
    for ci in all.size():
        var total := int(clampf(70.0 * float(all[ci].get("traffic", 1.0)), 30.0, 100.0))
        for i in total:
            cars.append(_city_record(ci))
    for hi in Roads.HIGHWAYS.size():
        for i in int(Roads.length(hi) / HW_GAP):
            cars.append(_highway_record(hi))
    _sync(MAX_REAL, true)


func _kind() -> Dictionary:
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
    return {"kind": kind, "cruise": cruise, "look": rng.randi(), "node": null}


func _city_record(ci: int) -> Dictionary:
    var c := _kind()
    var axis_z := rng.randf() < 0.5
    var sgn := 1.0 if rng.randf() < 0.5 else -1.0
    c["city"] = ci
    c["road"] = float(road_lines[rng.randi() % road_lines.size()])
    c["along"] = rng.randf_range(-bound + 20.0, bound - 20.0)
    c["dir"] = Vector3(0, 0, sgn) if axis_z else Vector3(sgn, 0, 0)
    return c


func _highway_record(hi: int) -> Dictionary:
    var c := _kind()
    c["hw"] = hi
    c["s"] = rng.randf_range(10.0, Roads.length(hi) - 10.0)
    c["sgn"] = 1.0 if rng.randf() < 0.5 else -1.0
    c["cruise"] = float(c["cruise"]) + 4.0
    return c


func _replacement(c: Dictionary) -> Dictionary:
    return _highway_record(c["hw"]) if c.has("hw") else _city_record(c["city"])


# [jagah, rukh]
func _place_of(c: Dictionary) -> Array:
    var dir: Vector3
    var base: Vector3
    if c.has("hw"):
        var info: Array = Roads.at(c["hw"], c["s"])
        base = info[0]
        dir = info[1] * float(c["sgn"])
    else:
        dir = c["dir"]
        var road: float = c["road"]
        var along: float = c["along"]
        var local := Vector3(road, 0.0, along) if absf(dir.z) > 0.5 else Vector3(along, 0.0, road)
        base = Roads.CITY_POS[c["city"]] + local
    return [base + Vector3.UP.cross(dir) * VehicleScript.LANE + Vector3(0, 0.03, 0), dir]


# Door wali gaari sirf hisaab mein aage barhti hai
func _advance(c: Dictionary, delta: float) -> void:
    if c.has("hw"):
        var s: float = c["s"] + c["sgn"] * c["cruise"] * delta
        var total := Roads.length(c["hw"])
        if s < 4.0 or s > total - 4.0:
            c["sgn"] = -c["sgn"]
        c["s"] = clampf(s, 4.0, total - 4.0)
        return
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
    _sync(3, false)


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
            cars[i] = _replacement(c)
            continue
        var v: Node3D = c["node"]
        if v.get("mode") != VehicleScript.Mode.AI:
            cars[i] = _replacement(c)
            continue
        var p := v.global_position
        var out := FRONT_OUT if _in_front(cam, p) else BACK_OUT
        if Vector2(p.x - origin.x, p.z - origin.z).length() > out:
            if c.has("hw"):
                c["s"] = v.get("path_s")
                c["sgn"] = v.get("path_sgn")
            else:
                var dir: Vector3 = v.get("ai_dir")
                var local: Vector3 = p - Roads.CITY_POS[c["city"]]
                c["dir"] = dir
                c["road"] = v.get("road")
                c["along"] = local.z if absf(dir.z) > 0.5 else local.x
            c["node"] = null
            v.queue_free()
        else:
            real += 1

    # 2) jo record qareeb aa gaye unki asli gaari banao, sab se qareeb pehle
    var taken: Array = []
    for n in get_tree().get_nodes_in_group("vehicles"):
        if not n.is_queued_for_deletion():
            taken.append((n as Node3D).global_position)
    var waiting: Array = []
    for c in cars:
        if c["node"] != null:
            continue
        if not c.has("hw"):
            var cp: Vector3 = Roads.CITY_POS[c["city"]]
            if absf(cp.x - origin.x) > 400.0 or absf(cp.z - origin.z) > 400.0:
                continue
        var info := _place_of(c)
        var wp: Vector3 = info[0]
        var wd := Vector2(wp.x - origin.x, wp.z - origin.z).length()
        if wd <= (FRONT_IN if _in_front(cam, wp) else BACK_IN):
            waiting.append([wd, c, wp, info[1]])
    waiting.sort_custom(func(x, y): return x[0] < y[0])
    for item in waiting:
        if budget <= 0 or real >= MAX_REAL:
            break
        var c: Dictionary = item[1]
        var d: float = item[0]
        var pos: Vector3 = item[2]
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
        var v := _make_real(c, pos, item[3])
        if v == null:
            continue
        c["node"] = v
        taken.append(pos)
        budget -= 1
        real += 1
    Engine.set_meta("traffic_status", "%d/%d" % [real, cars.size()])


func _in_front(cam: Camera3D, pos: Vector3) -> bool:
    if cam == null:
        return true
    var to := pos - cam.global_position
    to.y = 0.0
    var fwd := -cam.global_transform.basis.z
    fwd.y = 0.0
    return to.normalized().dot(fwd.normalized()) > 0.35


func _make_real(c: Dictionary, pos: Vector3, dir: Vector3) -> Node3D:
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
    if c.has("hw"):
        v.set("path", c["hw"])
        v.set("path_s", c["s"])
        v.set("path_sgn", c["sgn"])
        v.call("start_ai", dir, 0.0, [], c["cruise"], bound)
    else:
        v.set("grid_origin", Roads.CITY_POS[c["city"]])
        v.call("start_ai", dir, c["road"], road_lines, c["cruise"], bound)
    return v
