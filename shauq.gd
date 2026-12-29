extends CanvasLayer

# Showroom mein: ice cream machine aur counter wali topiyan

const Roads := preload("res://roads.gd")
const Showroom := preload("res://showroom.gd")
const SAVE := "user://topi.json"
const ICE_PRICE := 200
const ICE_HEALTH := 25.0
# file, naam, daam, chaurai, sar ki haddi se unchai, helmet hai?
const GEAR := [
    ["motorcycle-helmet", "Motorcycle Helmet", 1600, 0.30, 0.10, true],
    ["motocross-helmet", "Motocross Helmet", 2000, 0.30, 0.10, true],
    ["combat-helmet", "Army Helmet", 3000, 0.29, 0.13, true],
    ["fedora", "Fedora", 1000, 0.34, 0.16, false],
    ["beret", "Beret", 800, 0.28, 0.16, false],
]

# motorcycle helmet ki jagah (sar ki haddi se: daayen, ooper, aage) aur aage se neeche jhukao
const MOTO_AT := Vector3(-0.004, 0.114, 0.072)
const MOTO_TILT := 16.0

var main_node: Node
var ice_btn: Button
var topi_btn: Button
var list: VBoxContainer
var owned: Array = []
var wear := ""
var worn: Node3D
var worn_info: Array = []


func _ready() -> void:
    main_node = get_parent()
    layer = 10
    process_priority = 60        # hero ki animation ke baad
    ice_btn = _button("ICE CREAM  Rs %d  (health +%d)" % [ICE_PRICE, int(ICE_HEALTH)], _eat, 290.0)
    topi_btn = _button("HATS / HELMETS", _open, 380.0)
    topi_btn.modulate.a = 0.0     # ab showroom ke andar hai
    topi_btn.disabled = true
    topi_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
    list = VBoxContainer.new()
    add_child(list)
    list.anchor_left = 0.5
    list.anchor_right = 0.5
    list.offset_left = -270.0
    list.offset_right = 270.0
    list.offset_top = 460.0
    list.visible = false
    if FileAccess.file_exists(SAVE):
        var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
        if data is Dictionary:
            for k in data.get("owned", []):
                owned.append(str(k))
            wear = str(data.get("wear", ""))


func _button(text: String, cb: Callable, top: float) -> Button:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size", 28)
    b.pressed.connect(cb)
    add_child(b)
    b.anchor_left = 0.5
    b.anchor_right = 0.5
    b.offset_left = -270.0
    b.offset_right = 270.0
    b.offset_top = top
    b.offset_bottom = top + 76.0
    b.visible = false
    return b


func _save() -> void:
    var f := FileAccess.open(SAVE, FileAccess.WRITE)
    if f:
        f.store_string(JSON.stringify({"owned": owned, "wear": wear}))
        f.close()


func _toast(text: String) -> void:
    var survival = main_node.get("survival")
    if survival:
        survival.call("_show_toast", text)


func _pay(price: int) -> bool:
    var eco = main_node.get("economy")
    if eco == null or not eco.call("spend", price):
        _toast("Not enough money: you need Rs %d" % price)
        return false
    return true


func _eat() -> void:
    if float(main_node.get("health")) >= 100.0:
        _toast("Health is already full")
        return
    if _pay(ICE_PRICE):
        main_node.set("health", minf(float(main_node.get("health")) + ICE_HEALTH, 100.0))
        _toast("Ice cream! Health +%d" % int(ICE_HEALTH))


func _open() -> void:
    list.visible = not list.visible
    if list.visible:
        _fill()


func _fill() -> void:
    for c in list.get_children():
        c.queue_free()
    for g in GEAR:
        var t: String = g[1]
        if wear == g[0]:
            t += "  (wearing: take off)"
        elif owned.has(g[0]):
            t += "  (wear)"
        else:
            t += "  Rs %d" % g[2]
        var b := Button.new()
        b.text = t
        b.focus_mode = Control.FOCUS_NONE
        b.custom_minimum_size = Vector2(0, 66)
        b.add_theme_font_size_override("font_size", 26)
        b.pressed.connect(_pick.bind(g))
        list.add_child(b)


func _pick(g: Array) -> void:
    var key: String = g[0]
    if wear == key:
        wear = ""
    else:
        if not owned.has(key):
            if not _pay(int(g[2])):
                return
            owned.append(key)
        wear = key
    _save()
    _fill()


# model ko sahi size aur beech mein laao
func _make(g: Array) -> Node3D:
    var path := "res://assets/models/%s.glb" % g[0]
    if not ResourceLoader.exists(path):
        return null
    var holder := Node3D.new()
    var model := (load(path) as PackedScene).instantiate() as Node3D
    holder.add_child(model)
    add_child(holder)
    var box := AABB()
    var first := true
    for m in model.find_children("*", "MeshInstance3D", true, false):
        var mi := m as MeshInstance3D
        var one: AABB = mi.global_transform * mi.get_aabb()
        box = one if first else box.merge(one)
        first = false
    var k := float(g[3]) / maxf(box.size.x, 0.01)
    var mid := box.get_center()
    var y := mid.y if g[5] else box.position.y      # helmet: markaz, topi: neechla kinara
    model.scale = Vector3.ONE * k
    model.position = -Vector3(mid.x, y, mid.z) * k
    return holder


const SUIT_PRICE := 3000
const SUIT_CODE := """shader_type spatial;
uniform sampler2D tex;
void fragment() {
    vec3 c = texture(tex, UV).rgb;
    bool skin = c.r > c.g && c.g > c.b && c.r > 0.3 && (c.r - c.b) / c.r > 0.3;
    float l = dot(c, vec3(0.3, 0.59, 0.11));
    ALBEDO = pow(skin ? c : vec3(0.8, 0.06, 0.05) * (0.35 + l), vec3(2.2));
    ROUGHNESS = 0.6;
}
"""


# racing wardi: chehra aur haath waise hi, kapre laal
static func wear_suit(node: Node, on: bool) -> void:
    for m in node.find_children("*", "MeshInstance3D", true, false):
        var mi := m as MeshInstance3D
        var src := mi.mesh.surface_get_material(0) as BaseMaterial3D
        if not on:
            mi.material_override = null
        elif src and src.albedo_texture:
            var shader := Shader.new()
            shader.code = SUIT_CODE
            var mat := ShaderMaterial.new()
            mat.shader = shader
            mat.set_shader_parameter("tex", src.albedo_texture)
            mi.material_override = mat


func pick_suit() -> void:
    if not owned.has("racer-suit"):
        if not _pay(SUIT_PRICE):
            return
        owned.append("racer-suit")
    if owned.has("suit-on"):
        owned.erase("suit-on")
    else:
        owned.append("suit-on")
    _save()


func _dress() -> void:
    var hero := main_node.get("avatar") as Node
    var suit := owned.has("suit-on")
    if hero and bool(hero.get_meta("suit", false)) != suit:
        hero.set_meta("suit", suit)
        wear_suit(hero, suit)
    var have: String = "" if worn_info.is_empty() else str(worn_info[0])
    if have != wear:
        if worn:
            worn.queue_free()
            worn = null
        worn_info = []
        for g in GEAR:
            if g[0] == wear:
                worn_info = g
                worn = _make(g)
    if worn == null:
        return
    var player := main_node.get("player") as Node3D
    var gun := get_tree().get_first_node_in_group("gun")
    var skel: Skeleton3D = gun.get("skel") if gun else null
    worn.visible = false
    if player == null or skel == null or not player.visible:
        return
    var bone := -1
    for i in skel.get_bone_count():
        var n := skel.get_bone_name(i).to_lower()
        if n.ends_with("head"):
            bone = i
            break
    if bone < 0:
        return
    var pose := skel.get_bone_global_pose(bone)
    if worn_info[0] == "motorcycle-helmet":
        # sar ke saath jhukta aur ghoomta hai
        var turn := pose.basis.orthonormalized() * skel.get_bone_global_rest(bone).basis.orthonormalized().inverse()
        var facing := skel.global_transform.basis.orthonormalized() * turn
        worn.global_position = skel.global_transform * (pose.origin + turn * MOTO_AT)
        worn.global_basis = facing * Basis(Vector3.RIGHT, deg_to_rad(MOTO_TILT))
    else:
        worn.global_position = skel.global_transform * pose.origin + Vector3(0, float(worn_info[4]), 0)
        worn.global_rotation = Vector3(0, player.global_rotation.y + PI, 0)
    worn.visible = true


func _process(_delta: float) -> void:
    var player := main_node.get("player") as Node3D
    if player == null:
        return
    _dress()
    var on_foot := not bool(main_node.get("driving")) and not get_tree().paused
    var here := player.global_position + Roads.offset()
    var counter: Vector3 = Showroom.SHOP_POS + Vector3(0, 0, -1.8)
    var machine: Vector3 = counter + Vector3(-5.0, 0, 0)
    var near_ice := on_foot and Vector2(here.x - machine.x, here.z - machine.z).length() < 2.8
    var near_counter := on_foot and Vector2(here.x - counter.x, here.z - counter.z).length() < 4.0
    ice_btn.visible = near_ice
    topi_btn.visible = near_counter
    if not near_counter:
        list.visible = false
