extends Node3D

# Race ke 4 hareef: hamare dushman, ek jaisi racing wardi aur number 1-4 ke saath.
const Hero := preload("res://hero_avatar.gd")
const Shauq := preload("res://shauq.gd")
const Roads := preload("res://roads.gd")

var list: Array = []      # {node, pos, next, speed, top, grid, done}
var main_node: Node

# har hareef aap ki gaari ki top speed ka itna hissa chalata hai
const SKILL := [0.78, 0.83, 0.88, 0.93]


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
        list.append({"node": n, "pos": grid - Vector3(28, 0, 0), "grid": grid, "next": 1,
                "speed": 0.0, "skill": SKILL[i], "done": false})


# sab apni jagah par pahunch gaye?
func gather(delta: float) -> bool:
    var all_in := true
    for r in list:
        r["pos"] = (r["pos"] as Vector3).move_toward(r["grid"], 12.0 * delta)
        _place(r, Vector3(1, 0, 0))
        all_in = all_in and r["pos"] == r["grid"]
    return all_in


func run(delta: float, points: Array, total: int, passed: int, here: Vector3) -> void:
    # aap ki apni gaari aur Settings ki "Car speed" ke hisaab se
    var pace := float(Engine.get_meta("car_speed", 0.7))
    var car = main_node.get("drive").get("car")
    var best := 20.0
    var accel := 8.0
    if car != null and is_instance_valid(car):
        best = float(car.get("max_speed"))
        accel = float(car.get("accel"))
    var top := best * pace
    var pull := accel * (0.4 + 0.6 * pace) * 0.7
    var seg: float = (points[0] as Vector3).distance_to(points[1])
    var mine: float = passed * seg - here.distance_to(points[passed % points.size()])
    for r in list:
        if r["done"]:
            continue
        # aage nikal jayen to thora dheere, peeche reh jayen to thora tez
        var theirs: float = int(r["next"]) * seg - (r["pos"] as Vector3).distance_to(points[r["next"] % points.size()])
        var band := clampf((mine - theirs) / 120.0, -1.0, 1.0)
        var goal: float = top * float(r["skill"]) * (1.0 + band * (0.06 if band > 0.0 else 0.12))
        r["speed"] = move_toward(r["speed"], goal, pull * delta)
        var target: Vector3 = points[r["next"] % points.size()]
        var to: Vector3 = target - r["pos"]
        r["pos"] = (r["pos"] as Vector3).move_toward(target, r["speed"] * delta)
        _place(r, to)
        if (target - (r["pos"] as Vector3)).length() < 3.0:
            r["next"] += 1
            r["speed"] *= 0.55        # mor par aahista
            r["done"] = r["next"] > total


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
