extends CanvasLayer

# Yaaron ka Dera: spawn ke shumal wali haveli. Yahan friends paise se khareeden,
# saath le jayen, aur FRIENDS button se hukm dein. Naqshe par "D" nishan.

const Friend := preload("res://friend.gd")
const Roads := preload("res://roads.gd")
const SAVE := "user://friends.json"
const MAX_TEAM := 3
const DERA := Vector3(0.0, 0.0, -65.0)   # Karachi, plaza se shumal wala block
# kamre (ghar ke model) aur dere mein un ki jagah; ROOM_FIT se bara ho to chhota
const ROOM_FIT := 12.5
const ROOMS := [
    ["formal-dining-room", Vector3(-18.5, 0.1, -6.0)],
    ["glass-garden-living-room", Vector3(18.5, 0.1, -6.0)],
    ["garden-conservatory-dining-room", Vector3(-18.5, 0.1, 6.75)],
    ["art-deco-bathroom", Vector3(18.5, 0.1, 6.75)],
    ["minimal-white-bathroom", Vector3(-18.5, 0.1, 19.5)],
]
# [shakal, naam, qeemat, dere mein jagah]
const ROSTER := [
    [0, "Sardar", 5000, Vector3(0.0, 0.1, -9.0)],
    [1, "Sher Khan", 2000, Vector3(-4.0, 0.1, -8.0)],
    [2, "Pehalwan", 2500, Vector3(4.0, 0.1, -8.0)],
    [3, "Bilal", 1500, Vector3(-8.0, 0.1, -6.0)],
    [4, "Naqabposh", 2000, Vector3(8.0, 0.1, -6.0)],
    [5, "Hamza", 2500, Vector3(-6.0, 0.1, -1.0)],
    [6, "Chacha", 3000, Vector3(6.0, 0.1, -1.0)],
]

var main_node: Node
var holder: Node3D
var friends: Array = []
var fighting := 0.0
var was_driving := false
var spawned := false
var near = null              # jis friend ke paas khare hain
var buy_btn: Button
var menu_btn: Button
var menu: VBoxContainer
var ui: Control
var map_node: Node
var hooked := false
var mats: Dictionary = {}


func _ready() -> void:
    layer = 9
    add_to_group("friends")
    main_node = get_parent()
    holder = Node3D.new()
    holder.position = -Roads.offset()
    main_node.add_child.call_deferred(holder)
    _build_ui()


# ------------------------------------------------------------ haveli
func _mat(c: Color) -> StandardMaterial3D:
    if not mats.has(c):
        var m := StandardMaterial3D.new()
        m.albedo_color = c
        m.roughness = 0.9
        mats[c] = m
    return mats[c]


func _box(at: Vector3, size: Vector3, color: Color, solid: bool = false) -> void:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    bm.material = _mat(color)
    mi.mesh = bm
    mi.visibility_range_end = 260.0
    mi.position = DERA + at
    holder.add_child(mi)
    if solid:
        var body := StaticBody3D.new()
        var cs := CollisionShape3D.new()
        var bs := BoxShape3D.new()
        bs.size = size
        cs.shape = bs
        body.add_child(cs)
        body.position = DERA + at
        holder.add_child(body)


func _build_dera() -> void:
    var wall := Color(0.86, 0.74, 0.55)
    var trim := Color(0.52, 0.2, 0.14)
    var dark := Color(0.14, 0.09, 0.06)
    var wood := Color(0.42, 0.27, 0.13)
    var green := Color(0.16, 0.42, 0.18)
    _box(Vector3(0, 0.09, 0), Vector3(52, 0.02, 52), Color(0.62, 0.34, 0.24), true)
    # char deewari, janoob mein darwaza
    _box(Vector3(0, 1.4, -26), Vector3(52, 2.7, 0.5), wall, true)
    for sx in [-26.0, 26.0]:
        _box(Vector3(sx, 1.4, 0), Vector3(0.5, 2.7, 52), wall, true)
        _box(Vector3(sx, 2.85, 0), Vector3(0.7, 0.2, 52), trim)
    for sx in [-15.45, 15.45]:
        _box(Vector3(sx, 1.4, 26), Vector3(21.1, 2.7, 0.5), wall, true)
        _box(Vector3(sx, 2.85, 26), Vector3(21.1, 0.2, 0.7), trim)
    for sx in [-4.9, 4.9]:
        _box(Vector3(sx, 2.3, 26), Vector3(1.0, 4.6, 1.0), trim, true)
    _box(Vector3(0, 4.9, 26), Vector3(11.4, 0.9, 1.0), trim)
    var sign_text := Label3D.new()
    sign_text.text = "YAARON KA DERA"
    sign_text.font_size = 96
    sign_text.pixel_size = 0.009
    sign_text.outline_size = 16
    sign_text.modulate = Color(1.0, 0.86, 0.35)
    sign_text.position = DERA + Vector3(0, 4.9, 26.55)
    holder.add_child(sign_text)
    # haveli aur baramda
    _box(Vector3(0, 3.1, -19), Vector3(32, 6.2, 7), wall, true)
    _box(Vector3(0, 6.45, -19), Vector3(32.6, 0.5, 7.6), trim)
    _box(Vector3(0, 3.35, -14.2), Vector3(32, 0.3, 2.8), trim)
    for i in 7:
        var x := -15.0 + i * 5.0
        _box(Vector3(x, 1.65, -13.0), Vector3(0.45, 3.1, 0.45), Color(0.95, 0.92, 0.84), true)
    for i in 6:
        var x := -12.5 + i * 5.0
        _box(Vector3(x, 1.35, -15.45), Vector3(1.8, 2.5, 0.1), dark)
        _box(Vector3(x, 4.8, -15.45), Vector3(1.6, 1.6, 0.1), green)
        _box(Vector3(x, 5.75, -15.45), Vector3(2.0, 0.2, 0.2), trim)
    # chaarpaiyan
    for p in [Vector3(-8, 0, 3), Vector3(-8, 0, 7), Vector3(8, 0, 3), Vector3(8, 0, 7)]:
        _box(p + Vector3(0, 0.55, 0), Vector3(2.4, 0.14, 1.3), wood, true)
        _box(p + Vector3(0, 0.64, 0), Vector3(2.1, 0.05, 1.05), Color(0.78, 0.66, 0.42))
        for c in [Vector3(-1.1, 0, -0.55), Vector3(1.1, 0, -0.55), Vector3(-1.1, 0, 0.55), Vector3(1.1, 0, 0.55)]:
            _box(p + c + Vector3(0, 0.3, 0), Vector3(0.12, 0.6, 0.12), wood)
    # hauz aur darakht
    _box(Vector3(0, 0.3, 11), Vector3(5, 0.45, 5), Color(0.92, 0.9, 0.85), true)
    _box(Vector3(0, 0.54, 11), Vector3(4.4, 0.06, 4.4), Color(0.2, 0.55, 0.85))
    _box(Vector3(0, 1.1, 11), Vector3(0.5, 1.1, 0.5), Color(0.92, 0.9, 0.85))
    for p in [Vector3(-22, 0, -21), Vector3(22, 0, -21), Vector3(22, 0, 20), Vector3(10, 0, 19)]:
        _box(p + Vector3(0, 1.3, 0), Vector3(0.45, 2.6, 0.45), wood, true)
        _box(p + Vector3(0, 3.3, 0), Vector3(3.2, 1.8, 3.2), green)
        _box(p + Vector3(0, 4.4, 0), Vector3(2.0, 0.9, 2.0), green)


func _bounds(n: Node, xf: Transform3D, out: Array) -> void:
    var n3 := n as Node3D
    if n3:
        xf = xf * n3.transform
    var mi := n as MeshInstance3D
    if mi and mi.mesh:
        var b: AABB = xf * mi.get_aabb()
        if out.is_empty():
            out.append(b)
        else:
            out[0] = (out[0] as AABB).merge(b)
    for ch in n.get_children():
        _bounds(ch, xf, out)


func _solid_meshes(n: Node) -> void:
    var kids := n.get_children()
    var mi := n as MeshInstance3D
    if mi:
        mi.visibility_range_end = 150.0
        mi.create_trimesh_collision()
    for ch in kids:
        _solid_meshes(ch)


func _build_rooms() -> void:
    for r in ROOMS:
        var path: String = "res://assets/models/%s.glb" % r[0]
        if not ResourceLoader.exists(path):
            continue
        var inst := (load(path) as PackedScene).instantiate() as Node3D
        var out: Array = []
        _bounds(inst, Transform3D.IDENTITY, out)
        var at: Vector3 = DERA + (r[1] as Vector3)
        if not out.is_empty():
            var box: AABB = out[0]
            var k := minf(1.0, ROOM_FIT / maxf(maxf(box.size.x, box.size.z), 0.1))
            var mid := box.get_center()
            inst.scale *= k
            at -= Vector3(mid.x * k, 0.0, mid.z * k)
        inst.position = at
        holder.add_child(inst)
        _solid_meshes(inst)


func _spawn() -> void:
    _build_dera()
    _build_rooms()
    for r in ROSTER:
        var f := Friend.new()
        f.look = r[0]
        f.title = r[1]
        f.price = r[2]
        f.home = DERA + (r[3] as Vector3)
        f.position = f.home
        f.boss = self
        holder.add_child(f)
        friends.append(f)
    _load()
    spawned = true


# ------------------------------------------------------------ buttons
func _button(text: String, size: Vector2) -> Button:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    b.custom_minimum_size = size
    b.add_theme_font_size_override("font_size", 30)
    var box := StyleBoxFlat.new()
    box.bg_color = Color(0.04, 0.06, 0.09, 0.6)
    box.border_color = Color(1.0, 0.85, 0.35, 0.8)
    box.set_border_width_all(3)
    box.set_corner_radius_all(int(size.y / 2.0))
    for st in ["normal", "hover", "pressed", "disabled"]:
        b.add_theme_stylebox_override(st, box)
    return b


func _build_ui() -> void:
    var root := Control.new()
    ui = root
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    buy_btn = _button("", Vector2(620, 90))
    root.add_child(buy_btn)
    buy_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    buy_btn.offset_left = -310.0
    buy_btn.offset_right = 310.0
    buy_btn.offset_top = -210.0
    buy_btn.offset_bottom = -120.0
    buy_btn.visible = false
    buy_btn.pressed.connect(_on_buy)

    menu_btn = _button("FRIENDS", Vector2(230, 66))
    root.add_child(menu_btn)
    menu_btn.position = Vector2(35, 525)
    menu_btn.visible = false
    menu_btn.pressed.connect(func(): menu.visible = not menu.visible)

    menu = VBoxContainer.new()
    menu.add_theme_constant_override("separation", 14)
    root.add_child(menu)
    menu.position = Vector2(380, 300)
    menu.visible = false
    for cmd in [["SAATH CHALO", "follow"], ["YAHIN RUKO", "stay"], ["HAMLA KARO", "attack"], ["DERE PAR JAO", "home"]]:
        var b := _button(cmd[0], Vector2(320, 76))
        menu.add_child(b)
        b.pressed.connect(_on_command.bind(cmd[1]))


func _team() -> Array:
    return friends.filter(func(f): return f.mode != "home")


func _toast(text: String) -> void:
    var survival = main_node.get("survival")
    if survival:
        survival.call("_show_toast", text)


func _on_buy() -> void:
    if near == null:
        return
    if not near.owned:
        var economy = main_node.get("economy")
        if economy == null or not economy.call("spend", near.price):
            _toast("Paise kam hain: Rs %d chahiye" % near.price)
            return
        near.owned = true
        near.refresh_tag()
        _toast("%s ab aap ka friend hai" % near.title)
    if _team().size() >= MAX_TEAM:
        _toast("Ek waqt mein 3 friends saath. Kisi ko dere bhejein.")
    else:
        _join(near)
    _save()


func _join(f: Node) -> void:
    var used: Array = _team().map(func(x): return x.slot)
    for s in MAX_TEAM:
        if not used.has(s):
            f.slot = s
            break
    f.mode = "follow"


func _on_command(cmd: String) -> void:
    menu.visible = false
    var team := _team()
    for f in team:
        f.mode = cmd
    var said := {"follow": "Saath chal rahe hain", "stay": "Yahin ruk gaye", "attack": "Hamla!", "home": "Dere wapas ja rahe hain"}
    if not team.is_empty():
        _toast(said[cmd])
    _save()


# ------------------------------------------------------------ har frame
func _process(delta: float) -> void:
    if not spawned:
        if holder.is_inside_tree():
            _spawn()
        return
    var combat = main_node.get("combat")
    if combat and int(combat.get("fire_touch")) != -1:
        fighting = 4.0
    else:
        fighting = maxf(fighting - delta, 0.0)

    var player := main_node.get("player") as Node3D
    if player == null:
        return
    var driving := bool(main_node.get("driving"))
    if driving != was_driving:
        was_driving = driving
        if driving:
            _board()
    if not driving:
        for f in friends:
            if f.riding:
                f.set_riding(false)
                var side := Basis(Vector3.UP, player.rotation.y) * Vector3(1.8 * (f.slot - 1), 0.2, 2.0)
                f.put_at(player.global_position + side)

    near = null
    if not driving:
        for f in friends:
            if f.mode == "home" and f.global_position.distance_to(player.global_position) < 2.8:
                if near == null or f.global_position.distance_to(player.global_position) < near.global_position.distance_to(player.global_position):
                    near = f
    buy_btn.visible = near != null
    if near != null:
        buy_btn.text = "SAATH LO:  %s" % near.title if near.owned else "KHAREEDEN:  %s  (Rs %d)" % [near.title, near.price]
    var any := not _team().is_empty()
    menu_btn.visible = any and not driving
    if any:
        menu_btn.text = "FRIENDS (%d)" % _team().size()
    if not any or driving:
        menu.visible = false
    _hook_map()
    # bada naqsha khula ho to friends ke button chhup jayen
    var full = map_node.get("full") if map_node else null
    ui.visible = full == null or not full.visible


# ------------------------------------------------------------ gaari mein
# jitni seatein, utne saathi baithe nazar aayen; baqi chhup kar saath chalte hain
func _seats(sz: Vector3) -> Array:
    if sz.x < 1.0:        # bike: peeche ek
        return [Vector3(0.0, 0.95, 0.65)]
    if sz.x < 1.5:        # rickshaw
        return [Vector3(-0.3, 0.95, 0.55), Vector3(0.3, 0.95, 0.55)]
    if sz.z > 6.0:        # truck
        return [Vector3(-0.95, 1.7, -2.6), Vector3(-0.6, 1.7, 0.5), Vector3(0.6, 1.7, 0.5)]
    if sz.y < 1.3:        # sports car: sirf saath wali seat
        return [Vector3(-0.36, 0.45, -0.05)]
    if sz.x > 2.3:        # humvee
        return [Vector3(-0.62, 1.1, -0.25), Vector3(-0.62, 1.1, 0.95), Vector3(0.62, 1.1, 0.95)]
    return [Vector3(-0.42, 0.72, -0.15), Vector3(-0.42, 0.72, 0.8), Vector3(0.42, 0.72, 0.8)]


func _board() -> void:
    var drive = main_node.get("drive")
    var car: Node3D = drive.get("car") if drive else null
    var seats: Array = _seats(car.get("size")) if car else []
    var n := 0
    for f in friends:
        if f.mode != "follow" and f.mode != "attack":
            continue
        if n < seats.size():
            f.set_riding(true, car, seats[n])
        else:
            f.set_riding(true)
        n += 1


# ------------------------------------------------------------ naqsha
func _hook_map() -> void:
    if hooked:
        return
    for c in main_node.get_children():
        var s: Script = c.get_script()
        if s and s.resource_path == "res://map.gd" and c.get("mini_view") != null and c.get("canvas") != null:
            var map: Node = c
            (map.get("mini_view") as Control).draw.connect(_draw_mini.bind(map))
            (map.get("canvas") as Control).draw.connect(_draw_full.bind(map))
            hooked = true
            map_node = map


func _draw_mini(map: Node) -> void:
    var me: Array = map.call("_me")
    if me.is_empty():
        return
    var view: Control = map.get("mini_view")
    var p: Vector2 = me[0]
    var mid := view.size / 2.0
    var yaw: float = main_node.get("cam_yaw")
    var turn := -Vector2(-sin(yaw), -cos(yaw)).angle() - PI / 2.0
    var z: float = map.get_script().get_script_constant_map().get("RADAR_ZOOM", 0.75)
    var off := Roads.offset()
    for f in _team():
        if not f.riding:
            var w := Vector2(f.global_position.x + off.x, f.global_position.z + off.z)
            view.draw_circle(mid + ((w - p).rotated(turn) * z).limit_length(mid.x - 20.0), 9.0, Color(0.2, 1.0, 0.4))
    var dera := Vector2(DERA.x, DERA.z)
    if p.distance_to(dera) < 1500.0:
        var at := mid + ((dera - p).rotated(turn) * z).limit_length(mid.x - 26.0)
        view.draw_circle(at, 17.0, Color(0.85, 0.45, 0.05))
        map.call("_label", view, at, "D", 24)


func _draw_full(map: Node) -> void:
    var zoom: float = map.get("zoom")
    if zoom <= 0.04:
        return
    var canvas: Control = map.get("canvas")
    var at: Vector2 = map.call("_to_screen", Vector2(DERA.x, DERA.z), map.get("view"), zoom, canvas.size)
    canvas.draw_circle(at, 22.0, Color(0.85, 0.45, 0.05))
    map.call("_label", canvas, at, "D", 26)
    map.call("_label", canvas, at + Vector2(0, -38), "YAARON KA DERA", 22)


# ------------------------------------------------------------ yaad rakhna
func _save() -> void:
    var data := {"owned": [], "team": []}
    for f in friends:
        if f.owned:
            data["owned"].append(f.look)
        if f.mode != "home":
            data["team"].append(f.look)
    var file := FileAccess.open(SAVE, FileAccess.WRITE)
    if file:
        file.store_string(JSON.stringify(data))


func _load() -> void:
    if not FileAccess.file_exists(SAVE):
        return
    var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
    if not (data is Dictionary):
        return
    var owned_ids: Array = data.get("owned", []).map(func(x): return int(x))
    var team_ids: Array = data.get("team", []).map(func(x): return int(x))
    for f in friends:
        f.owned = owned_ids.has(f.look)
        f.refresh_tag()
        if f.owned and team_ids.has(f.look) and _team().size() < MAX_TEAM:
            _join(f)
