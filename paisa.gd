extends Node

# Sadkon par paday paise: cards, paison ki thaili, briefcase, sone ki eent.
# Paidal ya gaari se upar se guzrein to paise jeb mein.

const Roads := preload("res://roads.gd")
const AxeKit := preload("res://axe_kit.gd")
const Showroom := preload("res://showroom.gd")
const CASH := [0, "money_bag", 2.2, 0, "Money"]
const GOLD := [0, "gold_bar", 3.0, 0, "Gold"]
const COUNT := 8
const WATERS := 5                # sadak par pani ki bottlein
const WATER := [0, "water", 1.8, 0, "Water bottle"]
const PITCH := 65.0
const ROAD_AT := 32.5            # sadak = shehar ke markaz se 32.5 + 65n
# [raqam, model file, bara karne ka hisaab, kitni baar (100 mein se), naam]
const LOOT := [
    [500, "bank_cards", 5.0, 35, "Bank card"],
    [800, "money_bag", 2.2, 30, "Money bag"],
    [1200, "cash_briefcase", 1.6, 20, "Cash briefcase"],
    [2000, "gold_bar", 3.0, 12, "Gold bar"],
    [5000, "gold_stack", 2.2, 3, "Gold pile"],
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
    add_to_group("paisa")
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
    tag.text = "Rs %d" % int(entry[0]) if int(entry[0]) > 0 else "Water"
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
            if n.has_meta("arm"):
                _take_arm(str(n.get_meta("arm")), str(n.get_meta("title")))
            else:
                _take(int(n.get_meta("amount")), str(n.get_meta("title")))
        var old := false
        if n.has_meta("ttl"):
            var left := float(n.get_meta("ttl")) - delta
            n.set_meta("ttl", left)
            old = left <= 0.0
        if d < reach or d > 180.0 or old:
            items.remove_at(i)
            n.queue_free()
        else:
            n.rotation.y = spin * 1.6
    wait -= delta
    if wait <= 0.0 and items.size() < COUNT + WATERS:
        wait = 0.6
        _spawn(me)


func _take(amount: int, title: String) -> void:
    if amount < 0:     # gira hua hathiyar (amount -1); naam meta mein
        return
    if amount == 0:    # pani: sehat +10, aur khali botal bakery mein wapas ho sakti hai
        main_node.set("health", minf(float(main_node.get("health")) + 10.0, 100.0))
        var bakery = main_node.get("bakery")
        if bakery:
            bakery.set("bottles", int(bakery.get("bottles")) + 1)
        var toast = main_node.get("survival")
        if toast:
            toast.call("_show_toast", "%s  Health +10" % title)
        return
    var economy = main_node.get("economy")
    if economy:
        economy.call("add_money", amount)
    var survival = main_node.get("survival")
    if survival:
        survival.call("_show_toast", "%s  +Rs %d" % [title, amount])


# ------------------------------------------------------------ marne walon ka saaman
# police/dushman/daku/aam aadmi mare to us ka paisa, sona aur hathiyar sadak par

func drop_enemy(e: Node) -> void:
    var at: Vector3 = (e as Node3D).global_position
    var daku: bool = e.get_script().resource_path == "res://daku.gd"
    var police: bool = str(e.get("uniform")) == "police"
    if daku:
        var boss: bool = int(e.get("look")) == 0
        _drop_cash(at, GOLD, 25000 if boss else 5000)
        _drop_arm(at, "rifle:%d" % (3 if boss else 2))
        return
    if rng.randf() < 0.1:
        _drop_cash(at, GOLD, 15000)
    else:
        _drop_cash(at, CASH, rng.randi_range(5, 20) * 100 if police else rng.randi_range(3, 15) * 100)
    if e.get("axe_man"):
        var rig = e.get("rig")
        if rig:
            _drop_arm(at, "axe:%d" % int(rig.get("axe_kind")))
    else:
        _drop_arm(at, "rifle:1")


func drop_ped(p: Node) -> void:
    var at: Vector3 = (p as Node3D).global_position
    var roll := rng.randf()
    if roll < 0.05:
        _drop_cash(at, GOLD, 5000)
    elif roll < 0.75:
        _drop_cash(at, CASH, rng.randi_range(1, 9) * 100)
    var gear := str(p.get("gear"))
    if gear == "lathi":
        _drop_cash(at + Vector3(0.0, 0.0, 0.7), CASH, 100)
    elif gear != "":
        _drop_arm(at, gear)


func _put(n: Node3D, at: Vector3, amount: int, title: String) -> void:
    n.set_meta("amount", amount)
    n.set_meta("title", title)
    n.set_meta("ttl", 10.0)      # marne wale ka saaman 10 second baad saaf
    holder.add_child(n)
    n.global_position = Vector3(at.x, at.y + 0.3, at.z)
    items.append(n)


func _drop_cash(at: Vector3, kind: Array, amount: int) -> void:
    if holder == null or not holder.is_inside_tree():
        return
    var entry := kind.duplicate()
    entry[0] = amount
    var n := _item(entry)
    if n:
        _put(n, at + Vector3(-0.6, 0.0, 0.0), amount, str(entry[4]))


func _arm_name(arm: String) -> String:
    var i := int(arm.get_slice(":", 1))
    if arm.begins_with("axe:"):
        return str(AxeKit.KINDS[i]["name"])
    return str(Showroom.WEAPONS[i]["name"])


func _drop_arm(at: Vector3, arm: String) -> void:
    if holder == null or not holder.is_inside_tree():
        return
    var model: Node3D = null
    if arm.begins_with("axe:"):
        model = AxeKit.make(int(arm.get_slice(":", 1)), 90.0)
    elif ResourceLoader.exists("res://assets/models/rifle.glb"):
        model = (load("res://assets/models/rifle.glb") as PackedScene).instantiate() as Node3D
        model.scale = Vector3.ONE * 0.85
    if model == null:
        return
    var n := Node3D.new()
    n.add_child(model)
    var ring := MeshInstance3D.new()
    ring.mesh = _disc()
    ring.position.y = -0.2
    n.add_child(ring)
    var tag := Label3D.new()
    tag.text = _arm_name(arm)
    tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    tag.font_size = 40
    tag.pixel_size = 0.005
    tag.outline_size = 12
    tag.modulate = Color(0.6, 0.9, 1.0)
    tag.position.y = 0.9
    tag.visibility_range_end = 30.0
    n.add_child(tag)
    n.set_meta("arm", arm)
    _put(n, at + Vector3(0.6, 0.0, 0.0), -1, _arm_name(arm))


# naya hathiyar account mein; pehle se ho to us ke badle paisa (daam ka 10va hissa)
func _take_arm(arm: String, title: String) -> void:
    var eco = main_node.get("economy")
    if eco == null:
        return
    var i := int(arm.get_slice(":", 1))
    var price := 0
    var have := false
    if arm.begins_with("axe:"):
        price = int(AxeKit.KINDS[i]["price"])
        have = price == 0 or bool(eco.call("has_arm", "axe%d" % i))
    else:
        price = int(Showroom.WEAPONS[i]["price"])
        have = (eco.get("weapons_owned") as Array).has(i)
    var msg := "%s added to your weapons" % title
    if have:
        var cash := maxi(int(price / 25.0), 100)
        eco.call("add_money", cash)
        msg = "%s sold  +Rs %d" % [title, cash]
    else:
        if arm.begins_with("axe:"):
            eco.call("add_arm", "axe%d" % i)
        else:
            (eco.get("weapons_owned") as Array).append(i)
            eco.call("save_game")
    var survival = main_node.get("survival")
    if survival:
        survival.call("_show_toast", msg)
