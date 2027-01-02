extends Node3D

# Race ke 4 hareef: hamare dushman, ek jaisi racing wardi aur number 1-4 ke saath.
const Hero := preload("res://hero_avatar.gd")
const Shauq := preload("res://shauq.gd")
const Roads := preload("res://roads.gd")

var list: Array = []      # {node, pos, next, speed, top, grid, done}
var main_node: Node

# har hareef aap ki gaari ki top speed ka itna hissa chalata hai
const SKILL := [0.78, 0.83, 0.88, 0.93]
const Body := preload("res://racer_body.gd")
const LANE_MAX := 4.0


func spawn(main: Node, points: Array, bike: bool) -> void:
    clear()
    main_node = main
    _enemies(false)
    var city: Node = main.get("city")
    var start: Vector3 = points[0]
    for i in 4:
        var n := Node3D.new()
        add_child(n)
        var size := Vector3(0.8, 1.2, 2.0)
        var key := "bike_race" if bike else "supercar"
        if city and city.call("_make_model_vehicle", key, Vector3.ZERO, 0.0):
            var v: Node3D = city.get("last_vehicle")
            size = v.get("size")
            v.remove_from_group("vehicles")      # in mein player na baithe
            v.process_mode = Node.PROCESS_MODE_DISABLED
            if v is CollisionObject3D:
                (v as CollisionObject3D).collision_layer = 0
                (v as CollisionObject3D).collision_mask = 0
            v.reparent(n, false)
            v.position = Vector3.ZERO
            v.rotation = Vector3.ZERO
        if bike:
            var rider := Hero.new()
            rider.setup()
            n.add_child(rider)
            rider.position = rider.sit_in() + Vector3(0.0, -0.15, 0.1)
            Shauq.wear_suit(rider, true)
        # thos dabba: aap ki gaari aar-paar nahi ja sakti
        var solid := Body.new()
        var shape := CollisionShape3D.new()
        var box := BoxShape3D.new()
        box.size = size
        shape.shape = box
        shape.position.y = size.y / 2.0
        solid.add_child(shape)
        n.add_child(solid)
        var tag := Label3D.new()
        tag.text = str(i + 1)
        tag.font_size = 72
        tag.outline_size = 18
        tag.pixel_size = 0.006
        tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        tag.modulate = Color(1.0, 0.85, 0.1)
        tag.position.y = maxf(size.y, 1.6) + 0.7
        n.add_child(tag)
        var side := (3.2 if bike else 4.0) * (-1.0 if i % 2 == 0 else 1.0)
        var grid := start + Vector3(-6.0 * float(i / 2), 0, side)
        var entry := {"node": n, "pos": grid - Vector3(28, 0, 0), "grid": grid, "next": 1,
                "s": -6.0 * float(i / 2), "lane": side, "want": side, "size": size,
                "speed": 0.0, "skill": SKILL[i], "done": false}
        solid.entry = entry
        list.append(entry)


# sab apni jagah par pahunch gaye?
func gather(delta: float) -> bool:
    var all_in := true
    for r in list:
        r["pos"] = (r["pos"] as Vector3).move_toward(r["grid"], 12.0 * delta)
        _place(r, Vector3(1, 0, 0))
        all_in = all_in and r["pos"] == r["grid"]
    return all_in


# track ke shuru se s meter par: [jagah, rukh]
static func _along(points: Array, s: float) -> Array:
    var total := 0.0
    for i in points.size():
        total += (points[i] as Vector3).distance_to(points[(i + 1) % points.size()])
    var left := fposmod(s, total)
    for i in points.size():
        var a: Vector3 = points[i]
        var b: Vector3 = points[(i + 1) % points.size()]
        var seg := a.distance_to(b)
        if left <= seg or i == points.size() - 1:
            var dir := (b - a) / seg
            return [a + dir * left, dir]
        left -= seg
    return [points[0], Vector3(1, 0, 0)]


# start se "next" number wale nuqte tak ka faasla
static func _reach(points: Array, next: int) -> float:
    var d := 0.0
    for i in next:
        d += (points[i % points.size()] as Vector3).distance_to(points[(i + 1) % points.size()])
    return d


func run(delta: float, points: Array, total: int, passed: int, here: Vector3) -> void:
    # aap ki apni gaari aur Settings ki "Car speed" ke hisaab se
    var pace := float(Engine.get_meta("car_speed", 0.7))
    var car = main_node.get("drive").get("car")
    var best := 20.0
    var accel := 8.0
    var mine_size := Vector3(1.9, 1.5, 4.2)
    if car != null and is_instance_valid(car):
        best = float(car.get("max_speed"))
        accel = float(car.get("accel"))
        mine_size = car.get("size")
    var top := best * pace
    var pull := accel * (0.4 + 0.6 * pace) * 0.7
    # aap track par kahan: kitna aage (s) aur kis lane mein
    var mine: float = _reach(points, passed) - here.distance_to(points[passed % points.size()])
    var spot := _along(points, mine)
    var mine_lane: float = (here - (spot[0] as Vector3)).dot((spot[1] as Vector3).cross(Vector3.UP))
    var mine_speed := 0.0
    if car != null and is_instance_valid(car):
        mine_speed = absf(float(car.get("speed")))

    for r in list:
        var size: Vector3 = r["size"]
        var theirs: float = r["s"]
        # aage nikal jayen to thora dheere, peeche reh jayen to thora tez
        var band := clampf((mine - theirs) / 150.0, -1.0, 1.0)
        var goal: float = top * float(r["skill"]) * (1.0 + band * (0.06 if band > 0.0 else 0.12))
        if r["done"]:
            goal = 0.0
        var at := _along(points, theirs)
        var dir: Vector3 = at[1]
        # mor se pehle aahista
        var turn := _along(points, theirs + 18.0)[1] as Vector3
        if dir.dot(turn) < 0.5:
            goal = minf(goal, top * 0.55)
        # saamne koi (aap ya doosra racer)? doosri lane lo, jagah na ho to peeche raho
        var others: Array = [[mine, mine_lane, mine_size, mine_speed]]
        for o in list:
            if not is_same(o, r):
                others.append([o["s"], o["lane"], o["size"], o["speed"]])
        var want: float = r["want"]
        for o in others:
            var ahead: float = float(o[0]) - theirs
            var length: float = (size.z + (o[2] as Vector3).z) * 0.5
            var width: float = (size.x + (o[2] as Vector3).x) * 0.5 + 0.2
            var side: float = float(r["lane"]) - float(o[1])
            if ahead > 0.0 and ahead < length + 9.0 and absf(side) < width:
                var away := 1.0 if side >= 0.0 else -1.0
                var pick := float(o[1]) + away * (width + 0.3)
                if absf(pick) > LANE_MAX:
                    pick = float(o[1]) - away * (width + 0.3)
                want = clampf(pick, -LANE_MAX, LANE_MAX)
                if ahead < length + 1.5:
                    goal = minf(goal, float(o[3]) * 0.9)
            if absf(ahead) < length and absf(side) < width:
                # ek doosre ke andar nahi: alag karo
                var out := 1.0 if side >= 0.0 else -1.0
                r["lane"] = clampf(float(r["lane"]) + out * 4.0 * delta, -LANE_MAX, LANE_MAX)
                if ahead > 0.0:
                    r["speed"] = minf(r["speed"], float(o[3]) * 0.8)
        var slowing: float = 22.0 if goal < float(r["speed"]) else pull
        r["speed"] = move_toward(r["speed"], goal, slowing * delta)
        r["lane"] = move_toward(r["lane"], want, 3.5 * delta)
        r["s"] = theirs + float(r["speed"]) * delta
        var now := _along(points, r["s"])
        var ndir: Vector3 = now[1]
        var to: Vector3 = (now[0] as Vector3) + ndir.cross(Vector3.UP) * float(r["lane"])
        # mor par gol ghoomein
        r["pos"] = (r["pos"] as Vector3).lerp(to, 1.0 - exp(-10.0 * delta))
        _place(r, ndir)
        while int(r["next"]) <= total and float(r["s"]) >= _reach(points, r["next"]):
            r["next"] += 1
        r["done"] = int(r["next"]) > total


func _place(r: Dictionary, dir: Vector3) -> void:
    var n: Node3D = r["node"]
    n.global_position = (r["pos"] as Vector3) - Roads.offset()
    if Vector2(dir.x, dir.z).length() > 0.5:
        n.rotation.y = lerp_angle(n.rotation.y, atan2(-dir.x, -dir.z), 0.2)


func finished() -> int:
    var k := 0
    for r in list:
        if r["done"]:
            k += 1
    return k


func clear() -> void:
    for r in list:
        (r["node"] as Node).queue_free()
    list.clear()
    _enemies(true)


# race ke dauran sadak wale dushman hat jate hain (wohi racer bante hain)
func _enemies(on: bool) -> void:
    if main_node == null:
        return
    for c in main_node.get_children():
        var sc: Script = c.get_script()
        if sc and sc.resource_path == "res://combat.gd" and c.get("holder"):
            var h: Node3D = c.get("holder")
            h.visible = on
            h.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
