extends Node3D

# Poora mulk. Zameen 200 m ke khano mein banti hai aur sirf aas paas wale khane
# zinda rehte hain. Shehar bhi qareeb aane par bante hain aur door jane par mit jate hain.

const Roads := preload("res://roads.gd")
const Cities := preload("res://cities.gd")
const Districts := preload("res://districts.gd")

const CELL := 200.0
const VIEW := 2
const SEA_Z := 6600.0
const MIN_X := -27000.0
const MAX_X := 30000.0
const MIN_Z := -56000.0
const REBASE_AT := 2100.0
const REBASE_STEP := 4000.0

var city_script: Script
var cfgs: Array = []
var cells: Dictionary = {}
var tick_t := 0.0
var region := -1
var place: Label

var road_mat: StandardMaterial3D
var water_mat: StandardMaterial3D
var stone_mat: StandardMaterial3D
var sign_mat: StandardMaterial3D
var meshes: Dictionary = {}


func _ready() -> void:
    Engine.set_meta("world_offset", Vector3.ZERO)
    cfgs = Cities.get_all()
    road_mat = _mat(Color(0.13, 0.13, 0.14))
    water_mat = _mat(Color(0.12, 0.34, 0.5))
    water_mat.roughness = 0.2
    stone_mat = _mat(Color(0.6, 0.57, 0.5))
    sign_mat = _mat(Color(0.05, 0.35, 0.18))
    meshes["rock"] = _ball(1.0, 1.3, _mat(Color(0.42, 0.34, 0.26)), 7, 4)
    meshes["bush"] = _ball(0.7, 1.0, _mat(Color(0.3, 0.38, 0.17)), 8, 4)
    meshes["dune"] = _ball(14.0, 7.0, _mat(Color(0.66, 0.56, 0.38)), 14, 6)
    meshes["crown"] = _ball(1.6, 3.2, _mat(Color(0.18, 0.4, 0.15)), 8, 5)
    meshes["trunk"] = _box_mesh(Vector3(0.3, 2.6, 0.3), _mat(Color(0.3, 0.2, 0.12)))
    meshes["crop"] = _box_mesh(Vector3(30.0, 0.5, 2.0), _mat(Color(0.45, 0.6, 0.2)))
    meshes["dash"] = _box_mesh(Vector3(0.18, 0.01, 4.0), _mat(Color(0.95, 0.85, 0.2)))
    var layer := CanvasLayer.new()
    layer.layer = 8
    add_child(layer)
    place = Label.new()
    place.add_theme_font_size_override("font_size", 40)
    place.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
    place.add_theme_constant_override("outline_size", 8)
    place.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    place.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(place)
    place.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    place.offset_left = -1100.0
    place.offset_right = -40.0
    place.offset_top = 260.0
    place.offset_bottom = 340.0
    for i in cfgs.size():
        _load_city(i)
    for i in 25:
        _stream_cells(Vector3.ZERO)


func _process(delta: float) -> void:
    tick_t += delta
    if tick_t < 0.1:
        return
    tick_t = 0.0
    _rebase()
    var cam := get_viewport().get_camera_3d()
    if cam == null:
        return
    var pos := to_local(cam.global_position)    # asal naqshe wali jagah
    _stream_cells(pos)
    _update_place(pos)


# khilari markaz se door ho jaye to poori dunya ko wapas qareeb le aao
func _rebase() -> void:
    var main := get_tree().current_scene
    var player := main.get("player") as Node3D
    if player == null:
        return
    var p := player.global_position
    if absf(p.x) < REBASE_AT and absf(p.z) < REBASE_AT:
        return
    var real := p + Roads.offset()
    var target := Vector3(roundf(real.x / REBASE_STEP) * REBASE_STEP, 0.0, roundf(real.z / REBASE_STEP) * REBASE_STEP)
    var d := target - Roads.offset()
    if d == Vector3.ZERO:
        return
    Engine.set_meta("world_offset", target)
    for ch in main.get_children():
        if ch is Node3D:
            ch.position -= d
    # jo cheezein apni jagah yaad rakhti hain
    for v in get_tree().get_nodes_in_group("vehicles"):
        v.set("grid_origin", v.get("grid_origin") - d)
    var combat = main.get("combat")
    if combat:
        var holder = combat.get("holder")
        if holder and is_instance_valid(holder):
            for e in holder.get_children():
                if e.get("home") != null:
                    e.set("home", e.get("home") - d)
                    e.set("wander_target", e.get("wander_target") - d)


# ------------------------------------------------------------ shehar
# har shehar ka ek node; us ke block sirf qareeb aane par bante hain
func _load_city(i: int) -> void:
    var cfg: Dictionary = cfgs[i].duplicate()
    cfg.erase("world")
    cfg["grid"] = Roads.CITY_GRID[i]
    cfg["city_id"] = i
    var c: Node3D = city_script.new()
    c.set("cfg", cfg)
    c.position = Roads.CITY_POS[i]
    add_child(c)


func _nearest_city(pos: Vector3) -> int:
    var best := 0
    var best_d := INF
    for i in cfgs.size():
        var p: Vector3 = Roads.CITY_POS[i]
        var d := Vector2(pos.x - p.x, pos.z - p.z).length()
        if d < best_d:
            best_d = d
            best = i
    return best


func _area(x: float, z: float) -> String:
    if z < -40000.0:
        return "Northern Mountains"
    if x < -10000.0:
        return "Balochistan"
    if z < -20000.0 and x > -2000.0:
        return "Punjab Fields"
    if z < -6500.0:
        return "Sindh Desert"
    return "Sahil"


func _update_place(pos: Vector3) -> void:
    var i := _nearest_city(pos)
    var p: Vector3 = Roads.CITY_POS[i]
    var cname := str(cfgs[i]["name"])
    if absf(pos.x - p.x) < Roads.half(i) and absf(pos.z - p.z) < Roads.half(i):
        var z := Districts.zone(int(floorf((pos.x - p.x) / 65.0 + 0.5)), int(floorf((pos.z - p.z) / 65.0 + 0.5)))
        place.text = "%s  |  %s" % [cname.to_upper(), Districts.title(i, z)]
    else:
        var km := Vector2(pos.x - p.x, pos.z - p.z).length() / 1000.0
        place.text = "%s  |  %s %.1f km" % [_area(pos.x, pos.z), cname, km]
    if i != region:
        region = i
        var main := get_tree().current_scene
        if main and main.get("ground_mat") != null and main.get("env") != null:
            main.call("_apply_theme", cfgs[i])


# ------------------------------------------------------------ helpers
func _mat(color: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = 1.0
    return m


func _ball(radius: float, height: float, mat: Material, segs: int, rings: int) -> SphereMesh:
    var sm := SphereMesh.new()
    sm.radius = radius
    sm.height = height
    sm.radial_segments = segs
    sm.rings = rings
    sm.material = mat
    return sm


func _box_mesh(size: Vector3, mat: Material) -> BoxMesh:
    var bm := BoxMesh.new()
    bm.size = size
    bm.material = mat
    return bm


func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, yaw: float = 0.0) -> void:
    var mi := MeshInstance3D.new()
    mi.mesh = _box_mesh(size, mat)
    mi.position = pos - parent.position
    mi.rotation.y = yaw
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(mi)


func _solid(parent: Node3D, pos: Vector3, size: Vector3, yaw: float = 0.0) -> void:
    var body := StaticBody3D.new()
    body.position = pos - parent.position
    body.rotation.y = yaw
    var cs := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = size
    cs.shape = bs
    body.add_child(cs)
    parent.add_child(body)


func _many(parent: Node3D, mesh: Mesh, list: Array) -> void:
    if list.is_empty():
        return
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.mesh = mesh
    mm.instance_count = list.size()
    for k in list.size():
        var t: Transform3D = list[k]
        t.origin -= parent.position
        mm.set_instance_transform(k, t)
    var mi := MultiMeshInstance3D.new()
    mi.multimesh = mm
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(mi)


# lakeer a-b ka wo hissa jo khane ke andar hai: Vector2(t0, t1), bahar ho to t0 > t1
func _clip(a: Vector3, b: Vector3, r: Rect2) -> Vector2:
    var t0 := 0.0
    var t1 := 1.0
    var d := b - a
    var p := [-d.x, d.x, -d.z, d.z]
    var q := [a.x - r.position.x, r.end.x - a.x, a.z - r.position.y, r.end.y - a.z]
    for k in 4:
        var pk: float = p[k]
        var qk: float = q[k]
        if absf(pk) < 0.0001:
            if qk < 0.0:
                return Vector2(1.0, 0.0)
        elif pk < 0.0:
            t0 = maxf(t0, qk / pk)
        else:
            t1 = minf(t1, qk / pk)
    return Vector2(t0, t1)


func _dist_seg(x: float, z: float, a: Vector3, b: Vector3) -> float:
    var p := Vector2(x, z)
    return p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.z), Vector2(b.x, b.z)))


# sadak, pani ya shehar ke upar kuch na lage
func _blocked(x: float, z: float, margin: float) -> bool:
    for i in Roads.CITY_POS.size():
        var p: Vector3 = Roads.CITY_POS[i]
        if absf(x - p.x) < Roads.half(i) + margin and absf(z - p.z) < Roads.half(i) + margin:
            return true
    for h in Roads.HIGHWAYS:
        for k in range(h.size() - 1):
            if _dist_seg(x, z, h[k], h[k + 1]) < 10.0 + margin:
                return true
    for w in Roads.WATERS:
        var pts: Array = w["pts"]
        for k in range(pts.size() - 1):
            if _dist_seg(x, z, pts[k], pts[k + 1]) < float(w["w"]) / 2.0 + 3.0 + margin:
                return true
    return false


# ------------------------------------------------------------ zameen ke khane
func _stream_cells(pos: Vector3) -> void:
    var cx := int(floorf(pos.x / CELL))
    var cz := int(floorf(pos.z / CELL))
    for key in cells.keys():
        if absi(key.x - cx) > VIEW or absi(key.y - cz) > VIEW:
            cells[key].queue_free()
            cells.erase(key)
    for ring in VIEW + 1:
        for dx in range(-ring, ring + 1):
            for dz in range(-ring, ring + 1):
                var key := Vector2i(cx + dx, cz + dz)
                if not cells.has(key):
                    cells[key] = _build_cell(key)
                    return    # ek baar mein ek khana, taake jhatka na lage


func _build_cell(key: Vector2i) -> Node3D:
    var root := Node3D.new()
    add_child(root)
    var r := Rect2(key.x * CELL, key.y * CELL, CELL, CELL)
    var mid := Vector3(r.position.x + CELL / 2.0, 0.0, r.position.y + CELL / 2.0)
    root.position = mid
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(key)
    _waters(root, r)
    _highways(root, r)
    _edges(root, r, mid)
    if mid.z < SEA_Z - CELL / 2.0:
        _nature(root, r, mid, rng)
    return root


func _highways(root: Node3D, r: Rect2) -> void:
    var dashes: Array = []
    for i in Roads.HIGHWAYS.size():
        var h: Array = Roads.HIGHWAYS[i]
        for k in range(h.size() - 1):
            var a: Vector3 = h[k]
            var b: Vector3 = h[k + 1]
            var t := _clip(a, b, r)
            if t.x >= t.y:
                continue
            var p0 := a.lerp(b, t.x)
            var p1 := a.lerp(b, t.y)
            var run := p0.distance_to(p1)
            var yaw := atan2(b.x - a.x, b.z - a.z)
            var c := (p0 + p1) / 2.0
            _box(root, c, Vector3(10.0, 0.06, run + 0.4), road_mat, yaw)
            var dir := (p1 - p0).normalized()
            var s := 4.0
            while s < run:
                dashes.append(Transform3D(Basis(Vector3.UP, yaw), p0 + dir * s + Vector3(0, 0.035, 0)))
                s += 9.0
        # har highway ke dono siron par agle shehar ka board
        _end_sign(root, r, i, 40.0, true)
        _end_sign(root, r, i, Roads.length(i) - 40.0, false)
    _many(root, meshes["dash"], dashes)


func _end_sign(root: Node3D, r: Rect2, i: int, s: float, forward: bool) -> void:
    var info: Array = Roads.at(i, s)
    var p: Vector3 = info[0]
    var dir: Vector3 = info[1]
    if not forward:
        dir = -dir
    var side := dir.cross(Vector3.UP)
    var pos := p + side * 9.0
    if not r.has_point(Vector2(pos.x, pos.z)):
        return
    var far: Array = Roads.at(i, Roads.length(i) if forward else 0.0)
    var dest := _nearest_city(far[0])
    var km := Roads.length(i) / 1000.0
    var yaw := atan2(-dir.x, -dir.z)
    _box(root, pos + Vector3(0, 1.6, 0), Vector3(0.2, 3.2, 0.2), stone_mat)
    _box(root, pos + Vector3(0, 3.6, 0), Vector3(7.0, 1.5, 0.12), sign_mat, yaw)
    var l := Label3D.new()
    l.text = "%s  %.0f KM" % [str(cfgs[dest]["name"]).to_upper(), km]
    l.font_size = 72
    l.pixel_size = 0.01
    l.position = pos + Vector3(0, 3.6, 0) - dir * 0.15 - root.position
    l.rotation.y = yaw
    l.visibility_range_end = 100.0
    root.add_child(l)


# Darya aur nehrein: kinaron par rok, jahan sadak guzre wahan pul
func _waters(root: Node3D, r: Rect2) -> void:
    for w in Roads.WATERS:
        var pts: Array = w["pts"]
        var width: float = w["w"]
        for k in range(pts.size() - 1):
            var a: Vector3 = pts[k]
            var b: Vector3 = pts[k + 1]
            var seg := a.distance_to(b)
            var dir := (b - a) / seg
            var yaw := atan2(dir.x, dir.z)
            var t := _clip(a, b, r)
            if t.x < t.y:
                var c := a.lerp(b, (t.x + t.y) / 2.0)
                _box(root, c + Vector3(0, 0.005, 0), Vector3(width, 0.02, (t.y - t.x) * seg + 1.0), water_mat, yaw)
            _bridges(root, r, a, b, width)
            var side := dir.cross(Vector3.UP)
            for e in [-1.0, 1.0]:
                var off: Vector3 = side * (e * width / 2.0)
                _bank(root, r, a + off, b + off)


# pul ki dono railingen poore darya ke aar paar, taake koi pani mein na gire
func _bridges(root: Node3D, r: Rect2, a: Vector3, b: Vector3, width: float) -> void:
    var water_dir := (b - a).normalized()
    for h in Roads.HIGHWAYS:
        for k in range(h.size() - 1):
            var p: Vector3 = h[k]
            var q: Vector3 = h[k + 1]
            var hit = Geometry2D.segment_intersects_segment(Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(p.x, p.z), Vector2(q.x, q.z))
            if hit == null or not r.has_point(hit):
                continue
            var road_dir := (q - p).normalized()
            var sine := maxf(absf(water_dir.cross(road_dir).y), 0.2)
            var cot := absf(water_dir.dot(road_dir)) / sine
            var long := width / sine + 2.0 * 7.8 * cot + 2.0
            var at := Vector3(hit.x, 0.0, hit.y)
            var yaw := atan2(road_dir.x, road_dir.z)
            for e in [-1.0, 1.0]:
                var edge: Vector3 = at + road_dir.cross(Vector3.UP) * (e * 7.8)
                _box(root, edge + Vector3(0, 0.95, 0), Vector3(0.35, 0.25, long), stone_mat, yaw)
                _solid(root, edge + Vector3(0, 1.0, 0), Vector3(0.4, 2.0, long), yaw)
                var m := -long / 2.0
                while m <= long / 2.0:
                    _box(root, edge + road_dir * m + Vector3(0, 0.45, 0), Vector3(0.45, 0.9, 0.45), stone_mat, yaw)
                    m += 6.0


func _bank(root: Node3D, r: Rect2, a: Vector3, b: Vector3) -> void:
    var t := _clip(a, b, r)
    if t.x >= t.y:
        return
    var seg := a.distance_to(b)
    var dir := (b - a) / seg
    var yaw := atan2(dir.x, dir.z)
    var parts: Array = [Vector2(t.x * seg, t.y * seg)]
    for h in Roads.HIGHWAYS:
        for k in range(h.size() - 1):
            var p: Vector3 = h[k]
            var q: Vector3 = h[k + 1]
            var hit = Geometry2D.segment_intersects_segment(Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(p.x, p.z), Vector2(q.x, q.z))
            if hit == null:
                continue
            var road_dir := (q - p).normalized()
            var sine := maxf(absf(dir.cross(road_dir).y), 0.2)
            var s: float = Vector2(a.x, a.z).distance_to(hit)
            var half := 8.0 / sine
            var next: Array = []
            for part in parts:
                var from: float = part.x
                var to: float = part.y
                if from < s - half:
                    next.append(Vector2(from, minf(to, s - half)))
                if to > s + half:
                    next.append(Vector2(maxf(from, s + half), to))
            parts = next
    for part in parts:
        var run: float = part.y - part.x
        if run < 0.5:
            continue
        var c: Vector3 = a + dir * ((part.x + part.y) / 2.0)
        _solid(root, c + Vector3(0, 1.0, 0), Vector3(0.6, 2.0, run), yaw)
        _box(root, c + Vector3(0, 0.12, 0), Vector3(1.0, 0.24, run), stone_mat, yaw)


# samundar aur mulk ki sarhad
func _edges(root: Node3D, r: Rect2, mid: Vector3) -> void:
    if r.end.y > SEA_Z:
        var from := maxf(r.position.y, SEA_Z)
        _box(root, Vector3(mid.x, 0.01, (from + r.end.y) / 2.0), Vector3(CELL, 0.03, r.end.y - from), water_mat)
        if r.position.y <= SEA_Z:
            _solid(root, Vector3(mid.x, 2.0, SEA_Z), Vector3(CELL, 4.0, 1.0))
    for x in [MIN_X, MAX_X]:
        if x >= r.position.x and x < r.end.x:
            _solid(root, Vector3(x, 10.0, mid.z), Vector3(1.0, 20.0, CELL))
    if MIN_Z >= r.position.y and MIN_Z < r.end.y:
        _solid(root, Vector3(mid.x, 10.0, MIN_Z), Vector3(CELL, 20.0, 1.0))


func _nature(root: Node3D, r: Rect2, mid: Vector3, rng: RandomNumberGenerator) -> void:
    var area := _area(mid.x, mid.z)
    var lists := {"rock": [], "bush": [], "dune": [], "crown": [], "trunk": [], "crop": []}
    var plan: Dictionary = {"rock": 4, "bush": 14, "crown": 5}
    match area:
        "Sindh Desert":
            plan = {"rock": 15, "bush": 25, "dune": 4}
        "Punjab Fields":
            plan = {"crop": 24, "crown": 18, "bush": 10}
        "Balochistan":
            plan = {"rock": 45, "bush": 15, "hill": 2}
        "Northern Mountains":
            plan = {"rock": 15, "crown": 20, "hill": 3}
    for kind in plan:
        for n in int(plan[kind]):
            var x := rng.randf_range(r.position.x, r.end.x)
            var z := rng.randf_range(r.position.y, r.end.y)
            var sc := rng.randf_range(0.5, 1.3)
            var turn := Basis(Vector3.UP, rng.randf() * TAU)
            match str(kind):
                "hill":
                    var br := rng.randf_range(18.0, 45.0)
                    if not _blocked(x, z, br + 8.0):
                        _hill(root, Vector3(x, 0.0, z), br, rng.randf_range(18.0, 55.0), area == "Northern Mountains")
                "crop":
                    if not _blocked(x, z, 17.0):
                        lists["crop"].append(Transform3D(Basis(), Vector3(x, 0.25, z)))
                "dune":
                    if not _blocked(x, z, 26.0):
                        lists["dune"].append(Transform3D(turn.scaled(Vector3(sc, sc * 0.7, sc)), Vector3(x, -0.5, z)))
                "crown":
                    if not _blocked(x, z, 3.0):
                        lists["crown"].append(Transform3D(Basis(), Vector3(x, 3.6, z)))
                        lists["trunk"].append(Transform3D(Basis(), Vector3(x, 1.3, z)))
                        _solid(root, Vector3(x, 1.3, z), Vector3(0.3, 2.6, 0.3))
                _:
                    if not _blocked(x, z, 2.0):
                        lists[kind].append(Transform3D(turn.scaled(Vector3.ONE * sc), Vector3(x, 0.3 * sc, z)))
    for kind in lists:
        _many(root, meshes[kind], lists[kind])


func _hill(root: Node3D, pos: Vector3, radius: float, height: float, green: bool) -> void:
    var cm := CylinderMesh.new()
    cm.top_radius = 1.0
    cm.bottom_radius = radius
    cm.height = height
    cm.radial_segments = 7
    cm.material = _mat(Color(0.3, 0.4, 0.3) if green else Color(0.45, 0.38, 0.3))
    var mi := MeshInstance3D.new()
    mi.mesh = cm
    mi.position = pos + Vector3(0, height / 2.0 - 0.5, 0) - root.position
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    root.add_child(mi)
    _solid(root, pos + Vector3(0, 5.0, 0), Vector3(radius * 1.2, 10.0, radius * 1.2))
