extends CanvasLayer

# SHOWROOM: plaza mein spawn ke saamne. Yahan se gaari, bodyguard aur hathiyar khareed sakte hain.
# Koi SHOWROOM button nahi: andar rakhi cheez ke paas jao, naam, daam aur Khareedein khud aata hai.
# Khareedi hui gaariyan plaza ke dono kinaron par khadi hoti hain (aglay game mein bhi milti hain).

const GuardScript := preload("res://guard.gd")
const Roads := preload("res://roads.gd")
const SHOP_POS := Vector3(0.0, 0.0, 22.5)
const NEAR := 15.0
# plaza wala aur 4 naye showroom (city.gd in blocks ko khali rakhta hai)
const SHOPS := [SHOP_POS, Vector3(-130.0, 0.0, 22.5), Vector3(0.0, 0.0, 152.5), Vector3(0.0, 0.0, -107.5), Vector3(130.0, 0.0, 152.5)]
var at := SHOP_POS          # jis showroom ke paas hain
const MAX_GARAGE := 6
const MAX_GUARDS := 3

const VEHICLES := [
    {"key": "bike_scooter", "name": "Scooter", "price": 3000},
    {"key": "bike_cafe", "name": "Cafe Racer", "price": 6000},
    {"key": "bike_street", "name": "Street", "price": 7000},
    {"key": "bike_enduro", "name": "Enduro", "price": 8000},
    {"key": "bike_chopper", "name": "Chopper", "price": 11000},
    {"key": "bike_cruiser", "name": "Cruiser", "price": 12000},
    {"key": "bike_sport", "name": "Sport", "price": 16000},
    {"key": "bike_touring", "name": "Touring", "price": 18000},
    {"key": "bike_race", "name": "Race Sport", "price": 24000},
    {"key": "bike_canopy", "name": "Future Canopy", "price": 40000},
    {"key": "dog_trike", "name": "Dog Carrier Trike", "price": 5000},
    {"key": "rickshaw", "name": "Rickshaw", "price": 5000},
    {"key": "car", "name": "Car (Mehran)", "price": 10000},
    {"key": "truck", "name": "Truck", "price": 24000},
    {"key": "humvee", "name": "Humvee", "price": 30000},
    {"key": "supercar", "name": "Supercar (vinish.dev, CC BY 4.0)", "price": 100000},
]
const AxeKit := preload("res://axe_kit.gd")
const SoldierRig := preload("res://soldier_rig.gd")
const ROCKET_PRICE := 80000
const GUARD_PRICES := [8000, 12000, 18000]
const WEAPONS := [
    {"name": "Rifle (starter)", "damage": 20.0, "rate": 0.12, "mag": 30, "price": 0},
    {"name": "Assault Rifle", "damage": 28.0, "rate": 0.10, "mag": 40, "price": 12000},
    {"name": "Machine Gun", "damage": 30.0, "rate": 0.07, "mag": 90, "price": 28000},
    {"name": "Heavy Rifle", "damage": 55.0, "rate": 0.14, "mag": 30, "price": 50000},
]

var main_node: Node
var city: Node3D
var holder: Node3D
var guard_holder: Node3D
# andar ke chaar stand: kism, naam, aur showroom ke beech se jagah
const STANDS := [
    ["gaari", "GAARIYAN", Vector3(-6.0, 0.0, 1.0)],
    ["kapre", "HELMET / WARDI", Vector3(-2.0, 0.0, -0.5)],
    ["hathiyar", "HATHIYAR", Vector3(2.0, 0.0, -0.5)],
    ["guard", "BODYGUARD", Vector3(6.0, 0.0, 1.0)],
]
const REACH := 2.1

var card: PanelContainer
var name_label: Label
var money_label: Label
var status_label: Label
var buy_btn: Button
var stand := -1                  # jis stand ke paas hain (-1 = koi nahi)
var pick := [0, 0, 0, 0]         # har stand par kaun si cheez
var shows: Node3D                # sirf qareeb wale showroom ke models (phone halka rahe)
var shows_at := Vector3.INF
var tick := 0.0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    layer = 13
    main_node = get_parent()
    _build_ui()


func _eco() -> Node:
    return main_node.get("economy") as Node


func _toast(msg: String) -> void:
    var sv = main_node.get("survival")
    if sv:
        sv.call("_show_toast", msg)


# ------------------------------------------------------------ 3D showroom

func respawn(city_node: Node3D, _lines: Array) -> void:
    city = city_node
    if holder and is_instance_valid(holder):
        if holder.get_parent():
            holder.get_parent().remove_child(holder)
        holder.queue_free()
    holder = Node3D.new()
    shows = null
    shows_at = Vector3.INF
    stand = -1
    for p in SHOPS:
        _build_showroom(p)
    main_node.add_child.call_deferred(holder)
    _spawn_garage()
    _sync_guards()
    apply_weapon()


func _mat(color: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = 1.0
    return m


func _box(pos: Vector3, size: Vector3, color: Color, solid: bool = true) -> void:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    bm.material = _mat(color)
    mi.mesh = bm
    if solid:
        var body := StaticBody3D.new()
        body.position = pos
        body.add_child(mi)
        var cs := CollisionShape3D.new()
        var bs := BoxShape3D.new()
        bs.size = size
        cs.shape = bs
        body.add_child(cs)
        holder.add_child(body)
    else:
        mi.position = pos
        mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        holder.add_child(mi)


# Counter par teen helmet (sirf numaish)
func _show_helmets(c: Vector3) -> void:
    var files := ["motorcycle-helmet", "motocross-helmet", "combat-helmet"]
    for i in files.size():
        var path := "res://assets/models/%s.glb" % files[i]
        if not ResourceLoader.exists(path):
            continue
        var h := (load(path) as PackedScene).instantiate() as Node3D
        h.position = c + Vector3(-2.2 + 2.2 * i, 1.02, -1.8)
        h.scale = Vector3.ONE * 1.5
        holder.add_child(h)

    _display("fedora", c + Vector3(-1.1, 1.02, -1.8), 1.5)
    _display("beret", c + Vector3(1.1, 1.02, -1.8), 1.5)
    _display("soft-serve-machine", c + Vector3(-5.0, 0.09, -1.8), 1.0)

    var credit := Label3D.new()
    credit.text = "3D models: vinish.dev (CC BY 4.0)"
    credit.font_size = 40
    credit.pixel_size = 0.006
    credit.position = c + Vector3(0, 2.6, -3.25)
    holder.add_child(credit)


# peeche wali deewar par saare hathiyar
func _show_arms(c: Vector3) -> void:
    var xs := [-7.4, -5.9, 5.9, 7.4]
    for k in AxeKit.KINDS.size():
        var axe := AxeKit.make(k, 60.0)
        if axe == null:
            continue
        var s: float = AxeKit.KINDS[k]["scale"]
        var grip: Vector3 = AxeKit.KINDS[k]["grip"]
        var b := Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)     # dasta seedha khara
        axe.transform = Transform3D(b.scaled(Vector3.ONE * s), c + Vector3(float(xs[k]), 1.9 + grip.x * s, -3.2))
        holder.add_child(axe)
    for item in [["rifle", -3.4, 1.0], ["rocket_launcher", 3.4, 1.0]]:
        var path := "res://assets/models/%s.glb" % str(item[0])
        if not ResourceLoader.exists(path):
            continue
        var n := (load(path) as PackedScene).instantiate() as Node3D
        n.position = c + Vector3(float(item[1]), 1.9, -3.1)
        n.rotation.y = PI / 2.0
        n.scale = Vector3.ONE * float(item[2])
        holder.add_child(n)


func _display(file: String, pos: Vector3, size: float) -> void:
    var path := "res://assets/models/%s.glb" % file
    if not ResourceLoader.exists(path):
        return
    var n := (load(path) as PackedScene).instantiate() as Node3D
    n.position = pos
    n.scale = Vector3.ONE * size
    holder.add_child(n)


func _build_showroom(c: Vector3 = SHOP_POS) -> void:
    var wall := Color(0.9, 0.88, 0.8)
    _box(c + Vector3(0, 2.0, -3.5), Vector3(18, 4, 0.4), wall)
    _box(c + Vector3(-9.0, 2.0, 0), Vector3(0.4, 4, 7), wall)
    _box(c + Vector3(9.0, 2.0, 0), Vector3(0.4, 4, 7), wall)
    _box(c + Vector3(0, 4.2, 0), Vector3(19, 0.4, 8.4), Color(0.25, 0.25, 0.28))
    _box(c + Vector3(0, 3.5, 3.5), Vector3(18, 1.0, 0.4), Color(0.05, 0.3, 0.15))
    _box(c + Vector3(0, 0.12, 0), Vector3(17, 0.03, 6.4), Color(0.45, 0.08, 0.08), false)
    _box(c + Vector3(0, 0.5, -1.8), Vector3(7, 1.0, 1.0), Color(0.35, 0.22, 0.12))

    _show_helmets(c)
    _show_arms(c)

    var sign_label := Label3D.new()
    sign_label.text = "SHOWROOM"
    sign_label.font_size = 110
    sign_label.pixel_size = 0.008
    sign_label.outline_size = 14
    sign_label.modulate = Color(1.0, 0.95, 0.6)
    sign_label.position = c + Vector3(0, 3.5, 3.75)
    holder.add_child(sign_label)

    for st in STANDS:
        var off: Vector3 = st[2]
        _box(c + off + Vector3(0, 0.15, 0), Vector3(2.2, 0.03, 1.4), Color(0.1, 0.35, 0.6), false)
        var tag := Label3D.new()
        tag.text = str(st[1])
        tag.font_size = 56
        tag.pixel_size = 0.006
        tag.outline_size = 12
        tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        tag.position = c + off + Vector3(0, 2.5, -0.6)
        holder.add_child(tag)

    var lamp := OmniLight3D.new()
    lamp.position = c + Vector3(0, 3.0, 0)
    lamp.omni_range = 14.0
    lamp.light_energy = 1.6
    holder.add_child(lamp)


# ------------------------------------------------------------ gaariyan

func _slots() -> Array:
    var out: Array = []
    for x in [-21.0, 21.0]:
        for z in [16.0, 8.0, 0.0, -8.0, -16.0]:
            out.append(Vector3(x, 0.1, z) + at - SHOP_POS)
    return out


func _free_slot() -> Variant:
    for s in _slots():
        var p: Vector3 = s
        var ok := true
        for n in get_tree().get_nodes_in_group("vehicles"):
            var v := n as Node3D
            if v and Vector2(v.global_position.x + Roads.offset().x - p.x, v.global_position.z + Roads.offset().z - p.z).length() < 6.0:
                ok = false
                break
        if ok:
            return p
    return null


func _spawn_vehicle(key: String, pos: Vector3) -> bool:
    if city == null or not is_instance_valid(city):
        return false
    var rot := 0.0
    match key:
        "bike", "bike_scooter", "bike_cafe", "bike_street", "bike_enduro", "bike_chopper", "bike_cruiser", "bike_sport", "bike_touring", "bike_race", "bike_canopy":
            city.call("_make_bike", pos, rot, "" if key == "bike" else key)
        "rickshaw":
            city.call("_make_rickshaw", pos, rot)
        "truck", "humvee", "supercar", "dog_trike":
            if not bool(city.call("_make_model_vehicle", key, pos, rot)):
                city.call("_make_car", pos, rot)
        _:
            city.call("_make_car", pos, rot)
    return true


func _spawn_garage() -> void:
    var eco := _eco()
    if eco == null:
        return
    var g: Array = eco.get("garage")
    for k in g:
        var slot = _free_slot()
        if slot == null:
            break
        _spawn_vehicle(str(k), slot as Vector3)


func _buy_vehicle(i: int) -> void:
    var eco := _eco()
    var it: Dictionary = VEHICLES[i]
    var g: Array = eco.get("garage")
    if g.size() >= MAX_GARAGE:
        status_label.text = "Garage full (max %d)" % MAX_GARAGE
        return
    var slot = _free_slot()
    if slot == null:
        status_label.text = "No free parking space at the plaza"
        return
    if not bool(eco.call("spend", int(it["price"]))):
        status_label.text = "Not enough money"
        return
    g.append(str(it["key"]))
    eco.call("save_game")
    _spawn_vehicle(str(it["key"]), slot as Vector3)
    status_label.text = "%s is parked at the plaza edge. Walk to it and press ENTER" % str(it["name"])
    _refresh()


# ------------------------------------------------------------ bodyguards

func _sync_guards() -> void:
    if guard_holder and is_instance_valid(guard_holder):
        if guard_holder.get_parent():
            guard_holder.get_parent().remove_child(guard_holder)
        guard_holder.queue_free()
    guard_holder = Node3D.new()
    var eco := _eco()
    var n := 0
    if eco:
        n = int(eco.get("guards"))
    var player := main_node.get("player") as Node3D
    var origin := player.global_position if player else Vector3.ZERO
    for i in n:
        _add_guard(i, origin)
    main_node.add_child.call_deferred(guard_holder)


func _add_guard(i: int, origin: Vector3) -> void:
    var g := GuardScript.new()
    g.set("main_node", main_node)
    g.set("slot", i)
    g.position = origin - guard_holder.position + Vector3(2.0 + float(i), 0.3, 2.0)
    guard_holder.add_child(g)


func _buy_guard() -> void:
    var eco := _eco()
    var n: int = int(eco.get("guards"))
    if n >= MAX_GUARDS:
        status_label.text = "You already have %d guards" % MAX_GUARDS
        return
    if not bool(eco.call("spend", int(GUARD_PRICES[n]))):
        status_label.text = "Not enough money"
        return
    eco.set("guards", n + 1)
    eco.call("save_game")
    var player := main_node.get("player") as Node3D
    var origin := player.global_position if player else Vector3.ZERO
    if guard_holder == null or not is_instance_valid(guard_holder):
        _sync_guards()
    else:
        _add_guard(n, origin)
    status_label.text = "Guard hired. He follows you and shoots nearby enemies"
    _refresh()


# ------------------------------------------------------------ hathiyar

func apply_weapon() -> void:
    var eco := _eco()
    var c = main_node.get("combat")
    if eco == null or c == null:
        return
    var w: Dictionary = WEAPONS[clampi(int(eco.get("weapon")), 0, WEAPONS.size() - 1)]
    c.call("set_weapon", float(w["damage"]), float(w["rate"]), int(w["mag"]))


func _buy_weapon(i: int) -> void:
    var eco := _eco()
    var owned: Array = eco.get("weapons_owned")
    var w: Dictionary = WEAPONS[i]
    if owned.has(i):
        _hands_to_rifle()
        eco.set("weapon", i)
        eco.call("save_game")
        apply_weapon()
        status_label.text = "%s equipped" % str(w["name"])
        _refresh()
        return
    if not bool(eco.call("spend", int(w["price"]))):
        status_label.text = "Not enough money"
        return
    owned.append(i)
    _hands_to_rifle()
    eco.set("weapon", i)
    eco.call("save_game")
    apply_weapon()
    status_label.text = "%s bought and equipped" % str(w["name"])
    _refresh()


# kulhari/rocket haath se hata kar bandook nikalo
func _hands_to_rifle() -> void:
    var axe := get_tree().get_first_node_in_group("axe")
    if axe:
        axe.call("off")
    var rocket := get_tree().get_first_node_in_group("rocket")
    if rocket and rocket.get("on"):
        rocket.call("toggle")
    var gun := get_tree().get_first_node_in_group("gun")
    if gun and gun.get("holstered"):
        gun.call("_on_holster")


# kulhari, hathora aur rocket launcher: khareedo ya haath mein lo
func _buy_arm(key: String, price: int, title: String) -> void:
    var eco := _eco()
    var bought := false
    if price > 0 and not bool(eco.call("has_arm", key)):
        if not bool(eco.call("spend", price)):
            status_label.text = "Not enough money"
            return
        eco.call("add_arm", key)
        bought = true
    if key == "rocket":
        var rocket := get_tree().get_first_node_in_group("rocket")
        if rocket and not rocket.get("on"):
            var axe := get_tree().get_first_node_in_group("axe")
            if axe:
                axe.call("off")
            rocket.call("toggle")
    else:
        var axe := get_tree().get_first_node_in_group("axe")
        if axe:
            axe.call("equip", int(key.trim_prefix("axe")))
    status_label.text = "%s %s" % [title, "bought and equipped" if bought else "equipped"]
    _refresh()


# ------------------------------------------------------------ cheezen

func _shauq() -> Node:
    for c in main_node.get_children():
        var sc: Script = c.get_script()
        if sc and sc.resource_path == "res://shauq.gd":
            return c
    return null


# har item: name, price, label (button), on (button chalu?), baqi buy/preview ke liye
func _items(kind: String) -> Array:
    var out: Array = []
    var eco := _eco()
    if eco == null:
        return out
    var money: int = int(eco.get("money"))
    match kind:
        "gaari":
            var g: Array = eco.get("garage")
            var full := g.size() >= MAX_GARAGE
            for i in VEHICLES.size():
                var price: int = VEHICLES[i]["price"]
                out.append({"name": str(VEHICLES[i]["name"]), "price": price, "label": "Garage full" if full else "Khareedein",
                    "on": not full and money >= price, "i": i, "key": str(VEHICLES[i]["key"])})
        "guard":
            var n: int = int(eco.get("guards"))
            if n >= MAX_GUARDS:
                out.append({"name": "Saare guard saath hain", "price": 0, "label": "Poore", "on": false})
            else:
                var price: int = GUARD_PRICES[n]
                out.append({"name": "Bodyguard #%d" % (n + 1), "price": price, "label": "Khareedein", "on": money >= price})
        "hathiyar":
            var owned: Array = eco.get("weapons_owned")
            var cur: int = int(eco.get("weapon"))
            var axe := get_tree().get_first_node_in_group("axe")
            var rocket := get_tree().get_first_node_in_group("rocket")
            var axe_on: bool = axe != null and bool(axe.get("on"))
            var rocket_on: bool = rocket != null and bool(rocket.get("on"))
            for i in WEAPONS.size():
                out.append(_arm_item(str(WEAPONS[i]["name"]), int(WEAPONS[i]["price"]), owned.has(i),
                    i == cur and not axe_on and not rocket_on, money, {"gun": i}))
            for k in AxeKit.KINDS.size():
                var spec: Dictionary = AxeKit.KINDS[k]
                var key := "axe%d" % k
                out.append(_arm_item(str(spec["name"]), int(spec["price"]), int(spec["price"]) == 0 or bool(eco.call("has_arm", key)),
                    axe_on and int(axe.get("kind")) == k, money, {"arm": key, "axe": k}))
            out.append(_arm_item("Rocket Launcher", ROCKET_PRICE, bool(eco.call("has_arm", "rocket")), rocket_on, money, {"arm": "rocket"}))
        "kapre":
            var shop := _shauq()
            if shop == null:
                return out
            var has: Array = shop.get("owned")
            var info: Dictionary = shop.get_script().get_script_constant_map()
            out.append(_wear_item("Racing Wardi", int(info["SUIT_PRICE"]), has.has("racer-suit"), has.has("suit-on"), money, {}))
            for g in info["GEAR"]:
                out.append(_wear_item(str(g[1]), int(g[2]), has.has(g[0]), shop.get("wear") == g[0], money, {"gear": g}))
    return out


func _arm_item(title: String, price: int, owned: bool, in_hand: bool, money: int, extra: Dictionary) -> Dictionary:
    var label := "Haath mein hai" if in_hand else ("Haath mein lein" if owned else "Khareedein")
    extra.merge({"name": title, "price": 0 if owned else price, "label": label, "on": not in_hand and (owned or money >= price), "cost": price})
    return extra


func _wear_item(title: String, price: int, owned: bool, wearing: bool, money: int, extra: Dictionary) -> Dictionary:
    var label := "Utaarein" if wearing else ("Pehnein" if owned else "Khareedein")
    extra.merge({"name": title, "price": 0 if owned else price, "label": label, "on": owned or money >= price})
    return extra


func _current(s: int) -> Dictionary:
    var list := _items(str(STANDS[s][0]))
    if list.is_empty():
        return {}
    pick[s] = posmod(int(pick[s]), list.size())
    return list[pick[s]]


func _buy() -> void:
    if stand < 0:
        return
    var it := _current(stand)
    if it.is_empty():
        return
    status_label.text = ""
    match str(STANDS[stand][0]):
        "gaari":
            _buy_vehicle(int(it["i"]))
        "guard":
            _buy_guard()
        "hathiyar":
            if it.has("gun"):
                _buy_weapon(int(it["gun"]))
            else:
                _buy_arm(str(it["arm"]), int(it["cost"]), str(it["name"]))
        "kapre":
            var shop := _shauq()
            if it.has("gear"):
                shop.call("_pick", it["gear"])
            else:
                shop.call("pick_suit")
    _refresh()
    _preview(stand)


func _step(d: int) -> void:
    if stand < 0:
        return
    pick[stand] = int(pick[stand]) + d
    status_label.text = ""
    _refresh()
    _preview(stand)


# ------------------------------------------------------------ stand par model

# sab meshon ka dabba, node ke apne hisaab se
func _bounds(n: Node, xf: Transform3D, acc: Array) -> void:
    if n is Node3D:
        xf = xf * (n as Node3D).transform
    if n is MeshInstance3D and (n as MeshInstance3D).mesh:
        var box: AABB = xf * (n as MeshInstance3D).get_aabb()
        acc[0] = box if acc[0] == null else (acc[0] as AABB).merge(box)
    for c in n.get_children():
        _bounds(c, xf, acc)


# model ko size meter tak chhota/bara karke pos par rakho
func _fit(model: Node3D, pos: Vector3, size: float) -> Node3D:
    var wrap := Node3D.new()
    wrap.add_child(model)
    var acc: Array = [null]
    _bounds(model, Transform3D.IDENTITY, acc)
    if acc[0] != null:
        var box: AABB = acc[0]
        var k := size / maxf(box.get_longest_axis_size(), 0.01)
        var mid := box.get_center()
        wrap.scale = Vector3.ONE * k
        wrap.position = pos - Vector3(mid.x, box.position.y, mid.z) * k
    else:
        wrap.position = pos
    return wrap


func _load_model(path: String) -> Node3D:
    if path == "" or not ResourceLoader.exists(path):
        return null
    return (load(path) as PackedScene).instantiate() as Node3D


func _preview(s: int) -> void:
    if shows == null or not is_instance_valid(shows):
        return
    var tag := "s%d" % s
    var old := shows.get_node_or_null(tag)
    if old:
        shows.remove_child(old)
        old.queue_free()
    var it := _current(s)
    if it.is_empty():
        return
    var off: Vector3 = STANDS[s][2]
    var c: Vector3 = shows_at + off
    var n: Node3D = null
    match str(STANDS[s][0]):
        "gaari":
            var models: Dictionary = {}
            if city and is_instance_valid(city):
                models = city.get_script().get_script_constant_map().get("VEHICLE_MODELS", {})
            var key := str(it.get("key", ""))
            if models.has(key):
                var m := _load_model(str(models[key]["path"]))
                if m:
                    n = _fit(m, c + Vector3(0, 0.2, -0.9), 2.4)
        "guard":
            var rig := SoldierRig.new()
            if rig.call("setup", "fauji"):
                n = Node3D.new()
                n.add_child(rig)
                n.position = c + Vector3(0, 0.1, -0.9)
            else:
                rig.free()
        "hathiyar":
            var m: Node3D = null
            if it.has("axe"):
                m = AxeKit.make(int(it["axe"]), 60.0)
            else:
                m = _load_model("res://assets/models/%s.glb" % ("rocket_launcher" if str(it.get("arm", "")) == "rocket" else "rifle"))
            if m:
                n = _fit(m, Vector3(c.x, 1.5, shows_at.z - 1.8), 1.3)
        "kapre":
            if it.has("gear"):
                var m := _load_model("res://assets/models/%s.glb" % str(it["gear"][0]))
                if m:
                    n = _fit(m, Vector3(c.x, 1.5, shows_at.z - 1.8), 0.7)
    if n:
        n.name = tag
        shows.add_child(n)


func _show_items() -> void:
    if holder == null or not is_instance_valid(holder):
        return
    if shows and is_instance_valid(shows) and shows_at == at:
        return
    if shows and is_instance_valid(shows):
        shows.queue_free()
    shows = Node3D.new()
    shows_at = at
    holder.add_child(shows)
    for s in STANDS.size():
        _preview(s)


# ------------------------------------------------------------ UI

func _btn(text: String, size: Vector2, fs: int) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = size
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size", fs)
    return b


func _label(box: Node, fs: int) -> Label:
    var l := Label.new()
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.add_theme_font_size_override("font_size", fs)
    box.add_child(l)
    return l


func _build_ui() -> void:
    card = PanelContainer.new()
    card.visible = false
    add_child(card)
    card.anchor_left = 0.5
    card.anchor_right = 0.5
    card.anchor_top = 1.0
    card.anchor_bottom = 1.0
    card.offset_left = -330.0
    card.offset_right = 330.0
    card.offset_top = -30.0
    card.offset_bottom = -30.0
    card.grow_vertical = Control.GROW_DIRECTION_BEGIN
    var box := VBoxContainer.new()
    card.add_child(box)
    name_label = _label(box, 34)
    money_label = _label(box, 26)
    money_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
    var line := HBoxContainer.new()
    line.add_theme_constant_override("separation", 10)
    box.add_child(line)
    var prev := _btn("<", Vector2(110, 84), 40)
    prev.pressed.connect(_step.bind(-1))
    line.add_child(prev)
    buy_btn = _btn("Khareedein", Vector2(0, 84), 34)
    buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    buy_btn.pressed.connect(_buy)
    line.add_child(buy_btn)
    var next := _btn(">", Vector2(110, 84), 40)
    next.pressed.connect(_step.bind(1))
    line.add_child(next)
    status_label = _label(box, 24)


func _refresh() -> void:
    var eco := _eco()
    if eco == null or stand < 0:
        return
    var it := _current(stand)
    if it.is_empty():
        return
    var price: int = it["price"]
    name_label.text = str(it["name"]) + ("   Rs " + str(eco.call("fmt", price)) if price > 0 else "")
    money_label.text = "Aap ke paise: Rs " + str(eco.call("fmt", int(eco.get("money"))))
    buy_btn.text = str(it["label"])
    buy_btn.disabled = not bool(it["on"])


func _process(delta: float) -> void:
    var player := main_node.get("player") as Node3D
    if player == null or get_tree().paused or bool(main_node.get("driving")):
        card.visible = false
        stand = -1
        return
    var here := player.global_position + Roads.offset()
    for p in SHOPS:
        if Vector2(here.x - p.x, here.z - p.z).length() < Vector2(here.x - at.x, here.z - at.z).length():
            at = p
    var found := -1
    var best := REACH
    if Vector2(here.x - at.x, here.z - at.z).length() < NEAR:
        _show_items()
        for s in STANDS.size():
            var spot: Vector3 = at + (STANDS[s][2] as Vector3)
            var d := Vector2(here.x - spot.x, here.z - spot.z).length()
            if d < best:
                best = d
                found = s
    tick += delta
    if found != stand:
        stand = found
        status_label.text = ""
        _refresh()
    elif tick > 0.4:
        tick = 0.0
        _refresh()
    card.visible = stand >= 0
