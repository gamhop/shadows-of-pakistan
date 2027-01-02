extends Node3D

# Race ke waqt professional track: neon sadak, deewarein, gate, mor ke teer aur boards.
# Sab roshni "nakli" hai (unshaded), asli lights nahi; race khatam to sab gayab.

const Roads := preload("res://roads.gd")
const HALF := 5.8          # sadak ki aadhi chaurai
const WALL := 6.2
const VIEW := 240.0        # race mein is se door kuch draw nahi hota (FPS)
const COLORS := [Color(0.1, 0.95, 1.0), Color(1.0, 0.15, 0.75), Color(1.0, 0.85, 0.1), Color(0.2, 1.0, 0.35), Color(1.0, 0.45, 0.05)]

const ROAD_CODE := """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
void fragment() {
    float x = UV.x;
    float s = UV.y;
    float ax = abs(x);
    vec3 neon = hue(floor(s / 40.0) * 0.17 + 0.5);
    vec3 c = vec3(0.045, 0.045, 0.075) + neon * 0.06 * smoothstep(1.5, 4.8, ax);
    if (ax > 5.05) c = mod(s, 4.0) < 2.0 ? vec3(0.95, 0.06, 0.08) : vec3(1.0);
    else if (ax > 4.65) c = neon * (0.75 + 0.25 * step(0.8, fract(s / 12.0 - TIME * 1.5)));
    else if (ax < 0.12 && mod(s, 6.0) < 3.0) c = vec3(1.0, 0.92, 0.3);
    else if (ax < 2.2 && abs(mod(s, 36.0) - 20.0 + ax * 0.8) < 0.45) c = neon;
    ALBEDO = c;
}
"""
const WALL_CODE := """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
void fragment() {
    vec3 neon = hue(floor(UV.x / 40.0) * 0.17 + 0.5);
    vec3 c = vec3(0.07, 0.07, 0.12);
    if (UV.y > 0.86) c = neon;
    else if (UV.y > 0.25 && UV.y < 0.55 && fract((UV.x - UV.y * 1.2) / 2.4) < 0.5) c = neon * 0.8;
    ALBEDO = c;
}
"""
const CHECK_CODE := """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
void fragment() {
    ALBEDO = mod(floor(UV.x * 4.0) + floor(UV.y * 16.0), 2.0) < 1.0 ? vec3(1.0) : vec3(0.02);
}
"""

var main_node: Node
var points: Array = []
var walls: Node3D
var wall_shapes: Array = []
var shown := false
var old_time := 0
var old_far := 400.0
var mats: Dictionary = {}


func setup(main: Node, pts: Array) -> void:
    main_node = main
    points = pts
    process_priority = 90       # weather aur daynight ke baad
    visible = false
    _road()
    _walls()
    _posts()
    _gates()
    _corners()
    _boards()


# state ke mutabiq: "gather" se sadak, ginti se deewarein bhi
func show_for(state: String) -> void:
    var want := state in ["gather", "count", "run", "done"]
    var fence := state in ["count", "run"]
    if walls.visible != fence:
        walls.visible = fence
        for s in wall_shapes:
            (s as CollisionShape3D).set_deferred("disabled", not fence)
    if want == shown:
        return
    shown = want
    visible = want
    Engine.set_meta("track_on", want)
    var cam: Camera3D = main_node.get("cam")
    if want:      # raat ka mahaul: neon, khirkiyan aur headlights chamkein
        old_time = int(Engine.get_meta("time_mode", 0))
        Engine.set_meta("time_mode", 2)
        if cam:
            old_far = cam.far
    else:
        Engine.set_meta("time_mode", old_time)
        if cam:
            cam.far = old_far


func _process(_delta: float) -> void:
    if not shown:
        return
    position = -Roads.offset()
    var cam: Camera3D = main_node.get("cam")
    if cam:
        cam.far = VIEW
    var env: Environment = main_node.get("env")
    if env:       # door ki cheezein dhund mein narmi se ghul jayein
        env.fog_density += 0.004


# ------------------------------------------------------------ banane wale
func _shader(code: String) -> ShaderMaterial:
    var sh := Shader.new()
    sh.code = code
    var m := ShaderMaterial.new()
    m.shader = sh
    return m


func _flat(color: Color) -> StandardMaterial3D:
    if not mats.has(color):
        var m := StandardMaterial3D.new()
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        m.albedo_color = color
        mats[color] = m
    return mats[color]


# track ke chaukor ko "grow" meter phaila kar (manfi: andar) chaar kone
func _ring(grow: float) -> Array:
    var mid := Vector3.ZERO
    for p in points:
        mid += p / float(points.size())
    var out: Array = []
    for p in points:
        var v: Vector3 = p
        out.append(v + Vector3(signf(v.x - mid.x) * grow, 0, signf(v.z - mid.z) * grow))
    return out


func _quad(st: SurfaceTool, p: Array, uv: Array) -> void:
    for i in [0, 1, 2, 0, 2, 3]:
        st.set_uv(uv[i])
        st.add_vertex(p[i])


func _mesh(mesh: Mesh, mat: Material, to: Node3D, at: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    mi.material_override = mat
    mi.position = at
    mi.rotation.y = yaw
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    to.add_child(mi)
    return mi


func _box(to: Node3D, size: Vector3, at: Vector3, color: Color, yaw: float = 0.0) -> void:
    var b := BoxMesh.new()
    b.size = size
    _mesh(b, _flat(color), to, at, yaw)


func _road() -> void:
    var outer := _ring(HALF)
    var inner := _ring(-HALF)
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var run := 0.0
    var up := Vector3(0, 0.06, 0)
    for i in 4:
        var j := (i + 1) % 4
        var a: Vector3 = points[i]
        var dir: Vector3 = ((points[j] as Vector3) - a).normalized()
        var p := [outer[i] + up, outer[j] + up, inner[j] + up, inner[i] + up]
        var uv: Array = []
        for k in 4:
            var side := HALF if k < 2 else -HALF
            uv.append(Vector2(side, run + ((p[k] as Vector3) - a).dot(dir)))
        _quad(st, p, uv)
        run += a.distance_to(points[j])
    _mesh(st.commit(), _shader(ROAD_CODE), self)


func _walls() -> void:
    walls = Node3D.new()
    add_child(walls)
    walls.visible = false
    var body := StaticBody3D.new()
    walls.add_child(body)
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var h := Vector3(0, 1.1, 0)
    for grow in [WALL, -WALL]:
        var ring := _ring(grow)
        var run := 0.0
        for i in 4:
            var a: Vector3 = ring[i]
            var b: Vector3 = ring[(i + 1) % 4]
            var length := a.distance_to(b)
            _quad(st, [a + h, b + h, b, a], [Vector2(run, 1), Vector2(run + length, 1), Vector2(run + length, 0), Vector2(run, 0)])
            run += length
            var cs := CollisionShape3D.new()
            var shape := BoxShape3D.new()
            shape.size = Vector3(0.4, 2.0, length + 0.4)
            cs.shape = shape
            cs.position = (a + b) / 2.0 + Vector3(0, 1.0, 0)
            cs.rotation.y = atan2(b.x - a.x, b.z - a.z)
            cs.disabled = true
            body.add_child(cs)
            wall_shapes.append(cs)
    _mesh(st.commit(), _shader(WALL_CODE), walls)


# dono taraf rangeen neon khambe (ek hi draw call)
func _posts() -> void:
    var spots: Array = []
    for grow in [WALL + 0.5, -WALL - 0.5]:
        var ring := _ring(grow)
        for i in 4:
            var a: Vector3 = ring[i]
            var b: Vector3 = ring[(i + 1) % 4]
            var n := int(a.distance_to(b) / 14.0)
            for k in n:
                spots.append([a.lerp(b, (k + 0.5) / n), COLORS[(k + i) % COLORS.size()]])
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_colors = true
    var box := BoxMesh.new()
    box.size = Vector3(0.22, 3.2, 0.22)
    mm.mesh = box
    mm.instance_count = spots.size()
    for i in spots.size():
        mm.set_instance_transform(i, Transform3D(Basis(), (spots[i][0] as Vector3) + Vector3(0, 1.6, 0)))
        mm.set_instance_color(i, spots[i][1])
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.vertex_color_use_as_albedo = true
    var mi := MultiMeshInstance3D.new()
    mi.multimesh = mm
    mi.material_override = m
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(mi)


func _text(t: String, at: Vector3, dir: Vector3, px: int, color: Color) -> void:
    var l := Label3D.new()
    l.text = t
    l.font_size = px
    l.pixel_size = 0.01
    l.outline_size = 16
    l.modulate = color
    l.double_sided = false
    l.position = at
    l.rotation.y = atan2(-dir.x, -dir.z)     # aane wale ki taraf
    add_child(l)


func _arch(at: Vector3, dir: Vector3, color: Color, title: String, high: float) -> void:
    var side := dir.cross(Vector3.UP)
    var yaw := atan2(-dir.x, -dir.z)
    for s in [-1.0, 1.0]:
        _box(self, Vector3(0.45, high, 0.45), at + side * s * (WALL + 0.7) + Vector3(0, high / 2.0, 0), color, yaw)
    _box(self, Vector3((WALL + 0.9) * 2.0, 1.5, 0.35), at + Vector3(0, high, 0), Color(0.04, 0.04, 0.09), yaw)
    for y in [-0.82, 0.82]:
        _box(self, Vector3((WALL + 0.9) * 2.0, 0.16, 0.45), at + Vector3(0, high + y, 0), color, yaw)
    _text(title, at + Vector3(0, high, 0) - dir * 0.24, dir, 110, color)


func _gates() -> void:
    var titles := ["UDAAN BEYOND", "SHADOWS GP", "TURBO ZONE", "FULL SPEED", "CHAMPION"]
    var k := 0
    for i in 4:
        var a: Vector3 = points[i]
        var b: Vector3 = points[(i + 1) % 4]
        var dir := (b - a).normalized()
        var length := a.distance_to(b)
        var n := int(length / 100.0)
        for g in n:
            var at := a + dir * (length * (g + 1.0) / (n + 1.0))
            _arch(at, dir, COLORS[k % COLORS.size()], titles[k % titles.size()], 6.0)
            k += 1
    # start / finish: bara gate aur chaukor patti
    var from: Vector3 = points[0]
    var first: Vector3 = ((points[1] as Vector3) - from).normalized()
    var start := from + first * 11.0
    _arch(start, first, Color.WHITE, "START  -  FINISH", 7.5)
    var line := PlaneMesh.new()
    line.size = Vector2(3.0, HALF * 2.0)
    var turned := _mesh(line, _shader(CHECK_CODE), self, start + Vector3(0, 0.08, 0))
    turned.rotation.y = atan2(-first.z, first.x)


# har mor par bara chamakta teer
func _corners() -> void:
    for i in 4:
        var c: Vector3 = points[i]
        var come: Vector3 = (c - (points[(i + 3) % 4] as Vector3)).normalized()
        var go: Vector3 = ((points[(i + 1) % 4] as Vector3) - c).normalized()
        var at := c + come * (WALL + 2.0) + Vector3(0, 3.4, 0)
        var yaw := atan2(-come.x, -come.z)
        _box(self, Vector3(9.0, 2.8, 0.3), at, Color(1.0, 0.8, 0.0), yaw)
        var right := come.cross(Vector3.UP).dot(go) > 0.0
        _text(">>>>" if right else "<<<<", at - come * 0.22, come, 220, Color(0.9, 0.05, 0.08))


func _boards() -> void:
    var texts := ["PAKISTAN ZINDABAD", "KARACHI GRAND PRIX", "HIMMAT KARO", "SHER DIL RACER", "CHAI SHAI CLUB", "HORN PLEASE"]
    var k := 0
    for i in 4:
        var a: Vector3 = points[i]
        var b: Vector3 = points[(i + 1) % 4]
        var dir := (b - a).normalized()
        var out := dir.cross(Vector3.UP)
        var n := int(a.distance_to(b) / 65.0)
        for g in n:
            var s := 1.0 if g % 2 == 0 else -1.0
            var at := a + dir * (32.0 + 65.0 * g) + out * s * (WALL + 2.2) + Vector3(0, 3.8, 0)
            var face := (dir + out * s * 0.8).normalized()      # thora sadak ki taraf
            var color: Color = COLORS[k % COLORS.size()]
            var yaw := atan2(-face.x, -face.z)
            _box(self, Vector3(7.6, 2.3, 0.2), at, color, yaw)
            _box(self, Vector3(7.2, 1.9, 0.26), at, Color(0.05, 0.04, 0.12), yaw)
            _text(texts[k % texts.size()], at - face * 0.16, face, 65, color)
            k += 1
