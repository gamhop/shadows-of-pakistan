extends Node

# Din aur raat ka chakkar. weather.gd ke BAAD chalta hai (process_priority 80) aur us ke rangon
# ko raat / shaam ki taraf le jata hai. Raat ki sab roshni "nakli" hai (unshaded material),
# asli lights nahi, taake phone par bojh na pare.
#   Engine meta "night_on"  : true ho to street lights, headlights, kam log aur kam traffic
#   Engine meta "time_mode" : 0 apne aap, 1 hamesha din, 2 hamesha raat (Settings)
#   shader global "night"   : 0 din .. 1 raat (imaraton ki khirkiyan)

const HOUR_SECONDS := 50.0        # game ka 1 ghanta = 50 second (poora din takreeban 20 minute)
const PITCH := 65.0
const NIGHT_TOP := Color(0.008, 0.014, 0.05)
const NIGHT_HORIZON := Color(0.05, 0.07, 0.15)
const NIGHT_AMBIENT := Color(0.32, 0.4, 0.62)
const MOON := Color(0.5, 0.6, 0.95)
const DUSK_HORIZON := Color(0.95, 0.48, 0.22)
const DUSK_TOP := Color(0.24, 0.2, 0.42)
const DUSK_SUN := Color(1.0, 0.56, 0.27)

static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}

var main_node: Node
var hour := 9.0
var clock: Label
var scan := 0.0
var last_night := -1.0


func _ready() -> void:
    main_node = get_parent()
    process_priority = 80
    Engine.set_meta("night_on", false)
    var layer := CanvasLayer.new()
    layer.layer = 9
    add_child(layer)
    clock = Label.new()
    clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
    clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    clock.add_theme_font_size_override("font_size", 32)
    clock.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
    clock.add_theme_constant_override("outline_size", 8)
    layer.add_child(clock)
    clock.anchor_left = 0.5
    clock.anchor_right = 0.5
    clock.offset_left = -130.0
    clock.offset_right = 130.0
    clock.offset_top = 6.0
    clock.offset_bottom = 48.0


static func night_at(h: float) -> float:
    if h < 12.0:
        return 1.0 - smoothstep(5.0, 6.5, h)
    return smoothstep(17.5, 19.0, h)


func _process(delta: float) -> void:
    var env: Environment = main_node.get("env")
    var sun: DirectionalLight3D = main_node.get("sun")
    var sky: ShaderMaterial = main_node.get("sky_mat")
    var t: Dictionary = main_node.get("city_theme")
    if env == null or sun == null or sky == null or t.is_empty():
        return
    var mode := int(Engine.get_meta("time_mode", 0))
    if mode == 0:
        hour = fmod(hour + delta / HOUR_SECONDS, 24.0)
    var h := hour if mode == 0 else (12.0 if mode == 1 else 22.0)
    var n := night_at(h)
    var dusk := maxf(maxf(0.0, 1.0 - absf(h - 6.0) / 1.3), maxf(0.0, 1.0 - absf(h - 18.0) / 1.5))

    # aasman, dhund aur dhoop ki tezi weather.gd har frame naye sire se likhta hai,
    # is liye yahan lerp karna jama nahi hota
    var top: Color = sky.get_shader_parameter("top_color")
    var horizon: Color = sky.get_shader_parameter("horizon_color")
    sky.set_shader_parameter("top_color", top.lerp(DUSK_TOP, dusk * 0.6).lerp(NIGHT_TOP, n))
    sky.set_shader_parameter("horizon_color", horizon.lerp(DUSK_HORIZON, dusk * 0.75).lerp(NIGHT_HORIZON, n))
    sky.set_shader_parameter("daylight", 1.0 - n)
    sky.set_shader_parameter("stars", smoothstep(0.55, 1.0, n))
    env.fog_light_color = env.fog_light_color.lerp(DUSK_HORIZON, dusk * 0.45).lerp(NIGHT_HORIZON, n)
    sun.light_energy = lerpf(sun.light_energy, 0.24, n)

    var sun_color: Color = t["sun_color"]
    var ambient: Color = t["ambient"]
    sun.light_color = sun_color.lerp(DUSK_SUN, dusk).lerp(MOON, n)
    env.ambient_light_color = ambient.lerp(NIGHT_AMBIENT, n)
    env.ambient_light_sky_contribution = lerpf(0.35, 0.05, n)     # raat ka kala aasman sab kuch andhera na kare
    if n < 0.5:
        var k := clampf((h - 6.0) / 12.0, 0.0, 1.0)
        sun.rotation_degrees = Vector3(-(12.0 + 55.0 * sin(PI * k)), lerpf(-75.0, 65.0, k), 0.0)
    else:
        sun.rotation_degrees = Vector3(-48.0, 30.0, 0.0)     # chaand

    if absf(n - last_night) > 0.01 or (n != last_night and (n == 0.0 or n == 1.0)):
        last_night = n
        RenderingServer.global_shader_parameter_set("night", n)

    var on := n > 0.35
    if on != bool(Engine.get_meta("night_on", false)):
        Engine.set_meta("night_on", on)
        get_tree().call_group("night_glow", "set_visible", on)
        scan = 0.0

    scan -= delta
    if scan <= 0.0:
        scan = 0.4
        _headlights(on)
        var shown := int(h) % 12
        clock.text = "%d:%02d %s" % [12 if shown == 0 else shown, int(fmod(h, 1.0) * 6.0) * 10, "AM" if h < 12.0 else "PM"]
    clock.visible = false     # game wali ghari band: asli waqt kone mein hai (hud.gd)


# ================= gaariyon ki battiyan =================

# sirf chalti gaariyan (khari gaari ki battiyan band)
func _headlights(on: bool) -> void:
    for v in get_tree().get_nodes_in_group("vehicles"):
        var body := v as Node3D
        if body == null:
            continue
        var lit: bool = on and int(body.get("mode")) != 0 and not body.has_meta("wreck")
        var lamps: MeshInstance3D = body.get_meta("headlights") if body.has_meta("headlights") else null
        if lamps == null:
            if not lit:
                continue
            lamps = MeshInstance3D.new()
            lamps.mesh = _car_mesh(body.get_meta("size", Vector3(1.9, 1.5, 4.2)), _real_box(body))
            lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            lamps.visibility_range_end = 110.0
            lamps.set_meta("no_burn", true)
            body.add_child(lamps)
            body.set_meta("headlights", lamps)
        lamps.visible = lit


# gaari ke model ka asli naap (collider model se lamba ya chaura ho sakta hai)
static func _real_box(body: Node3D) -> AABB:
    var out := AABB()
    var found := false
    var inv := body.global_transform.affine_inverse()
    for m in body.find_children("*", "MeshInstance3D", true, false):
        var mi := m as MeshInstance3D
        if mi.mesh == null or mi.has_meta("no_burn") or mi.is_in_group("night_glow"):
            continue
        var b: AABB = (inv * mi.global_transform) * mi.get_aabb()
        out = out.merge(b) if found else b
        found = true
    return out


static func _car_mesh(size: Vector3, real: AABB = AABB()) -> ArrayMesh:
    var key := "car" + str(size) + str(real.position.snapped(Vector3.ONE * 0.05)) + str(real.size.snapped(Vector3.ONE * 0.05))
    if _meshes.has(key):
        return _meshes[key]
    var front := -size.z / 2.0 - 0.03
    var back := size.z / 2.0 + 0.03
    var wide := size.x
    var head_y := 0.72
    if real.size.z > 0.5:      # battiyan model ke sath chipki rahein
        front = maxf(front, real.position.z + 0.02)
        back = minf(back, real.end.z - 0.02)
        wide = minf(size.x, real.size.x)
        head_y = clampf(real.size.y * 0.45, 0.45, 1.1)
    var sides: Array = [0.0] if size.x < 1.0 else [-wide * 0.3, wide * 0.3]
    var head := SurfaceTool.new()
    head.begin(Mesh.PRIMITIVE_TRIANGLES)
    var tail := SurfaceTool.new()
    tail.begin(Mesh.PRIMITIVE_TRIANGLES)
    for x in sides:
        _upright(head, Vector3(x, head_y, front), 0.28, 0.12)
        _upright(tail, Vector3(x, head_y + 0.03, back), 0.26, 0.1)
    var pool := SurfaceTool.new()
    pool.begin(Mesh.PRIMITIVE_TRIANGLES)
    _flat(pool, Vector3(0, 0.07, front - 4.6), size.x + 2.6, 10.0)
    var mesh := head.commit()
    tail.commit(mesh)
    pool.commit(mesh)
    mesh.surface_set_material(0, _solid_glow(Color(1.0, 0.96, 0.8)))
    mesh.surface_set_material(1, _solid_glow(Color(1.0, 0.06, 0.04)))
    mesh.surface_set_material(2, _pool_mat(Color(1.0, 0.92, 0.7, 0.34)))
    _meshes[key] = mesh
    return mesh


# ================= sadak ki battiyan =================

# har block ke 4 khambon par batti aur zameen par roshni (sab blocks aik hi mesh istemal karte hain)
static func street(city: Node3D, bx: float, bz: float) -> void:
    if not _meshes.has("street"):
        var half := PITCH / 2.0
        var lamps := SurfaceTool.new()
        lamps.begin(Mesh.PRIMITIVE_TRIANGLES)
        var pools := SurfaceTool.new()
        pools.begin(Mesh.PRIMITIVE_TRIANGLES)
        for d in [-15.0, 15.0]:
            _box(lamps, Vector3(-half + 4.7, 7.3, d), Vector3(0.55, 0.2, 0.34))
            _flat(pools, Vector3(-half + 3.2, 0.11, d), 11.0, 11.0)
            _box(lamps, Vector3(d, 7.3, -half + 4.7), Vector3(0.34, 0.2, 0.55))
            _flat(pools, Vector3(d, 0.115, -half + 3.2), 11.0, 11.0)
        var mesh := lamps.commit()
        pools.commit(mesh)
        mesh.surface_set_material(0, _solid_glow(Color(1.0, 0.85, 0.5)))
        mesh.surface_set_material(1, _pool_mat(Color(1.0, 0.72, 0.36, 0.42)))
        _meshes["street"] = mesh
    _add_glow(city, _meshes["street"], Vector3(bx, 0, bz), 170.0)


# ghar ke darwaze par batti
static func porch(holder: Node3D, front: float) -> void:
    var key := "porch%d" % roundi(front * 10.0)
    if not _meshes.has(key):
        var lamp := SurfaceTool.new()
        lamp.begin(Mesh.PRIMITIVE_TRIANGLES)
        _box(lamp, Vector3(0, 2.7, front + 0.05), Vector3(0.34, 0.22, 0.14))
        var pool := SurfaceTool.new()
        pool.begin(Mesh.PRIMITIVE_TRIANGLES)
        _flat(pool, Vector3(0, 0.12, front + 1.4), 5.5, 4.0)
        var mesh := lamp.commit()
        pool.commit(mesh)
        mesh.surface_set_material(0, _solid_glow(Color(1.0, 0.82, 0.45)))
        mesh.surface_set_material(1, _pool_mat(Color(1.0, 0.7, 0.34, 0.45)))
        _meshes[key] = mesh
    _add_glow(holder, _meshes[key], Vector3.ZERO, 90.0)


static func _add_glow(to: Node3D, mesh: Mesh, at: Vector3, far: float) -> void:
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    mi.position = at
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mi.visibility_range_end = far
    mi.visible = bool(Engine.get_meta("night_on", false))
    mi.add_to_group("night_glow")
    to.add_child(mi)


# ================= madadgar =================

static func _solid_glow(color: Color) -> StandardMaterial3D:
    var key := "solid" + str(color)
    if not _mats.has(key):
        var m := StandardMaterial3D.new()
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        m.cull_mode = BaseMaterial3D.CULL_DISABLED
        m.albedo_color = color
        _mats[key] = m
    return _mats[key]


# zameen par gol narm roshni
static func _pool_mat(color: Color) -> StandardMaterial3D:
    var key := "pool" + str(color)
    if not _mats.has(key):
        var g := Gradient.new()
        g.set_color(0, color)
        g.set_color(1, Color(color.r, color.g, color.b, 0.0))
        var tex := GradientTexture2D.new()
        tex.gradient = g
        tex.fill = GradientTexture2D.FILL_RADIAL
        tex.fill_from = Vector2(0.5, 0.5)
        tex.fill_to = Vector2(1.0, 0.5)
        tex.width = 64
        tex.height = 64
        var m := StandardMaterial3D.new()
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
        m.cull_mode = BaseMaterial3D.CULL_DISABLED
        m.set("disable_fog", true)
        m.albedo_texture = tex
        _mats[key] = m
    return _mats[key]


static func _quad(st: SurfaceTool, p: Array) -> void:
    var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
    for i in [0, 1, 2, 0, 2, 3]:
        st.set_uv(uv[i])
        st.add_vertex(p[i])


static func _flat(st: SurfaceTool, c: Vector3, w: float, l: float) -> void:
    var x := Vector3(w / 2.0, 0, 0)
    var z := Vector3(0, 0, l / 2.0)
    _quad(st, [c - x - z, c + x - z, c + x + z, c - x + z])


static func _upright(st: SurfaceTool, c: Vector3, w: float, h: float) -> void:
    var x := Vector3(w / 2.0, 0, 0)
    var y := Vector3(0, h / 2.0, 0)
    _quad(st, [c - x + y, c + x + y, c + x - y, c - x - y])


static func _box(st: SurfaceTool, c: Vector3, s: Vector3) -> void:
    var x := Vector3(s.x / 2.0, 0, 0)
    var y := Vector3(0, s.y / 2.0, 0)
    var z := Vector3(0, 0, s.z / 2.0)
    for f in [[y, x, z], [-y, x, z], [x, y, z], [-x, y, z], [z, x, y], [-z, x, y]]:
        var o: Vector3 = c + f[0]
        var a: Vector3 = f[1]
        var b: Vector3 = f[2]
        _quad(st, [o - a - b, o + a - b, o + a + b, o - a + b])
