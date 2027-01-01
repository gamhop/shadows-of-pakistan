extends Node3D

# Grid city: grid x grid blocks (grid taaq/odd rakhein), beech wala block plaza hai.
const BLOCK := 50.0
const DEPTH := 10.0
const ROAD_W := 15.0
const PITCH := 65.0
const LOAD_R := 2           # aap ke gird itne block bante hain
const KEEP_R := 3
const Districts := preload("res://districts.gd")

const PedScript := preload("res://ped.gd")
const WorldScript := preload("res://world.gd")

const CAR_COLORS := [Color(0.9, 0.9, 0.9), Color(0.65, 0.66, 0.7), Color(0.08, 0.08, 0.1), Color(0.7, 0.12, 0.12), Color(0.15, 0.25, 0.6)]
const VehicleScript := preload("res://vehicle.gd")
const VEHICLE_MODELS := {
    "supercar": {"path": "res://assets/models/supercar.glb", "scale": 1.0, "flip": true, "collider": Vector3(2.1, 1.2, 4.5)},
    "bike_scooter": {"path": "res://assets/models/scooter.glb", "scale": 1.0, "flip": true, "collider": Vector3(0.6, 1.1, 1.9)},
    "bike_cafe": {"path": "res://assets/models/cafe-racer.glb", "scale": 1.0, "flip": true, "collider": Vector3(0.6, 1.1, 1.9)},
    "bike_street": {"path": "res://assets/models/street-motorcycle.glb", "scale": 1.0, "flip": true, "collider": Vector3(0.6, 1.1, 1.9)},
    "bike_enduro": {"path": "res://assets/models/enduro-motorcycle.glb", "scale": 1.0, "flip": true, "collider": Vector3(0.6, 1.1, 1.9)},
    "bike_chopper": {"path": "res://assets/models/chopper.glb", "scale": 1.0, "flip": true, "collider": Vector3(0.6, 1.1, 1.9)},
    "bike_cruiser": {"path": "res://assets/models/cruiser-motorcycle.glb", "scale": 1.0, "flip": true, "collider": Vector3(0.6, 1.1, 1.9)},
    "bike_sport": {"path": "res://assets/models/sport-motorcycle.glb", "scale": 1.0, "flip": true, "collider": Vector3(0.6, 1.1, 1.9)},
    "bike_touring": {"path": "res://assets/models/touring-motorcycle.glb", "scale": 1.0, "flip": true, "collider": Vector3(0.6, 1.1, 1.9)},
    "bike_race": {"path": "res://assets/models/race-sport-bike.glb", "scale": 1.0, "flip": true, "collider": Vector3(0.8, 1.2, 2.6)},
    "bike_canopy": {"path": "res://assets/models/future-canopy-bike.glb", "scale": 1.0, "flip": true, "collider": Vector3(0.8, 1.2, 2.6)},
    "family_suv": {"path": "res://assets/models/family-suv.glb", "scale": 1.0, "flip": true, "collider": Vector3(2.2, 1.9, 5.0)},
    "coupe_suv": {"path": "res://assets/models/coupe-suv.glb", "scale": 1.0, "flip": true, "collider": Vector3(2.2, 1.75, 4.9)},
    "three_suv": {"path": "res://assets/models/three-row-suv.glb", "scale": 1.0, "flip": true, "collider": Vector3(2.2, 1.8, 5.2)},
    "pickup": {"path": "res://assets/models/sport-pickup.glb", "scale": 1.0, "flip": true, "collider": Vector3(2.2, 1.85, 5.6)},
    "aa_tank": {"path": "res://assets/models/anti-aircraft-tank.glb", "scale": 1.0, "flip": true, "collider": Vector3(3.4, 2.8, 6.6)},
    "cannon": {"path": "res://assets/models/self-propelled-cannon.glb", "scale": 1.0, "flip": true, "collider": Vector3(3.7, 3.0, 9.0)},
    "dog_trike": {"path": "res://assets/models/dog-carrier-trike.glb", "scale": 1.0, "flip": true, "collider": Vector3(0.95, 1.0, 2.3)},
    "humvee": {"path": "res://assets/models/vehicle_humvee.glb", "scale": 1.0, "flip": true, "collider": Vector3(2.5, 2.2, 4.7)},
    "truck": {"path": "res://assets/models/vehicle_truck.glb", "scale": 0.37, "flip": true, "collider": Vector3(4.0, 3.3, 7.5)},
}
const RICKSHAW_COLORS := [Color(0.95, 0.8, 0.1), Color(0.1, 0.5, 0.2), Color(0.15, 0.3, 0.7)]

const SHADER := """
shader_type spatial;
uniform vec3 base_color : source_color = vec3(0.8, 0.75, 0.65);
uniform float half_h = 6.0;
uniform float brick = 0.0;
uniform float use_tex = 0.0;
uniform float tex_scale = 0.4;
uniform float tint = 0.5;
uniform sampler2D wall_tex : source_color, filter_linear_mipmap, repeat_enable;
global uniform float night;
varying vec3 lpos;
varying vec3 lnorm;

float hash21(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
    lpos = VERTEX;
    lnorm = NORMAL;
}

void fragment() {
    vec3 col = base_color;
    float glow = 0.0;
    float yy = lpos.y + half_h;
    float h0 = abs(lnorm.x) > 0.5 ? lpos.z : lpos.x;
    vec3 wt = texture(wall_tex, vec2(h0, yy) * tex_scale).rgb;
    if (abs(lnorm.y) < 0.5) {
        float h = lpos.x;
        if (abs(lnorm.x) > 0.5) {
            h = lpos.z;
        }
        float n = vnoise(vec2(h, yy) * 0.7) * 0.6 + vnoise(vec2(h, yy) * 3.1) * 0.4;
        col *= 0.82 + 0.34 * n;
        if (use_tex > 0.5) {
            col = mix(wt, wt * base_color * 2.0, tint) * (0.9 + 0.2 * n);
        } else if (brick > 0.5) {
            float by = yy / 0.12;
            float brow = floor(by);
            float bx = h / 0.3 + 0.5 * mod(brow, 2.0);
            float mortar = max(step(fract(by), 0.1), step(fract(bx), 0.07));
            col = mix(col * 0.8, vec3(0.72, 0.69, 0.64), mortar * 0.7);
        }
        float fy = yy / 3.2;
        float row = floor(fy);
        float fr = fract(fy);
        float fx = h / 3.0;
        float cell = floor(fx);
        float fc = fract(fx);
        if (row < 0.5) {
            float stripe = step(0.5, fract(yy * 4.0));
            col = vec3(0.4, 0.41, 0.45) * (0.8 + 0.2 * stripe) * (0.85 + 0.3 * n);
        } else {
            float fmask = step(0.2, fc) * step(fc, 0.8) * step(0.25, fr) * step(fr, 0.83);
            float gmask = step(0.26, fc) * step(fc, 0.74) * step(0.31, fr) * step(fr, 0.77);
            float lit = step(0.8, hash21(vec2(cell, row)));
            vec3 gcol = mix(vec3(0.1, 0.14, 0.2), vec3(0.45, 0.55, 0.65), fr);
            gcol = mix(gcol, vec3(0.9, 0.75, 0.45), lit * 0.8);
            col = mix(col, vec3(0.55, 0.55, 0.54), fmask);
            col = mix(col, gcol, gmask);
            glow = gmask * step(0.55, hash21(vec2(cell, row) + 3.7));     // raat ko roshan khirki
            col *= 1.0 - 0.25 * step(fr, 0.07);
        }
        col *= 0.7 + 0.3 * smoothstep(0.0, 4.0, yy);
    } else if (lnorm.y > 0.5) {
        col = vec3(0.35, 0.35, 0.34) * (0.85 + 0.3 * vnoise(lpos.xz * 0.6));
    }
    ALBEDO = col;
    EMISSION = vec3(1.0, 0.68, 0.3) * glow * night * 0.85;
    ROUGHNESS = 0.9;
}
"""

const ROAD_SHADER := """
shader_type spatial;
uniform vec3 base : source_color = vec3(0.13, 0.13, 0.14);
varying vec3 wpos;

float hash21(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
    float n = vnoise(wpos.xz * 0.5) * 0.5 + vnoise(wpos.xz * 2.5) * 0.3 + hash21(floor(wpos.xz * 16.0)) * 0.2;
    ALBEDO = base * (0.7 + 0.6 * n);
    ROUGHNESS = 0.95;
}
"""

const TILE_SHADER := """
shader_type spatial;
uniform vec3 base : source_color = vec3(0.55, 0.54, 0.52);
varying vec3 wpos;

float hash21(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
    vec2 g = wpos.xz / 1.2;
    vec2 f = fract(g);
    float seam = max(step(f.x, 0.04), step(f.y, 0.04));
    float n = vnoise(wpos.xz * 0.8) * 0.5 + hash21(floor(g)) * 0.25 + 0.25;
    vec3 col = base * (0.8 + 0.35 * n);
    col = mix(col, col * 0.6, seam);
    ALBEDO = col;
    ROUGHNESS = 0.9;
}
"""

const DASH_SHADER := """
shader_type spatial;
uniform float use_x = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
    float t = mix(wpos.z, wpos.x, use_x);
    if (fract(t / 6.0) > 0.45) { discard; }
    ALBEDO = vec3(0.95, 0.85, 0.2);
}
"""

var cfg: Dictionary = {}
var lines: Array = []
var spawn := Vector3(0, 0.1, 32.5)

var rng := RandomNumberGenerator.new()
var building_shader: Shader
var black_mat: StandardMaterial3D
var mat_cache: Dictionary = {}
var grid := 185             # shehar kitne block chora (taaq); world har shehar ka set karta hai
var city_id := 0
var floor_lo := 2
var floor_hi := 5
var blocks: Dictionary = {}
var tick_t := 0.0
var shops: Array = []
var still: Array = []       # sakin dabbe jo block banne ke baad jud jate hain
var props: Array = []       # kachra aur thele, ye bhi jud jate hain
const Batch := preload("res://batch.gd")
var palette: Array = []


func _ready() -> void:
    # 1) ek block: apni cheezein bana kar bas
    if cfg.has("block"):
        set_process(false)
        _build_block(cfg["block"])
        _limit_far(self)
        return
    rng.seed = int(cfg["seed"])
    grid = int(cfg.get("grid", grid))
    city_id = int(cfg.get("city_id", 0))
    shops = cfg["shops"]
    palette = cfg["colors"]
    building_shader = Shader.new()
    building_shader.code = SHADER
    black_mat = _mat(Color(0.05, 0.05, 0.05))
    for k in grid + 1:
        lines.append((k - grid / 2.0) * PITCH)
    if bool(cfg.get("world", false)):
        # 2) ye node khud shehar nahi banata: poora mulk banata hai aur gaariyan yahin banti hain
        set_process(false)
        var world: Node3D = WorldScript.new()
        world.set("city_script", get_script())
        add_child(world)
        # missions, dushman aur saman Karachi ke markaz mein hi rahen
        var centre := (grid - 1) / 2
        lines = lines.slice(centre - 2, centre + 4)
        return
    # 3) poora shehar: block aap ke qareeb aane par bante hain
    _stream(to_local(Vector3.ZERO), 100)


func _process(delta: float) -> void:
    tick_t += delta
    if tick_t < 0.05:
        return
    tick_t = 0.0
    var cam := get_viewport().get_camera_3d()
    if cam:
        _stream(to_local(cam.global_position), 1)


func _stream(pos: Vector3, budget: int) -> void:
    var centre := (grid - 1) / 2
    var ci := int(floorf(pos.x / PITCH + 0.5)) + centre
    var cj := int(floorf(pos.z / PITCH + 0.5)) + centre
    for key in blocks.keys():
        if absi(key.x - ci) > KEEP_R or absi(key.y - cj) > KEEP_R:
            blocks[key].queue_free()
            blocks.erase(key)
            break    # baqi agle tick mein, taake jhatka na lage
    for ring in LOAD_R + 1:
        for di in range(-ring, ring + 1):
            for dj in range(-ring, ring + 1):
                var key := Vector2i(ci + di, cj + dj)
                if key.x < 0 or key.x >= grid or key.y < 0 or key.y >= grid or blocks.has(key):
                    continue
                var began := Time.get_ticks_msec()
                blocks[key] = _new_block(key)
                Engine.set_meta("last_build", [Time.get_ticks_msec(), Time.get_ticks_msec() - began])
                budget -= 1
                if budget <= 0:
                    return    # ek baar mein ek block, taake jhatka na lage


func _new_block(key: Vector2i) -> Node3D:
    var b: Node3D = get_script().new()
    var c := cfg.duplicate()
    c["block"] = key
    b.set("cfg", c)
    # materials aur textures sab block mil kar istemal karte hain
    b.set("mat_cache", mat_cache)
    b.set("tex_cache", tex_cache)
    b.set("building_shader", building_shader)
    b.set("black_mat", black_mat)
    b.set("shops", shops)
    b.set("palette", palette)
    b.set("lines", lines)
    b.set("grid", grid)
    b.set("city_id", city_id)
    b.set_meta("streamed", true)
    add_child(b)
    return b


func _build_block(key: Vector2i) -> void:
    var centre := (grid - 1) / 2
    var bx := (key.x - centre) * PITCH
    var bz := (key.y - centre) * PITCH
    rng.seed = hash(Vector3i(int(cfg["seed"]), key.x, key.y))
    var walk_mat: Material = _pbr_mat("concrete_1", 0.35, cfg["sidewalk"], 0.3)
    if walk_mat == null:
        walk_mat = _shader_mat(TILE_SHADER, cfg["sidewalk"])
    var platform := Vector3(BLOCK + 5.0, 0.16, BLOCK + 5.0)
    var kind := Districts.kind(city_id, Districts.zone(key.x - centre, key.y - centre))
    var park_chance := 0.55 if kind == Districts.GARDENS else 0.05
    var spot := key - Vector2i(centre, centre)
    preload("res://daynight.gd").street(self, bx, bz)
    if key.x == centre and key.y == centre:
        _build_plaza()
    elif city_id == 0 and SPECIAL.has(spot):
        _mesh_box(Vector3(bx, 0, bz), platform, walk_mat, null, true)
        _solid(Vector3(bx, 0, bz), platform)
        _special_block(str(SPECIAL[spot]), bx, bz)
    elif city_id == 0 and [Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(2, 2)].has(spot):
        _mesh_box(Vector3(bx, 0, bz), platform, walk_mat, null, true)     # showroom ka khali maidan
        _solid(Vector3(bx, 0, bz), platform)
    elif city_id == 0 and preload("res://hospital.gd").SPOTS.has(spot):
        _mesh_box(Vector3(bx, 0, bz), platform, walk_mat, null, true)
        _solid(Vector3(bx, 0, bz), platform)
        preload("res://hospital.gd").build(self, bx, bz, spot)
    elif preload("res://ghar.gd").wants(city_id, spot, kind, key):
        _mesh_box(Vector3(bx, 0, bz), platform, walk_mat, null, true)
        _solid(Vector3(bx, 0, bz), platform)
        preload("res://ghar.gd").fill(self, bx, bz, city_id, spot, key)
    elif true:    # ghar nahi to park (park_chance ab istemaal nahi)
        _park(bx, bz, platform)
    else:
        _mesh_box(Vector3(bx, 0, bz), platform, walk_mat, null, true)
        _solid(Vector3(bx, 0, bz), platform)
        if kind == Districts.INDUSTRY:
            _industry(bx, bz)
        else:
            match kind:
                Districts.TOWERS:
                    floor_lo = 6
                    floor_hi = 11
                Districts.HOUSES, Districts.GARDENS:
                    floor_lo = 1
                    floor_hi = 2
                Districts.BAZAAR:
                    floor_lo = 2
                    floor_hi = 3
            var edge := BLOCK / 2.0
            var mid := edge - DEPTH / 2.0
            _strip(0, bx - edge, BLOCK, bz - mid, -1.0)
            _strip(0, bx - edge, BLOCK, bz + mid, 1.0)
            _strip(1, bz - edge + DEPTH, BLOCK - 2.0 * DEPTH, bx - mid, -1.0)
            _strip(1, bz - edge + DEPTH, BLOCK - 2.0 * DEPTH, bx + mid, 1.0)
        if kind == Districts.BAZAAR:
            for n in 2:
                _cart(bx - 30.0 + 2.6, bz + rng.randf_range(-20.0, 20.0), 0.0)
    # har block apni baayen aur ooper wali sadak banata hai (kinare wale baqi bhi)
    var half := PITCH / 2.0
    _road(true, bx - half, bz)
    _road(false, bz - half, bx)
    if key.x == grid - 1:
        _road(true, bx + half, bz)
    if key.y == grid - 1:
        _road(false, bz + half, bx)
    _street(bx, bz)
    Batch.boxes(self, still)
    still.clear()
    Batch.boxes(self, props, 130.0)
    props.clear()


# sadak ka ek tukra; along_z: x = line par, z ke rukh
func _road(along_z: bool, line: float, mid: float) -> void:
    var first := get_child_count()
    var road_mat: Material = _pbr_mat("road_2", 0.25, cfg["road"], 0.35)
    if road_mat == null:
        road_mat = _shader_mat(ROAD_SHADER, cfg["road"])
    var key := "dash_x" if not along_z else "dash_z"
    if not mat_cache.has(key):
        var sh := Shader.new()
        sh.code = DASH_SHADER
        var dm := ShaderMaterial.new()
        dm.shader = sh
        dm.set_shader_parameter("use_x", 0.0 if along_z else 1.0)
        mat_cache[key] = dm
    var marks := _mesh_box(Vector3(line, 0.036, mid) if along_z else Vector3(mid, 0.036, line), Vector3.ONE, road_mat, null, true)
    marks.mesh = _road_marks(along_z)
    var cable := _mat(Color(0.05, 0.05, 0.05))
    if along_z:
        _mesh_box(Vector3(line, 0, mid), Vector3(10, 0.06, PITCH), road_mat, null, true)
        _mesh_box(Vector3(line, 0.034, mid), Vector3(0.18, 0.01, PITCH), mat_cache[key], null, true)
    else:
        _mesh_box(Vector3(mid, 0, line), Vector3(PITCH, 0.06, 10), road_mat, null, true)
        _mesh_box(Vector3(mid, 0.034, line), Vector3(PITCH, 0.01, 0.18), mat_cache[key], null, true)
    for o in [-0.8, 0.0, 0.8]:
        if along_z:
            _mesh_box(Vector3(line + 5.4 + o, 7.45, mid), Vector3(0.04, 0.04, PITCH), cable, null, true)
        else:
            _mesh_box(Vector3(mid, 7.45, line + 5.4 + o), Vector3(PITCH, 0.04, 0.04), cable, null, true)
    for i in range(first, get_child_count()):
        still.append(get_child(i))


# saare nishan ek hi mesh mein (har sadak tukre par sirf ek draw, phone par halka)
func _road_marks(along_z: bool) -> Mesh:
    var key := "marks_z" if along_z else "marks_x"
    if mat_cache.has(key):
        return mat_cache[key]
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var half: float = PITCH / 2.0
    for side in [-4.5, 4.5]:
        _mark(st, along_z, side, 0.0, 0.16, PITCH - 20.0)
    for end in [-1.0, 1.0]:
        for i in 8:
            _mark(st, along_z, -4.2 + i * 1.2, end * (half - 7.5), 0.55, 2.4)
    var paint: StandardMaterial3D = _mat(Color(0.86, 0.86, 0.83)).duplicate()
    paint.cull_mode = BaseMaterial3D.CULL_DISABLED
    st.set_material(paint)
    var mesh := st.commit()
    mat_cache[key] = mesh
    return mesh


# ek safed patti: across = sadak ki chaurai mein jagah, at = lambai mein jagah
func _mark(st: SurfaceTool, along_z: bool, across: float, at: float, w: float, length: float) -> void:
    var cx := across if along_z else at
    var cz := at if along_z else across
    var hx := (w if along_z else length) / 2.0
    var hz := (length if along_z else w) / 2.0
    var p := [Vector3(cx - hx, 0, cz - hz), Vector3(cx + hx, 0, cz - hz), Vector3(cx + hx, 0, cz + hz), Vector3(cx - hx, 0, cz + hz)]
    for i in [0, 1, 2, 0, 2, 3]:
        st.set_normal(Vector3.UP)
        st.add_vertex(p[i])


# khambe, darakht, khari gaariyan, kachra, thele aur log
func _street(bx: float, bz: float) -> void:
    var lx := bx - PITCH / 2.0
    var lz := bz - PITCH / 2.0
    for d in [-15.0, 15.0]:
        _pole(lx + 5.4, bz + d, false)
        _pole(bx + d, lz + 5.4, true)
    for side in [-1.0, 1.0]:
        if rng.randf() < 0.7:
            _tree(lx + side * 6.5, bz + rng.randf_range(-8.0, 8.0))
        if rng.randf() < 0.7:
            _tree(bx + rng.randf_range(-8.0, 8.0), lz + side * 6.5)
    var traffic: float = cfg["traffic"]
    for orient in 2:
        if rng.randf() < 0.4 * traffic:
            _parked(orient, lx if orient == 0 else lz, (bz if orient == 0 else bx) + rng.randf_range(-20.0, 20.0))
    for n in 3:
        var off := rng.randf_range(5.3, 7.2) * (1.0 if rng.randf() < 0.5 else -1.0)
        var along := rng.randf_range(-25.0, 25.0)
        if rng.randf() < 0.5:
            _trash(lx + off, bz + along)
        else:
            _trash(bx + along, lz + off)
    if rng.randf() < 0.35:
        var off2 := 5.6 if rng.randf() < 0.5 else -5.6
        var along2 := rng.randf_range(-18.0, 18.0)
        if rng.randf() < 0.5:
            _cart(lx + off2, bz + along2, 0.0)
        else:
            _cart(bx + along2, lz + off2, PI / 2.0)
    for orient in 2:
        var side := 1.0 if rng.randf() < 0.5 else -1.0
        var p: Node3D = PedScript.new()
        var mid := bz if orient == 0 else bx
        p.set("orient", orient)
        p.set("line_c", (lx if orient == 0 else lz) + side * 7.0)
        p.set("lo", mid - 30.0)
        p.set("hi", mid + 30.0)
        p.set("t", mid + rng.randf_range(-30.0, 30.0))
        p.set("dir", 1.0 if rng.randf() < 0.5 else -1.0)
        p.set("seed_v", rng.randi() % 100000)
        add_child(p)
    _bus_stop(lx, bz)


# [file, sadak ke saath chaurai]
const SHELTERS := [["brick-bus-shelter", 3.9], ["wooden-bus-shelter", 3.7], ["bus-shelter-with-light-box", 4.4], ["double-bus-shelter", 8.0]]


# sadak ke kinare kabhi shelter, kabhi sirf stop ka khamba
func _bus_stop(lx: float, bz: float) -> void:
    var roll := rng.randf()
    if roll < 0.18:
        var pick: Array = SHELTERS[rng.randi() % SHELTERS.size()]
        var at := Vector3(lx + 6.3, 0.08, bz + 21.0)
        var shelter := _prop(str(pick[0]), at, false)
        if shelter:
            shelter.rotation.y = -PI / 2.0      # khula rukh sadak ki taraf
            _solid(at + Vector3(0.95, 1.2, 0), Vector3(0.25, 2.4, float(pick[1]) - 0.6))
    elif roll < 0.30:
        var pole := _prop("bus-stop-sign-pole", Vector3(lx + 5.6, 0.08, bz + 21.0), false)
        if pole:
            pole.rotation.y = -PI / 2.0


# karkhane: chhat wale godown, chimni aur container
func _industry(bx: float, bz: float) -> void:
    var shed := _mat(Color(0.45, 0.46, 0.48))
    var rust := _mat(Color(0.5, 0.28, 0.16))
    for s in [-1.0, 1.0]:
        var pos := Vector3(bx, 3.0, bz + s * 14.0)
        _mesh_box(pos, Vector3(40.0, 6.0, 14.0), shed)
        _solid(pos, Vector3(40.0, 6.0, 14.0))
        _mesh_box(pos + Vector3(0, 3.2, 0), Vector3(41.0, 0.4, 15.0), rust, null, true)
    _cyl(Vector3(bx + 17.0, 9.0, bz), 1.0, 1.4, 18.0, Color(0.55, 0.3, 0.22), 10)
    _solid(Vector3(bx + 17.0, 2.0, bz), Vector3(2.6, 4.0, 2.6))
    for n in 3:
        var cp := Vector3(bx - 16.0 + n * 9.0, 1.4, bz + rng.randf_range(-2.0, 2.0))
        _mesh_box(cp, Vector3(6.0, 2.6, 2.5), _mat(palette[rng.randi() % palette.size()]))
        _solid(cp, Vector3(6.0, 2.6, 2.5))


func _park(bx: float, bz: float, platform: Vector3) -> void:
    var grass := _mat(Color(0.22, 0.38, 0.16))
    _mesh_box(Vector3(bx, 0, bz), platform, grass, null, true)
    _solid(Vector3(bx, 0, bz), platform)
    preload("res://park.gd").build(self, bx, bz)
    for n in 30:
        var x := rng.randf_range(-22.0, 22.0)
        var z := rng.randf_range(-22.0, 22.0)
        # darakht raaston par na ugein
        var on_path := absf(x) < 3.5 or absf(z) < 3.5 or (absf(absf(x) - 12.0) < 3.5 and absf(z) < 15.0) \
            or (absf(absf(z) - 12.0) < 3.5 and absf(x) < 15.0)
        if not on_path:
            _tree(bx + x, bz + z)


func _parked(orient: int, line: float, along: float) -> void:
    var offs := [3.8, 4.1, 4.4, 4.6]
    var kind := rng.randi() % 3
    if rng.randf() < 0.06:
        kind = 3
    var off: float = offs[kind] * (1.0 if rng.randf() < 0.5 else -1.0)
    var pos := Vector3(line + off, 0.03, along) if orient == 0 else Vector3(along, 0.03, line + off)
    var rot := 0.0 if orient == 0 else PI / 2.0
    var spot_key := "%d:%d:%d" % [city_id, roundi(pos.x), roundi(pos.z)]
    match kind:
        0:
            _make_car(pos, rot)
        1:
            _make_car(pos, rot)
        2:
            _make_bike(pos, rot)
        _:
            var k := "supercar" if rng.randf() < 0.3 else "humvee"
            if not _make_model_vehicle(k, pos, rot):
                _make_car(pos, rot)
    # jo khari gaari aap le ja chuke, wo yahan dobara na bane
    if Engine.get_meta("li_hui", {}).has(spot_key):
        last_vehicle.queue_free()
    else:
        last_vehicle.set_meta("spot", spot_key)


# Door ki cheezein draw na hon (FPS bachane ke liye). Lambi sadkein, deewarein,
# pahar aur beech ka plaza hamesha dikhte hain.
func _limit_far(n: Node) -> void:
    for ch in n.get_children():
        if ch is CharacterBody3D or ch.get_script() == PedScript:
            continue
        var g := ch as GeometryInstance3D
        if g:
            var p := to_local(g.global_position)
            var sz := g.get_aabb().size
            var big := maxf(sz.x, maxf(sz.y, sz.z))
            var dist := 0.0
            if g is Label3D:
                dist = 70.0
            elif big < 2.0:
                dist = 80.0
            elif big < 9.0:
                dist = 140.0
            elif big < 18.0:
                dist = 175.0
            if absf(p.x) < 26.0 and absf(p.z) < 26.0:
                dist = 0.0
            if dist > 0.0:
                g.visibility_range_end = dist
                g.visibility_range_end_margin = 6.0
        _limit_far(ch)


func _mat(color: Color) -> StandardMaterial3D:
    if mat_cache.has(color):
        return mat_cache[color]
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = 1.0
    mat_cache[color] = m
    return m


var tex_cache: Dictionary = {}
var last_vehicle: Node3D


func _tex(tname: String) -> Texture2D:
    if tex_cache.has(tname):
        return tex_cache[tname]
    var path := "res://assets/tex/" + tname + ".jpg"
    var t: Texture2D = null
    if ResourceLoader.exists(path):
        t = load(path) as Texture2D
    tex_cache[tname] = t
    return t


func _pbr_mat(tname: String, scale: float, tint: Color, tint_amt: float) -> StandardMaterial3D:
    var key := "pbr_" + tname + str(scale) + str(tint)
    if mat_cache.has(key):
        return mat_cache[key]
    var d := _tex(tname + "_diff")
    if d == null:
        return null
    var m := StandardMaterial3D.new()
    m.albedo_texture = d
    m.albedo_color = Color.WHITE.lerp(tint, tint_amt)
    var n := _tex(tname + "_nor")
    if n != null:
        m.normal_enabled = true
        m.normal_texture = n
    var r := _tex(tname + "_rough")
    if r != null:
        m.roughness_texture = r
    m.roughness = 1.0
    m.uv1_triplanar = true
    m.uv1_world_triplanar = true
    m.uv1_scale = Vector3(scale, scale, scale)
    mat_cache[key] = m
    return m


func _shader_mat(code: String, color: Color) -> ShaderMaterial:
    var key := code.hash()
    var ck := str(key) + str(color)
    if mat_cache.has(ck):
        return mat_cache[ck]
    var sh := Shader.new()
    sh.code = code
    var m := ShaderMaterial.new()
    m.shader = sh
    m.set_shader_parameter("base", color)
    mat_cache[ck] = m
    return m


func _tmat(tname: String, tint: Color, scale: float, fallback: Color) -> StandardMaterial3D:
    var key := "tm_" + tname + str(tint) + str(scale)
    if mat_cache.has(key):
        return mat_cache[key]
    var d := _tex(tname)
    if d == null:
        return _mat(fallback)
    var m := StandardMaterial3D.new()
    m.albedo_texture = d
    m.albedo_color = tint
    m.roughness = 0.85
    m.uv1_triplanar = true
    m.uv1_scale = Vector3(scale, scale, scale)
    mat_cache[key] = m
    return m


func _lm(c: Color) -> StandardMaterial3D:
    return _tmat("concrete_3_diff", Color.WHITE.lerp(c, 0.8), 0.3, c)


func _plaza_mat() -> Material:
    var m: Material = _pbr_mat("tile_2", 0.3, cfg["plaza"], 0.12)
    if m == null:
        m = _shader_mat(TILE_SHADER, cfg["plaza"])
    return m


func _near_road(t: float) -> bool:
    for i in lines.size():
        var c: float = lines[i]
        if absf(t - c) < 10.5:
            return true
    return false


func _mesh_box(pos: Vector3, size: Vector3, mat: Material, parent: Node3D = null, no_shadow: bool = false) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    bm.material = mat
    mi.mesh = bm
    mi.position = pos
    if no_shadow:
        mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    if parent:
        parent.add_child(mi)
    else:
        add_child(mi)
    return mi


func _solid(pos: Vector3, size: Vector3) -> void:
    var body := StaticBody3D.new()
    body.position = pos
    var cs := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = size
    cs.shape = bs
    body.add_child(cs)
    add_child(body)


func _cyl(pos: Vector3, top_r: float, bot_r: float, h: float, color: Color, segs: int = 16) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var cm := CylinderMesh.new()
    cm.top_radius = top_r
    cm.bottom_radius = bot_r
    cm.height = h
    cm.radial_segments = segs
    cm.material = _mat(color)
    mi.mesh = cm
    mi.position = pos
    add_child(mi)
    return mi


func _dome(pos: Vector3, r: float, color: Color) -> void:
    var mi := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = r
    sm.height = r * 2.0
    sm.radial_segments = 20
    sm.rings = 10
    sm.material = _mat(color)
    mi.mesh = sm
    mi.position = pos
    add_child(mi)


# ---------------------------------------------------------------- roads

# ---------------------------------------------------------------- blocks

func _strip(axis: int, start: float, length: float, across: float, outward: float) -> void:
    var p := start
    var stop := start + length
    while p < stop - 1.0:
        var w := rng.randf_range(10.0, 16.0)
        if p + w > stop or stop - (p + w) < 6.0:
            w = stop - p
        var floors := rng.randi_range(floor_lo, floor_hi)
        var h := floors * 3.2 + 0.4
        var mid := p + w / 2.0
        var size: Vector3
        var pos: Vector3
        if axis == 0:
            size = Vector3(w, h, DEPTH)
            pos = Vector3(mid, h / 2.0, across)
        else:
            size = Vector3(DEPTH, h, w)
            pos = Vector3(across, h / 2.0, mid)
        var mat := ShaderMaterial.new()
        mat.shader = building_shader
        mat.set_shader_parameter("base_color", palette[rng.randi() % palette.size()])
        mat.set_shader_parameter("half_h", h / 2.0)
        var is_brick := rng.randf() < float(cfg.get("brick", 0.4))
        mat.set_shader_parameter("brick", 1.0 if is_brick else 0.0)
        var pick := int(absf(pos.x * 7.0 + pos.z * 13.0)) % (4 if is_brick else 2)
        var wall := _tex(("brick_%d" if is_brick else "concrete_%d") % (pick + (1 if is_brick else 2)) + "_diff")
        if wall != null:
            mat.set_shader_parameter("wall_tex", wall)
            mat.set_shader_parameter("use_tex", 1.0)
            mat.set_shader_parameter("tex_scale", (0.7 if pick == 2 else 0.5) if is_brick else 0.35)
            mat.set_shader_parameter("tint", 0.25 if is_brick else 0.6)
        _mesh_box(pos, size, mat)
        _solid(pos, size)
        _add_sign(axis, outward, across, mid, w)
        if rng.randf() < 0.55:
            var tx := pos.x + rng.randf_range(-1.5, 1.5) if axis == 0 else pos.x + rng.randf_range(-2.0, 2.0)
            var tz := pos.z + rng.randf_range(-2.0, 2.0) if axis == 0 else pos.z + rng.randf_range(-1.5, 1.5)
            var tank := _cyl(Vector3(tx, h + 0.6, tz), 0.6, 0.6, 1.2, Color(0.08, 0.09, 0.1), 10)
            tank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        p += w


func _add_sign(axis: int, outward: float, across: float, mid: float, w: float) -> void:
    var face := across + outward * (DEPTH / 2.0)
    var col := Color.from_hsv(rng.randf(), 0.7, 0.9)
    var plate_pos: Vector3
    var plate_size: Vector3
    var label_pos: Vector3
    var rot: float
    if axis == 0:
        plate_pos = Vector3(mid, 3.55, face + outward * 0.15)
        plate_size = Vector3(w * 0.8, 0.8, 0.3)
        label_pos = Vector3(mid, 3.55, face + outward * 0.32)
        rot = 180.0 if outward < 0.0 else 0.0
    else:
        plate_pos = Vector3(face + outward * 0.15, 3.55, mid)
        plate_size = Vector3(0.3, 0.8, w * 0.8)
        label_pos = Vector3(face + outward * 0.32, 3.55, mid)
        rot = -90.0 if outward < 0.0 else 90.0
    _mesh_box(plate_pos, plate_size, _mat(col), null, true)
    var awn_cols := [Color(0.72, 0.22, 0.18), Color(0.8, 0.7, 0.5), Color(0.2, 0.5, 0.5), Color(0.35, 0.3, 0.28)]
    var awn_c: Color = awn_cols[int(absf(mid * 3.0 + across)) % awn_cols.size()]
    if axis == 0:
        var aw := _mesh_box(Vector3(mid, 3.0, face + outward * 0.7), Vector3(w * 0.8, 0.05, 1.4), _mat(awn_c), null, true)
        aw.rotation_degrees.x = 12.0 * outward
    else:
        var aw2 := _mesh_box(Vector3(face + outward * 0.7, 3.0, mid), Vector3(1.4, 0.05, w * 0.8), _mat(awn_c), null, true)
        aw2.rotation_degrees.z = -12.0 * outward
    var label := Label3D.new()
    label.text = shops[rng.randi() % shops.size()]
    label.add_to_group("dukan")
    label.font_size = 64
    label.pixel_size = 0.01
    label.outline_size = 10
    label.position = label_pos
    label.rotation_degrees = Vector3(0, rot, 0)
    add_child(label)


# ---------------------------------------------------------------- poles, trees

func _pole(x: float, z: float, along_x: bool) -> void:
    var first := get_child_count()
    var wood := _mat(Color(0.25, 0.2, 0.15))
    _mesh_box(Vector3(x, 4.0, z), Vector3(0.25, 8.0, 0.25), wood)
    var arm := Vector3(0.15, 0.15, 2.0) if along_x else Vector3(2.0, 0.15, 0.15)
    _mesh_box(Vector3(x, 7.4, z), arm, wood, null, true)
    _solid(Vector3(x, 4.0, z), Vector3(0.25, 8.0, 0.25))
    for i in range(first, get_child_count()):
        still.append(get_child(i))


# Darakht: GitHub build mein ci_trees.sh se aate hain (Quaternius, CC0).
# Har model ek hi baar load hota hai, sab copies usi mesh/texture ko share karti hain.
# File na mile to purana ball wala darakht banta hai.
const TREE_DIR := "res://assets/models/"


func _tree(x: float, z: float) -> void:
    _solid(Vector3(x, 1.5, z), Vector3(0.3, 3.0, 0.3))
    var h: int = absi(hash(Vector2i(roundi(x * 10.0), roundi(z * 10.0))))
    var file := "tree_a" if h % 2 == 0 else "tree_b"
    if h % 10 == 0:
        file = "tree_red"
    elif str(cfg.get("name", "")) == "Islamabad" and h % 3 != 0:
        file = "tree_pine"
    var height := 5.0 + float(h % 100) / 100.0 * 1.5
    if not _plant(file, Vector3(x, 0.0, z), height, h):
        _old_tree(x, z)
        return
    if h % 4 == 0:
        _plant("bush_flower", Vector3(x + 0.9, 0.0, z + 0.6), 0.9, h)


func _plant(file: String, pos: Vector3, height: float, h: int) -> bool:
    var path := TREE_DIR + file + ".glb"
    if not ResourceLoader.exists(path):
        return false
    var scene: PackedScene = Batch.scene(path)
    if scene == null:
        return false
    var inst := scene.instantiate() as Node3D
    var box := _plant_box(inst, Transform3D.IDENTITY)
    if box.size.y <= 0.01:
        inst.free()
        return false
    var k := height / box.size.y
    var holder := Node3D.new()
    holder.position = pos
    holder.rotation.y = float(h % 628) / 100.0
    inst.scale *= k
    inst.position.y = -box.position.y * k
    holder.add_child(inst)
    add_child(holder)
    Batch.model(inst, "tree_" + file, 120.0)
    _prop_setup(inst, false)
    return true


func _plant_box(n: Node, xf: Transform3D) -> AABB:
    var out := AABB()
    if n is Node3D:
        xf = xf * (n as Node3D).transform
    if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
        out = xf * (n as MeshInstance3D).mesh.get_aabb()
    for ch in n.get_children():
        var sub := _plant_box(ch, xf)
        if sub.size != Vector3.ZERO:
            out = sub if out.size == Vector3.ZERO else out.merge(sub)
    return out


func _old_tree(x: float, z: float) -> void:
    var trunk := _tmat("bark_diff", Color.WHITE, 0.9, Color(0.3, 0.2, 0.12))
    var leaf := _tmat("leaf_diff", cfg["leaf"], 0.8, cfg["leaf"])
    _mesh_box(Vector3(x, 1.5, z), Vector3(0.3, 3.0, 0.3), trunk)
    var crown := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 1.4
    sm.height = 2.8
    sm.radial_segments = 12
    sm.rings = 6
    sm.material = leaf
    crown.mesh = sm
    crown.position = Vector3(x, 4.2, z)
    add_child(crown)


# ---------------------------------------------------------------- vehicles

func _vehicle_body(pos: Vector3, size: Vector3, rot: float) -> CharacterBody3D:
    var body := CharacterBody3D.new()
    body.set_script(VehicleScript)
    body.set_meta("size", size)
    body.position = pos
    body.rotation.y = rot
    var cs := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = size
    cs.shape = bs
    cs.position.y = size.y / 2.0
    body.add_child(cs)
    add_child(body)
    last_vehicle = body
    return body


# takkar ka dabba nazar aane wale model ke barabar (beech mein faasla na rahe)
func _fit_collider(body: Node3D, model: Node3D) -> void:
    var size: Vector3 = body.get_meta("size")
    if size.x < 1.0:
        return
    var box := AABB()
    var first := true
    for n in model.find_children("*", "MeshInstance3D", true, false):
        var mi := n as MeshInstance3D
        var xf := mi.transform
        var up := mi.get_parent()
        while up != body and up is Node3D:
            xf = (up as Node3D).transform * xf
            up = up.get_parent()
        var a: AABB = xf * mi.get_aabb()
        box = a if first else box.merge(a)
        first = false
    # ajeeb naap ho to purana dabba hi rehne do
    if first or box.size.x < size.x * 0.6 or box.size.x > size.x * 1.15 or box.size.z < size.z * 0.6 or box.size.z > size.z * 1.15:
        return
    var cs := body.get_child(0) as CollisionShape3D
    var bs := BoxShape3D.new()
    bs.size = Vector3(box.size.x, size.y, box.size.z)
    cs.shape = bs
    cs.position = Vector3(box.get_center().x, size.y / 2.0, box.get_center().z)


func _wheel(parent: Node3D, pos: Vector3, r: float, wd: float) -> void:
    var mi := MeshInstance3D.new()
    var cm := CylinderMesh.new()
    cm.top_radius = r
    cm.bottom_radius = r
    cm.height = wd
    cm.radial_segments = 12
    cm.material = black_mat
    mi.mesh = cm
    mi.rotation_degrees = Vector3(0, 0, 90)
    mi.position = pos
    parent.add_child(mi)


func _glass() -> StandardMaterial3D:
    if mat_cache.has("glass"):
        return mat_cache["glass"]
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(0.07, 0.1, 0.13, 0.45)
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.roughness = 0.15
    m.metallic = 0.4
    mat_cache["glass"] = m
    return m


func _lamp(color: Color) -> StandardMaterial3D:
    var key := "lamp" + str(color)
    if mat_cache.has(key):
        return mat_cache[key]
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat_cache[key] = m
    return m


func _tilt(mi: MeshInstance3D, deg_x: float) -> void:
    mi.rotation_degrees.x = deg_x


func _plate_label(parent: Node3D, pos: Vector3, text: String, facing_back: bool) -> void:
    var l := Label3D.new()
    l.text = text
    l.font_size = 40
    l.pixel_size = 0.004
    l.outline_size = 0
    l.modulate = Color(0.05, 0.05, 0.05)
    l.position = pos
    l.shaded = false
    if not facing_back:
        l.rotation_degrees = Vector3(0, 180, 0)
    parent.add_child(l)


# bari gaariyan: model sirf ek dafa memory mein aata hai, har gaari usi ko istemaal karti hai
const BIG_CARS := ["family_suv", "coupe_suv", "three_suv", "pickup"]
const BIG_CHANCE := 0.18      # har 100 mein se taqreeban 18, zyada hon to phone atakta hai


func _make_car(pos: Vector3, rot: float) -> void:
    if rng.randf() < BIG_CHANCE and _make_model_vehicle(BIG_CARS[rng.randi() % BIG_CARS.size()], pos, rot):
        return
    if preload("res://sedan.gd").make(self, pos, rot):
        return
    # Suzuki Mehran style hatchback. Front is -Z.
    var body := _vehicle_body(pos, Vector3(1.9, 1.5, 4.2), rot)
    var car_c: Color = CAR_COLORS[rng.randi() % CAR_COLORS.size()]
    var cm := _tmat("metal_diff", car_c, 0.6, car_c)
    var trim := _mat(Color(0.07, 0.07, 0.08))
    _mesh_box(Vector3(0, 0.62, 0), Vector3(1.55, 0.55, 3.5), cm, body)
    _mesh_box(Vector3(0, 0.95, -1.2), Vector3(1.5, 0.1, 1.0), cm, body)
    _mesh_box(Vector3(0, 1.22, 0.3), Vector3(1.45, 0.62, 1.9), cm, body)
    var ws := _mesh_box(Vector3(0, 1.22, -0.78), Vector3(1.38, 0.06, 0.8), _glass(), body, true)
    _tilt(ws, 40.0)
    var rw := _mesh_box(Vector3(0, 1.22, 1.35), Vector3(1.38, 0.06, 0.7), _glass(), body, true)
    _tilt(rw, -40.0)
    _mesh_box(Vector3(0, 1.26, 0.3), Vector3(1.485, 0.32, 1.6), _glass(), body, true)
    _mesh_box(Vector3(0, 0.42, -1.76), Vector3(1.62, 0.22, 0.14), trim, body)
    _mesh_box(Vector3(0, 0.42, 1.76), Vector3(1.62, 0.22, 0.14), trim, body)
    _mesh_box(Vector3(0, 0.7, -1.76), Vector3(0.7, 0.14, 0.04), trim, body, true)
    for sx in [-0.52, 0.52]:
        _mesh_box(Vector3(sx, 0.76, -1.76), Vector3(0.3, 0.16, 0.05), _lamp(Color(0.95, 0.92, 0.75)), body, true)
        _mesh_box(Vector3(sx, 0.78, 1.76), Vector3(0.26, 0.14, 0.05), _lamp(Color(0.8, 0.08, 0.06)), body, true)
    _mesh_box(Vector3(0, 0.42, -1.84), Vector3(0.46, 0.12, 0.02), _mat(Color(0.9, 0.9, 0.85)), body, true)
    for sx in [-0.78, 0.78]:
        for sz in [-1.1, 1.1]:
            _wheel(body, Vector3(sx, 0.31, sz), 0.31, 0.2)


func _make_model_vehicle(key: String, pos: Vector3, rot: float) -> bool:
    var info: Dictionary = VEHICLE_MODELS[key]
    var path: String = info["path"]
    if not ResourceLoader.exists(path):
        return false
    var scene := load(path) as PackedScene
    if scene == null:
        return false
    var inst := scene.instantiate() as Node3D
    if inst == null:
        return false
    var csize: Vector3 = info["collider"]
    var body := _vehicle_body(pos, csize, rot)
    body.set_meta("model_key", key)
    var s: float = info["scale"]
    inst.scale = Vector3.ONE * s
    if info["flip"]:
        inst.rotation.y = PI
    if key != "supercar":
        _strip_junk(inst)
        _hide_far_copies(inst)
    body.add_child(inst)
    _fit_collider(body, inst)
    if key == "supercar":
        _setup_lods(inst)
        preload("res://sedan.gd").repaint(inst, rng)
    _limit_view(inst, 55.0 if Engine.get_meta("fast", true) else 90.0)
    _shine(inst)
    if key in BIG_CARS:
        _dress_big(body, inst, csize)
    if key == "supercar":
        var anim = preload("res://car_anim.gd").new()
        anim.setup(inst)
        body.add_child(anim)
        body.set("max_speed", 34.0)
        body.set("accel", 14.0)
        body.set("brake", 30.0)
    return true


# bari SUV: rang, ghoomte pahiye, aur bohat door se sada dabba (sedan wala hi nizaam, zoom ke saath)
func _dress_big(body: Node3D, inst: Node3D, csize: Vector3) -> void:
    var sedan := preload("res://sedan.gd")
    var looks: Array = sedan.LOOKS
    var color: Color = looks[rng.randi() % 6][0]
    var paint: StandardMaterial3D = sedan._paint(color)
    _near_big(inst, paint, sedan.near_dist())
    sedan._far_box(body, Vector3(0, 0.75, 0), Vector3(csize.x - 0.3, 0.75, csize.z - 0.2), paint)
    sedan._far_box(body, Vector3(0, 1.4, 0.3), Vector3(csize.x - 0.5, 0.6, csize.z * 0.55), paint)
    var spinner = load("res://sedan.gd").new()
    spinner.call("_find", inst)
    body.add_child(spinner)


func _near_big(n: Node, paint: Material, near: float) -> void:
    var mi := n as MeshInstance3D
    if mi and mi.mesh:
        for s in mi.mesh.get_surface_count():
            var m := mi.mesh.surface_get_material(s)
            if m and m.resource_name.begins_with("Paint"):
                mi.set_surface_override_material(s, paint)
    var g := n as GeometryInstance3D
    if g:
        g.visibility_range_end = near
        g.set_meta("lod", true)
        g.add_to_group("sedan_near")
    for ch in n.get_children():
        _near_big(ch, paint, near)


# gaari ke paint par aasman ki chamak
func _shine(n: Node) -> void:
    var mi := n as MeshInstance3D
    if mi and mi.mesh:
        for s in mi.mesh.get_surface_count():
            var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
            if m and m.resource_name.begins_with("Paint"):
                m.metallic = 0.6
                m.roughness = 0.18
    for ch in n.get_children():
        _shine(ch)


# Model mein teen detail level hain: qareeb wala sirf qareeb dikhana
func _setup_lods(n: Node) -> void:
    var nm := str(n.name)
    if nm.begins_with("COL_"):
        n.queue_free()
        return
    # sirf poori detail wala model dikhao (teeno ek doosre par na banen)
    if n is GeometryInstance3D and (nm.ends_with("LOD1") or nm.ends_with("LOD2")) and n.get_child_count() == 0:
        (n as GeometryInstance3D).visible = false
    for ch in n.get_children():
        _setup_lods(ch)


func _limit_view(n: Node, dist: float) -> void:
    var g := n as GeometryInstance3D
    if g:
        g.visibility_range_end = dist
        g.visibility_range_end_margin = 5.0
    for ch in n.get_children():
        _limit_view(ch, dist)


func _make_rickshaw(pos: Vector3, rot: float) -> void:
    # Auto rickshaw: green body, yellow header, black hood. Front is -Z.
    var body := _vehicle_body(pos, Vector3(1.3, 2.0, 2.6), rot)
    var rick_c: Color = RICKSHAW_COLORS[rng.randi() % RICKSHAW_COLORS.size()]
    var top_c := Color(0.86, 0.66, 0.06)
    if rick_c.r > 0.5 and rick_c.g > 0.5:
        top_c = Color(0.0, 0.33, 0.14)
    var cm := _tmat("metal_diff", rick_c, 0.6, rick_c)
    var tm := _tmat("metal_diff", top_c, 0.6, top_c)
    var black := _mat(Color(0.06, 0.06, 0.06))
    var gray := _mat(Color(0.45, 0.45, 0.47))
    _mesh_box(Vector3(0, 0.62, 0.15), Vector3(1.15, 0.62, 2.1), cm, body)
    _mesh_box(Vector3(0, 0.78, -1.1), Vector3(0.85, 0.7, 0.5), cm, body)
    _mesh_box(Vector3(0, 0.55, 0.15), Vector3(1.17, 0.06, 1.4), _mat(Color(0.1, 0.3, 0.8)), body, true)
    var ws := _mesh_box(Vector3(0, 1.45, -0.98), Vector3(0.95, 0.75, 0.05), _glass(), body, true)
    _tilt(ws, 18.0)
    _mesh_box(Vector3(0, 1.95, -0.9), Vector3(1.05, 0.16, 0.45), tm, body)
    _mesh_box(Vector3(0, 2.0, 0.3), Vector3(1.25, 0.08, 1.95), black, body)
    for sx in [-0.56, 0.56]:
        _mesh_box(Vector3(sx, 1.45, -0.8), Vector3(0.05, 1.0, 0.05), gray, body, true)
        _mesh_box(Vector3(sx, 1.45, 1.1), Vector3(0.05, 1.0, 0.05), gray, body, true)
    _mesh_box(Vector3(0, 1.45, 1.15), Vector3(1.15, 0.9, 0.04), _mat(Color(0.15, 0.15, 0.16)), body, true)
    _mesh_box(Vector3(0, 1.0, 0.55), Vector3(0.95, 0.2, 0.5), _mat(Color(0.55, 0.08, 0.08)), body, true)
    _mesh_box(Vector3(0, 1.28, 0.85), Vector3(0.95, 0.45, 0.1), black, body, true)
    _mesh_box(Vector3(0, 0.64, -1.42), Vector3(0.5, 0.1, 0.7), black, body, true)
    _mesh_box(Vector3(0, 0.88, -1.37), Vector3(0.22, 0.12, 0.05), _lamp(Color(0.95, 0.92, 0.75)), body, true)
    _mesh_box(Vector3(0, 0.5, -1.38), Vector3(0.38, 0.18, 0.02), _mat(Color(0.95, 0.55, 0.05)), body, true)
    _plate_label(body, Vector3(0, 0.95, 1.2), "CNG", true)
    _wheel(body, Vector3(0, 0.3, -1.15), 0.3, 0.16)
    _wheel(body, Vector3(-0.6, 0.3, 0.75), 0.3, 0.2)
    _wheel(body, Vector3(0.6, 0.3, 0.75), 0.3, 0.2)


# Karachi markaz ke paas khaas block (markaz se ginti: x = mashriq, y = junoob)
const SPECIAL := {Vector2i(1, 0): "ramp", Vector2i(2, 0): "loop", Vector2i(-1, 0): "army", Vector2i(0, -1): "adda"}


func _special_block(what: String, bx: float, bz: float) -> void:
    match what:
        "ramp":
            # sadak platform ke barabar rahe (warna gaari seedhi se atak jati hai)
            _show_off(_prop("spiral-ramp", Vector3(bx, -0.21, bz), true), "Beacon Flashes")
        "loop":
            var loop := _prop("track-loop", Vector3(bx, -0.21, bz), true)
            _show_off(loop, "Flags Wave")
            if loop:
                loop.add_to_group("loop_track")
        "army":
            _make_model_vehicle("aa_tank", Vector3(bx - 10.0, 0.1, bz), 0.0)
            _make_model_vehicle("cannon", Vector3(bx + 10.0, 0.1, bz), 0.0)
        "rooms":
            _prop("art-deco-bathroom", Vector3(bx - 16.0, 0.09, bz - 10.0), true)
            _prop("formal-dining-room", Vector3(bx, 0.09, bz - 10.0), true)
            _prop("minimal-white-bathroom", Vector3(bx + 16.0, 0.09, bz - 10.0), true)
            _prop("glass-garden-living-room", Vector3(bx - 9.0, 0.09, bz + 10.0), true)
            _prop("garden-conservatory-dining-room", Vector3(bx + 9.0, 0.09, bz + 10.0), true)


# Sajawat / stunt model, chahein to thos (collision) ke saath
func _prop(file: String, pos: Vector3, solid: bool) -> Node3D:
    var path := "res://assets/models/%s.glb" % file
    if not ResourceLoader.exists(path):
        return null
    var inst := Batch.scene(path).instantiate() as Node3D
    inst.position = pos
    _strip_junk(inst)     # add_child se pehle, taaki collision na bane
    add_child(inst)
    _prop_setup(inst, solid)
    return inst


# Model ke andar ke hare collision dabbe aur demo gaari nikaal do
func _strip_junk(n: Node) -> void:
    for ch in n.get_children():
        var nm := str(ch.name)
        if nm.begins_with("COL_") or nm.begins_with("Puff_") or nm.begins_with("Test_Car"):
            n.remove_child(ch)
            ch.free()
        else:
            _strip_junk(ch)


# CHALAO button ke liye yaad rakho aur ek harkat hamesha chalti rahe
func _show_off(n: Node3D, idle: String) -> void:
    if n == null:
        return
    n.add_to_group("chalao")
    var found := n.find_children("*", "AnimationPlayer", true, false)
    if found.is_empty():
        return
    var ap := found[0] as AnimationPlayer
    if ap.has_animation(idle):
        ap.get_animation(idle).loop_mode = Animation.LOOP_LINEAR
        ap.autoplay = idle
        if ap.is_inside_tree():
            ap.play(idle)


# Kuch models mein ek hi cheez teen bar hai (LOD1, LOD2 = door wali halki naqal).
# Teeno saath banne se phone par teen guna bojh parta tha; sirf asal wala dikhao.
func _hide_far_copies(n: Node) -> bool:
    var nm := str(n.name)
    if n is Node3D and (nm.ends_with("LOD1") or nm.ends_with("LOD2")):
        (n as Node3D).visible = false
        return true
    for ch in n.get_children():
        _hide_far_copies(ch)
    return false


func _prop_setup(n: Node, solid: bool) -> void:
    var far_name := str(n.name)
    if n is Node3D and (far_name.ends_with("LOD1") or far_name.ends_with("LOD2")):
        (n as Node3D).visible = false      # na dikhe, na collision bane
        return
    var mi := n as MeshInstance3D
    if mi:
        mi.visibility_range_end = 120.0
        if solid:
            mi.create_trimesh_collision()
    for ch in n.get_children():
        _prop_setup(ch, solid)


const BIKE_KEYS := ["bike_scooter", "bike_cafe", "bike_street", "bike_enduro", "bike_chopper", "bike_cruiser", "bike_sport", "bike_touring", "bike_race", "bike_canopy"]


func _strip_extras(n: Node) -> void:
    var nm := str(n.name)
    if nm.begins_with("COL_") or nm.begins_with("Puff_"):
        n.queue_free()
        return
    for ch in n.get_children():
        _strip_extras(ch)


func _make_bike(pos: Vector3, rot: float, key: String = "") -> void:
    if key == "":
        key = BIKE_KEYS[rng.randi() % BIKE_KEYS.size()]
    if _make_model_vehicle(key, pos, rot):
        _strip_extras(last_vehicle)
        var stand = preload("res://bike_stand.gd").new()
        stand.setup(last_vehicle)
        last_vehicle.add_child(stand)
        return
    var body := _vehicle_body(pos, Vector3(0.6, 1.1, 1.9), rot)
    var bike_c := Color.from_hsv(rng.randf(), 0.6, 0.6)
    var cm := _tmat("metal_diff", bike_c, 0.8, bike_c)
    _mesh_box(Vector3(0, 0.65, 0), Vector3(0.4, 0.45, 1.3), cm, body)
    _mesh_box(Vector3(0, 0.95, 0.1), Vector3(0.35, 0.12, 0.6), black_mat, body)
    _wheel(body, Vector3(0, 0.3, -0.7), 0.3, 0.15)
    _wheel(body, Vector3(0, 0.3, 0.7), 0.3, 0.15)


# ---------------------------------------------------------------- hand carts

# ---------------------------------------------------------------- trash

# ---------------------------------------------------------------- pedestrians

# ---------------------------------------------------------------- mountains

# ---------------------------------------------------------------- plaza + landmarks

func _build_plaza() -> void:
    var platform := Vector3(BLOCK + 5.0, 0.16, BLOCK + 5.0)
    _mesh_box(Vector3(0, 0, 0), platform, _plaza_mat(), null, true)
    _solid(Vector3(0, 0, 0), platform)
    for sx in [-20.0, 20.0]:
        for sz in [-20.0, 20.0]:
            _tree(sx, sz)
    var lc: Color = cfg["land_col"]
    match str(cfg["landmark"]):
        "clock":
            _lm_clock(lc)
        "minar":
            _lm_minar(lc)
        "mosque":
            _lm_mosque(lc)
        "gate":
            _lm_gate(lc)
        "fountain":
            _lm_fountain(lc)
        "shrine":
            _lm_shrine(lc)


func _lm_clock(c: Color) -> void:
    _mesh_box(Vector3(0, 1.1, 0), Vector3(8, 2, 8), _lm(c))
    _mesh_box(Vector3(0, 11, 0), Vector3(4, 18, 4), _lm(c))
    _mesh_box(Vector3(0, 21.5, 0), Vector3(5.4, 5.4, 5.4), _lm(c.darkened(0.15)))
    var face := _mat(Color(0.95, 0.95, 0.9))
    _mesh_box(Vector3(0, 21.5, 2.75), Vector3(3.6, 3.6, 0.1), face, null, true)
    _mesh_box(Vector3(0, 21.5, -2.75), Vector3(3.6, 3.6, 0.1), face, null, true)
    _mesh_box(Vector3(2.75, 21.5, 0), Vector3(0.1, 3.6, 3.6), face, null, true)
    _mesh_box(Vector3(-2.75, 21.5, 0), Vector3(0.1, 3.6, 3.6), face, null, true)
    var roof := _cyl(Vector3(0, 26.7, 0), 0.0, 3.9, 5.0, c.darkened(0.3), 4)
    roof.rotation_degrees.y = 45.0
    _solid(Vector3(0, 12, 0), Vector3(5, 24, 5))


func _lm_minar(c: Color) -> void:
    _cyl(Vector3(0, 0.9, 0), 5.5, 5.5, 1.6, c.darkened(0.1))
    _cyl(Vector3(0, 17, 0), 2.0, 3.2, 32.0, c)
    _cyl(Vector3(0, 33.2, 0), 2.8, 2.8, 0.8, c.darkened(0.2))
    _dome(Vector3(0, 33.6, 0), 2.4, Color(0.8, 0.7, 0.35))
    _solid(Vector3(0, 17, 0), Vector3(5, 34, 5))


func _lm_mosque(c: Color) -> void:
    _mesh_box(Vector3(0, 5, 0), Vector3(20, 10, 20), _lm(c))
    var roof := _cyl(Vector3(0, 15, 0), 0.0, 14.2, 10.0, c.darkened(0.05), 4)
    roof.rotation_degrees.y = 45.0
    _solid(Vector3(0, 5, 0), Vector3(20, 10, 20))
    for sx in [-13.0, 13.0]:
        for sz in [-13.0, 13.0]:
            _cyl(Vector3(sx, 16, sz), 0.9, 1.1, 32.0, c)
            _cyl(Vector3(sx, 33.5, sz), 0.0, 1.3, 3.0, c.darkened(0.2), 12)
            _solid(Vector3(sx, 16, sz), Vector3(2, 32, 2))


func _lm_gate(c: Color) -> void:
    for sx in [-7.0, 7.0]:
        _mesh_box(Vector3(sx, 7.0, 0), Vector3(4, 14, 4), _lm(c))
        _solid(Vector3(sx, 7.0, 0), Vector3(4, 14, 4))
    _mesh_box(Vector3(0, 15, 0), Vector3(18, 4, 4), _lm(c))
    _solid(Vector3(0, 15, 0), Vector3(18, 4, 4))
    for k in 5:
        _mesh_box(Vector3(-7.2 + k * 3.6, 17.6, 0), Vector3(1.8, 1.2, 4), _lm(c.darkened(0.15)))


func _lm_fountain(c: Color) -> void:
    _cyl(Vector3(0, 0.4, 0), 8.0, 8.0, 0.8, c)
    _cyl(Vector3(0, 0.55, 0), 7.0, 7.0, 0.8, Color(0.25, 0.5, 0.7))
    _cyl(Vector3(0, 3, 0), 0.8, 1.2, 6.0, c)
    _dome(Vector3(0, 6.2, 0), 1.6, c.lightened(0.1))
    _solid(Vector3(0, 1, 0), Vector3(14, 2, 14))


func _lm_shrine(c: Color) -> void:
    var wall := _lm(Color(0.9, 0.85, 0.72))
    _mesh_box(Vector3(0, 4, 0), Vector3(16, 8, 16), wall)
    _mesh_box(Vector3(0, 8.2, 0), Vector3(14, 0.5, 14), _lm(c))
    _dome(Vector3(0, 8.4, 0), 6.0, c)
    _solid(Vector3(0, 4, 0), Vector3(16, 8, 16))
    for sx in [-9.0, 9.0]:
        for sz in [-9.0, 9.0]:
            _mesh_box(Vector3(sx, 5, sz), Vector3(3, 10, 3), wall)
            _dome(Vector3(sx, 10, sz), 2.2, c)
            _solid(Vector3(sx, 5, sz), Vector3(3, 10, 3))


func _cart(x: float, z: float, rot: float) -> void:
    var cloth := _mat(Color(0.7, 0.08, 0.08))
    var wood := _mat(Color(0.35, 0.24, 0.14))
    var fruit_cols := [Color(0.95, 0.75, 0.1), Color(0.9, 0.35, 0.1), Color(0.8, 0.1, 0.1), Color(0.35, 0.6, 0.15)]
    var root := Node3D.new()
    root.position = Vector3(x, 0.16, z)
    root.rotation.y = rot
    add_child(root)
    _mesh_box(Vector3(0, 0.85, 0), Vector3(0.9, 0.08, 1.6), wood, root)
    _mesh_box(Vector3(0, 0.95, 0), Vector3(1.0, 0.04, 1.7), cloth, root, true)
    for sx in [-0.45, 0.45]:
        for sz in [-0.7, 0.7]:
            _mesh_box(Vector3(sx, 0.42, sz), Vector3(0.06, 0.85, 0.06), wood, root, true)
    for k in 14:
        var f := MeshInstance3D.new()
        var sm := SphereMesh.new()
        sm.radius = 0.09
        sm.height = 0.18
        sm.radial_segments = 6
        sm.rings = 3
        sm.material = _mat(fruit_cols[rng.randi() % fruit_cols.size()])
        f.mesh = sm
        f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        f.position = Vector3(rng.randf_range(-0.38, 0.38), 1.06, rng.randf_range(-0.7, 0.7))
        root.add_child(f)
    _wheel(root, Vector3(-0.52, 0.3, 0.0), 0.3, 0.05)
    _wheel(root, Vector3(0.52, 0.3, 0.0), 0.3, 0.05)
    for part in root.get_children():
        props.append(part)
    _solid(Vector3(x, 0.7, z), Vector3(1.1, 1.4, 1.8) if rot == 0.0 else Vector3(1.8, 1.4, 1.1))


func _trash(x: float, z: float) -> void:
    var bag := _mat(Color(0.08, 0.1, 0.08))
    var bag2 := _mat(Color(0.55, 0.5, 0.4))
    for j in rng.randi_range(2, 4):
        var mi := MeshInstance3D.new()
        var sm := SphereMesh.new()
        sm.radius = rng.randf_range(0.2, 0.35)
        sm.height = sm.radius * 1.6
        sm.radial_segments = 8
        sm.rings = 4
        sm.material = bag if rng.randf() < 0.6 else bag2
        mi.mesh = sm
        mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        mi.position = Vector3(x + rng.randf_range(-0.5, 0.5), 0.1 + sm.radius * 0.7, z + rng.randf_range(-0.5, 0.5))
        add_child(mi)
        props.append(mi)
