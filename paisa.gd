extends Node

# Sadkon par paday paise: cards, paison ki thaili, briefcase, sone ki eent.
# Paidal ya gaari se upar se guzrein to paise jeb mein.

const Roads := preload("res://roads.gd")
const COUNT := 8
const WATERS := 5                # sadak par pani ki bottlein
const WATER := [0, "water", 1.8, 0, "Pani ki botal"]
const PITCH := 65.0
const ROAD_AT := 32.5            # sadak = shehar ke markaz se 32.5 + 65n
# [raqam, model file, bara karne ka hisaab, kitni baar (100 mein se), naam]
const LOOT := [
    [5000, "bank_cards", 5.0, 35, "Bank card"],
    [7500, "money_bag", 2.2, 30, "Paison ki thaili"],
    [10000, "cash_briefcase", 1.6, 20, "Cash briefcase"],
    [15000, "gold_bar", 3.0, 12, "Sone ki eent"],
    [25000, "gold_stack", 2.2, 3, "Sone ka dher"],
]

var main_node: Node
var holder: Node3D
var items: Array = []
var wait := 0.0
var spin := 0.0
var rng := RandomNumberGenerator.new()
var disc: CylinderMesh
var scenes: Dictionary = {}


func _ready() -> void:
    main_node = get_parent()
    rng.randomize()
    holder = Node3D.new()
    holder.position = -Roads.offset()
    main_node.add_child.call_deferred(holder)


# neeche halka sunehri gol nishan taake door se nazar aaye
func _disc() -> CylinderMesh:
    if disc == null:
        var m := StandardMaterial3D.new()
        m.albedo_color = Color(1.0, 0.82, 0.2, 0.45)
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        disc = CylinderMesh.new()
        disc.top_radius = 0.55
        disc.bottom_radius = 0.55
        disc.height = 0.02
        disc.material = m
    return disc


func _near_only(n: Node) -> void:
    var gi := n as GeometryInstance3D
    if gi:
        gi.visibility_range_end = 90.0
        gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    for ch in n.get_children():
        _near_only(ch)


func _item(entry: Array) -> Node3D:
    var file: String = entry[1]
    if file != "water" and not scenes.has(file):
        var path := "res://assets/models/" + file + ".glb"
        scenes[file] = load(path) if ResourceLoader.exists(path) else null
    var scene := scenes.get(file) as PackedScene
    var model: Node3D = null
    if file == "water":
        var bakery = main_node.get("bakery")
        if bakery:
            model = bakery.call("_prim", "water")
    elif scene != null:
        model = scene.instantiate() as Node3D
    if model == null:
        return null
    var n := Node3D.new()
    model.scale *= float(entry[2])
    n.add_child(model)
    var ring := MeshInstance3D.new()
    ring.mesh = _disc()
    ring.position.y = -0.2
    n.add_child(ring)
    _near_only(n)
    var tag := Label3D.new()
    tag.text = "Rs %d" % int(entry[0]) if int(entry[0]) > 0 else "Pani"
    tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    tag.font_size = 40
    tag.pixel_size = 0.005
    tag.outline_size = 12
    tag.modulate = Color(1.0, 0.92, 0.4)
    tag.position.y = 1.25
    tag.visibility_range_end = 30.0
    n.add_child(tag)
    return n


# us shehar ka markaz jis ke andar yeh jagah hai (naqshe wali jagah), warna null
func _city(at: Vector3) -> Variant:
    for i in Roads.CITY_POS.size():
        var c: Vector3 = Roads.CITY_POS[i]
        var h: float = Roads.half(i)
        if absf(at.x - c.x) < h and absf(at.z - c.z) < h:
            return c
    return null


func _snap(v: float) -> float:
    return roundf((v - ROAD_AT) / PITCH) * PITCH + ROAD_AT


func _spawn(me: Vector3) -> void:
    var real := me + Roads.offset()
    var centre = _city(real)
    if centre == null:
        return
    var c: Vector3 = centre
    var angle := rng.randf() * TAU
    var at := real + Vector3(cos(angle), 0.0, sin(angle)) * rng.randf_range(20.0, 110.0)
    var side := rng.randf_range(-4.5, 4.5)
    if rng.randf() < 0.5:
        at.x = c.x + _snap(at.x - c.x) + side
    else:
        at.z = c.z + _snap(at.z - c.z) + side
    var roll := rng.randi_range(1, 100)
    var pick: Array = LOOT[0]
    for entry in LOOT:
        roll -= int(entry[3])
        if roll <= 0:
            pick = entry
            break
    var waters := 0
    for it in items:
        if int(it.get_meta("amount")) == 0:
            waters += 1
    if waters < WATERS:
        pick = WATER
    var n := _item(pick)
    if n == null:
        return
    n.position = Vector3(at.x, 0.3, at.z)
    n.set_meta("amount", int(pick[0]))
    n.set_meta("title", str(pick[4]))
    holder.add_child(n)
    items.append(n)


func _process(delta: float) -> void:
    if holder == null or not holder.is_inside_tree():
        return
    var player := main_node.get("player") as Node3D
    if player == null:
        return
    var me := player.global_position
    var reach := 1.4
    if bool(main_node.get("driving")):
        var drive = main_node.get("drive")
        if drive:
            var car = drive.get("car")
            if car != null and is_instance_valid(car):
                me = (car as Node3D).global_position
                reach = 2.8
    spin += delta
    for i in range(items.size() - 1, -1, -1):
        var n: Node3D = items[i]
        var at := n.global_position
        var d := Vector2(at.x - me.x, at.z - me.z).length()
        if d < reach:
            _take(int(n.get_meta("amount")), str(n.get_meta("title")))
        if d < reach or d > 180.0:
            items.remove_at(i)
            n.queue_free()
        else:
            n.rotation.y = spin * 1.6
    wait -= delta
    if wait <= 0.0 and items.size() < COUNT + WATERS:
        wait = 0.6
        _spawn(me)


func _take(amount: int, title: String) -> void:
    if amount == 0:    # pani: sehat +10, aur khali botal bakery mein wapas ho sakti hai
        main_node.set("health", minf(float(main_node.get("health")) + 10.0, 100.0))
        var bakery = main_node.get("bakery")
        if bakery:
            bakery.set("bottles", int(bakery.get("bottles")) + 1)
        var toast = main_node.get("survival")
        if toast:
            toast.call("_show_toast", "%s  Sehat +10" % title)
        return
    var economy = main_node.get("economy")
    if economy:
        economy.call("add_money", amount)
    var survival = main_node.get("survival")
    if survival:
        survival.call("_show_toast", "%s  +Rs %d" % [title, amount])
