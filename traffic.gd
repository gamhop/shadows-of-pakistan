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
const CELL := 500.0         # shehar 500 m ke khano mein; khana pehli baar qareeb aane par bharta hai
const CELL_CARS := 170.0    # ek khane mein chalti gaariyan (x shehar ka traffic)
const SLICES := 5           # door ki gaariyan baari baari aage barhti hain

var main_node: Node
var city_node: Node = null
var cars: Array = []
var rng := RandomNumberGenerator.new()
var tick_t := 0.0
var pitch := 65.0
var cell_done: Dictionary = {}
var city_lines: Array = []
var slice := 0
var prune_t := 0.0


func _ready() -> void:
    main_node = get_parent()


func respawn(city: Node, _lines: Array, seed_v: int) -> void:
    cars.clear()
    cell_done.clear()
    city_node = city
    if city == null:
        return
    rng.seed = seed_v
    var consts: Dictionary = city.get_script().get_script_constant_map()
    pitch = float(consts["PITCH"])
    city_lines = []
    for g in Roads.CITY_GRID:
        var list: Array = []
        for k in int(g) + 1:
            list.append((k - g / 2.0) * pitch)
        city_lines.append(list)
    for hi in Roads.HIGHWAYS.size():
        for i in int(Roads.length(hi) / HW_GAP):
            var c := _highway_record(hi)
            _remember_spot(c)
            cars.append(c)
    _ensure_cells()
    _sync(MAX_REAL, true)


# shehar ka koi khana pehli baar qareeb aaye to us ki gaariyan banti hain, phir yaad rehti hain
func _ensure_cells() -> void:
    var player := main_node.get("player") as Node3D
    if player == null:
        return
    var all: Array = Cities.get_all()
    var here := player.global_position + Roads.offset()
    for ci in Roads.CITY_POS.size():
        var p: Vector3 = Roads.CITY_POS[ci]
        var half := Roads.half(ci)
        var lx := here.x - p.x
        var lz := here.z - p.z
        if absf(lx) > half + 400.0 or absf(lz) > half + 400.0:
            continue
        for kx in range(int(floorf((lx - 350.0) / CELL)), int(floorf((lx + 350.0) / CELL)) + 1):
            for kz in range(int(floorf((lz - 350.0) / CELL)), int(floorf((lz + 350.0) / CELL)) + 1):
                var key := Vector3i(ci, kx, kz)
                if cell_done.has(key):
                    continue
                cell_done[key] = true
                # khane ka shehar ke andar wala hissa
                var area := Rect2(kx * CELL, kz * CELL, CELL, CELL).intersection(Rect2(-half + 7.0, -half + 7.0, half * 2.0 - 14.0, half * 2.0 - 14.0))
                if area.size.x < pitch or area.size.y < pitch:
                    continue
                var n := int(CELL_CARS * float(all[ci].get("traffic", 1.0)) * area.get_area() / (CELL * CELL))
                for i in n:
                    var c := _city_record(ci, area)
                    c["key"] = key
                    _remember_spot(c)
                    cars.append(c)


# bohat door (3 km+) ke khano ki gaariyan bhool jao, wapas aane par dobara banti hain
func _prune(here: Vector3) -> void:
    var drop: Dictionary = {}
    for key in cell_done.keys():
        var p: Vector3 = Roads.CITY_POS[key.x]
        var centre := Vector2(p.x + (key.y + 0.5) * CELL, p.z + (key.z + 0.5) * CELL)
        if centre.distance_to(Vector2(here.x, here.z)) > 3000.0:
            drop[key] = true
            cell_done.erase(key)
    if drop.is_empty():
        return
    cars = cars.filter(func(c): return c["node"] != null or not drop.has(c.get("key")))


func _remember_spot(c: Dictionary) -> void:
    var info := _place_of(c)
    var p: Vector3 = info[0]
    c["wx"] = p.x
    c["wz"] = p.z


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
    elif roll >= 0.95:
        kind = "supercar"
        cruise = rng.randf_range(9.0, 13.0)
    elif roll >= 0.88:
        kind = "humvee"
        cruise = rng.randf_range(7.0, 10.0)
    return {"kind": kind, "cruise": cruise, "look": rng.randi(), "node": null}


func _city_record(ci: int, area: Rect2) -> Dictionary:
    var c := _kind()
    var axis_z := rng.randf() < 0.5
    var sgn := 1.0 if rng.randf() < 0.5 else -1.0
    var first: float = city_lines[ci][0]
    var lo := area.position.x if axis_z else area.position.y
    var span := area.size.x if axis_z else area.size.y
    var k0 := int(ceilf((lo - first) / pitch))
    var k1 := int(floorf((lo + span - first) / pitch))
    c["city"] = ci
    c["area"] = area
    c["road"] = first + rng.randi_range(k0, maxi(k0, k1)) * pitch
    var a0 := area.position.y if axis_z else area.position.x
    var a1 := area.end.y if axis_z else area.end.x
    var limit := Roads.half(ci) - 20.0
    c["along"] = clampf(rng.randf_range(a0, a1), -limit, limit)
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
    if c.has("hw"):
        return _highway_record(c["hw"])
    var n := _city_record(c["city"], c["area"])
    n["key"] = c.get("key")
    return n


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
        var s: float = c["s"] + c["sgn"] * c["cruise"] * float(Engine.get_meta("car_speed", 0.7)) * delta
        var total := Roads.length(c["hw"])
        if s < 4.0 or s > total - 4.0:
            c["sgn"] = -c["sgn"]
        c["s"] = clampf(s, 4.0, total - 4.0)
        return
    var dir: Vector3 = c["dir"]
    var is_z := absf(dir.z) > 0.5
    var da := dir.z if is_z else dir.x
    var a: float = c["along"]
    var b := a + da * float(c["cruise"]) * float(Engine.get_meta("car_speed", 0.7)) * delta
    var half := Roads.half(c["city"])
    if b * da > half - 14.0:
        c["dir"] = -dir
        return
    c["along"] = b
    var first: float = city_lines[c["city"]][0]
    var ka := int(floorf((a - first) / pitch))
    var kb := int(floorf((b - first) / pitch))
    if ka != kb:
        var r := rng.randf()
        if r < 0.4:
            var turn := Vector3.UP.cross(dir)
            if r >= 0.2:
                turn = -turn
            var old_road: float = c["road"]
            c["dir"] = turn
            c["road"] = first + maxi(ka, kb) * pitch
            c["along"] = old_road


func _process(delta: float) -> void:
    if city_node == null or not is_instance_valid(city_node):
        return
    tick_t += delta
    if tick_t < TICK:
        return
    var step := minf(tick_t, 0.5)
    tick_t = 0.0
    _ensure_cells()
    var player := main_node.get("player") as Node3D
    if player == null:
        return
    var here := player.global_position + Roads.offset()
    prune_t += step
    if prune_t > 10.0:
        prune_t = 0.0
        _prune(here)
    slice = (slice + 1) % SLICES
    for i in range(slice, cars.size(), SLICES):
        var c: Dictionary = cars[i]
        # shehar ki door wali gaariyan wahin ruki yaad rehti hain
        if c["node"] != null or (c.has("city") and (absf(c["wx"] - here.x) > 700.0 or absf(c["wz"] - here.z) > 700.0)):
            continue
        _advance(c, step * SLICES)
        _remember_spot(c)
    _sync(3, false)


func _sync(budget: int, first: bool) -> void:
    var player := main_node.get("player") as Node3D
    if player == null:
        return
    var off := Roads.offset()
    var origin := player.global_position + off
    var cam := get_viewport().get_camera_3d()
    var real := 0

    # 1) asli gaariyan: chalayi gayi ko chhor do, door wali ko record bana do
    for i in cars.size():
        var c: Dictionary = cars[i]
        if c["node"] == null:
            continue
        if not is_instance_valid(c["node"]):
            cars[i] = _replacement(c)
            _remember_spot(cars[i])
            continue
        var v: Node3D = c["node"]
        if v.get("mode") != VehicleScript.Mode.AI:
            cars[i] = _replacement(c)
            _remember_spot(cars[i])
            continue
        var p := v.global_position + off
        var out := FRONT_OUT if _in_front(cam, p) else BACK_OUT
        if Engine.get_meta("quiet", false) or Vector2(p.x - origin.x, p.z - origin.z).length() > out:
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
            c["wx"] = p.x
            c["wz"] = p.z
            v.queue_free()
        else:
            real += 1

    # 2) jo record qareeb aa gaye unki asli gaari banao, sab se qareeb pehle
    var taken: Array = []
    for n in get_tree().get_nodes_in_group("vehicles"):
        if not n.is_queued_for_deletion():
            taken.append((n as Node3D).global_position + off)
    var waiting: Array = []
    for c in cars:
        if c["node"] != null or absf(c["wx"] - origin.x) > 200.0 or absf(c["wz"] - origin.z) > 200.0:
            continue
        var info := _place_of(c)
        var wp: Vector3 = info[0]
        var wd := Vector2(wp.x - origin.x, wp.z - origin.z).length()
        if wd <= (FRONT_IN if _in_front(cam, wp) else BACK_IN):
            waiting.append([wd, c, wp, info[1]])
    waiting.sort_custom(func(x, y): return x[0] < y[0])
    for item in waiting:
        var most: int = MAX_REAL / 2 if Engine.get_meta("fast", true) else MAX_REAL
        if Engine.get_meta("night_on", false):
            most = most / 2        # raat ko kam traffic
        if Engine.get_meta("quiet", false):
            most = 0
        if budget <= 0 or real >= most:
            break
        var c: Dictionary = item[1]
        var d: float = item[0]
        var pos: Vector3 = item[2]
        if first and d < 30.0:
            continue
        if not first and d < NO_POP and (cam == null or not cam.is_position_behind(pos - off)):
            continue
        var empty := true
        for t in taken:
            if pos.distance_to(t) < 9.0:
                empty = false
                break
        if not empty:
            continue
        var v := _make_real(c, pos, item[3])   # factory ke andar asal naqshe wali jagah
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
    var to := pos - Roads.offset() - cam.global_position
    to.y = 0.0
    var fwd := -cam.global_transform.basis.z
    fwd.y = 0.0
    return to.normalized().dot(fwd.normalized()) > 0.35


# jo gaari aap chala rahe hain, sadak par wo doosron se thori zyada nazar aaye
const SAME_CHANCE := 0.12


func _like_mine(c: Dictionary, pos: Vector3, rot: float) -> bool:
    var drive = main_node.get("drive")
    var mine = drive.get("car") if drive else null
    if mine == null or not is_instance_valid(mine) or not mine.has_meta("model_key"):
        return false
    if not c.has("same"):
        c["same"] = rng.randf()
    if float(c["same"]) >= SAME_CHANCE:
        return false
    var key := str(mine.get_meta("model_key"))
    if key == "sedan":
        return preload("res://sedan.gd").make(city_node, pos, rot, int(mine.get_meta("look_i", 0)))
    if key.begins_with("bike_"):
        city_node.call("_make_bike", pos, rot, key)
        return true
    if key in ["aa_tank", "cannon"]:     # fauji bhaari gaariyan traffic mein nahi
        return false
    return city_node.call("_make_model_vehicle", key, pos, rot)


func _make_real(c: Dictionary, pos: Vector3, dir: Vector3) -> Node3D:
    var rot := atan2(-dir.x, -dir.z)
    var before = city_node.get("last_vehicle")
    # ek hi record har baar usi rang ka bane
    var city_rng: RandomNumberGenerator = city_node.get("rng")
    city_rng.seed = c["look"]
    var kind := str(c["kind"])
    if _like_mine(c, pos, rot):
        kind = ""      # aap wali gaari ban chuki
    match kind:
        "":
            pass
        "rickshaw":
            city_node.call("_make_car", pos, rot)
        "bike":
            city_node.call("_make_bike", pos, rot)
        "supercar":
            if not city_node.call("_make_model_vehicle", "supercar", pos, rot):
                city_node.call("_make_car", pos, rot)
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
        v.call("start_ai", dir, 0.0, [], c["cruise"], 0.0)
    else:
        v.set("grid_origin", Roads.CITY_POS[c["city"]] - Roads.offset())
        v.call("start_ai", dir, c["road"], city_lines[c["city"]], c["cruise"], Roads.half(c["city"]))
    return v
