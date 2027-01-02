extends Node3D

const Layout := preload("res://layout.gd")

const WALK_SPEED := 4.5
const RUN_SPEED := 9.5
const GRAVITY := 20.0
const STICK_RADIUS := 110.0
const STICK_DEAD := 0.12
var stick_origin := Vector2.ZERO    # joystick ka fix markaz
const RUN_RADIUS := 58.0
const PITCH_MIN := -1.5    # neeche dekhna (pao dikhte hain)
const PITCH_MAX := 0.95    # upar dekhna

const Cities := preload("res://cities.gd")
const CityScript := preload("res://city.gd")
const HeroAvatarScript := preload("res://hero_avatar.gd")

const SKY_SHADER := """
shader_type sky;
uniform vec3 top_color : source_color = vec3(0.18, 0.38, 0.75);
uniform vec3 horizon_color : source_color = vec3(0.62, 0.72, 0.82);
uniform vec3 ground_color : source_color = vec3(0.3, 0.4, 0.3);
uniform float cloud_cover = 0.45;
uniform float daylight = 1.0;
uniform float stars = 0.0;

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

void sky() {
    vec3 d = EYEDIR;
    float h = d.y;
    vec3 col;
    if (h > 0.0) {
        col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.45));
        col = mix(col, horizon_color * 1.05, exp(-h * 6.0) * 0.5);
        vec2 uv = d.xz / (h + 0.18) * 1.4;
        float n = vnoise(uv) * 0.55 + vnoise(uv * 2.3) * 0.3 + vnoise(uv * 5.1) * 0.15;
        float c = smoothstep(1.0 - cloud_cover, 1.25 - cloud_cover, n);
        c *= smoothstep(0.0, 0.15, h);
        vec3 ccol = mix(vec3(0.72, 0.75, 0.83), vec3(1.0, 0.98, 0.94), n);
        col = mix(col, ccol * mix(0.1, 1.0, daylight), c * 0.85);
        if (stars > 0.0) {
            vec2 su = d.xz / (h + 0.35) * 190.0;
            float star = step(0.993, hash21(floor(su))) * smoothstep(0.45, 0.1, length(fract(su) - 0.5));
            col += vec3(star * stars * (1.0 - c) * smoothstep(0.03, 0.2, h));
        }
        if (LIGHT0_ENABLED) {
            float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
            col += LIGHT0_COLOR * (pow(s, 600.0) * 3.0 + pow(s, 12.0) * 0.25);
        }
    } else {
        col = mix(horizon_color, ground_color * mix(0.1, 1.0, daylight), clamp(-h * 4.0, 0.0, 1.0));
    }
    COLOR = col;
}
"""

const GROUND_SHADER := """
shader_type spatial;
uniform vec3 col_a : source_color = vec3(0.2, 0.3, 0.16);
uniform vec3 col_b : source_color = vec3(0.24, 0.35, 0.19);
uniform float use_detail = 0.0;
uniform sampler2D detail : source_color, filter_linear_mipmap, repeat_enable;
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
    float n = vnoise(wpos.xz * 0.12) * 0.6 + vnoise(wpos.xz * 0.9) * 0.4;
    float g = hash21(floor(wpos.xz * 5.0));
    float dt = texture(detail, wpos.xz * 0.25).r * 0.6 + texture(detail, wpos.xz * 0.031).r * 0.4;
    float dk = mix(1.0, 0.45 + 0.7 * dt, use_detail);
    ALBEDO = mix(col_a, col_b, n) * (0.85 + 0.3 * g) * dk;
    ROUGHNESS = 1.0;
}
"""

var player: CharacterBody3D
var ground: StaticBody3D
var cam: Camera3D
var cam_pivot: Node3D
var ui: Control
var stick := Vector2.ZERO
var stick_touch := -1
var look_touch := -1
var run_touch := -1
var run_on := false
var driving := false
var cam_yaw := 0.0
var move_yaw := 0.0    # chalne ka rukh: camera ke saath
var cam_pitch := -0.12
var health := 100.0
var dying := false
var stamina := 100.0
var exhausted := false

var env: Environment
var sky_mat: ShaderMaterial
var sun: DirectionalLight3D
var ground_mat: ShaderMaterial
var city: Node3D
var survival: CanvasLayer
var drive: CanvasLayer
var traffic: Node
var economy: CanvasLayer
var showroom: CanvasLayer
var bakery: CanvasLayer
var combat: CanvasLayer
var city_idx := 0
var city_theme: Dictionary = {}    # daynight.gd yahan se shehar ke rang leta hai
var avatar: Node3D


func _ready() -> void:
    Engine.set_meta("world_offset", Vector3.ZERO)   # restart par purana offset na rahe
    Engine.set_meta("li_hui", {})
    _make_world()
    _make_player()
    survival = preload("res://survival.gd").new()
    add_child(survival)
    drive = preload("res://drive.gd").new()
    add_child(drive)
    traffic = preload("res://traffic.gd").new()
    add_child(traffic)
    economy = preload("res://economy.gd").new()
    add_child(economy)
    showroom = preload("res://showroom.gd").new()
    add_child(showroom)
    bakery = preload("res://bakery.gd").new()
    add_child(bakery)
    combat = preload("res://combat.gd").new()
    add_child(combat)
    add_child(preload("res://gun.gd").new())
    _make_ui()
    add_child(preload("res://settings_menu.gd").new())
    add_child(preload("res://build_label.gd").new())
    add_child(preload("res://audio.gd").new())
    add_child(preload("res://touch_buttons.gd").new())
    add_child(preload("res://updater.gd").new())
    add_child(preload("res://friends.gd").new())
    add_child(preload("res://map.gd").new())
    add_child(preload("res://hud.gd").new())
    add_child(preload("res://sit.gd").new())
    add_child(preload("res://weapons_menu.gd").new())
    add_child(preload("res://hospital.gd").new())
    add_child(preload("res://dukan.gd").new())
    add_child(preload("res://car_smoke.gd").new())
    add_child(preload("res://weather.gd").new())
    add_child(preload("res://daynight.gd").new())
    add_child(preload("res://sound.gd").new())
    add_child(preload("res://shauq.gd").new())
    add_child(preload("res://jump.gd").new())
    add_child(preload("res://tank_fire.gd").new())
    add_child(preload("res://race.gd").new())
    add_child(preload("res://calm.gd").new())
    add_child(preload("res://rocket.gd").new())
    add_child(preload("res://thos.gd").new())
    add_child(preload("res://police.gd").new())
    add_child(preload("res://melee.gd").new())
    add_child(preload("res://asar.gd").new())
    add_child(preload("res://paisa.gd").new())
    add_child(preload("res://stunt.gd").new())
    add_child(preload("res://chalao.gd").new())
    add_child(preload("res://taxi.gd").new())
    add_child(preload("res://ambulance.gd").new())
    add_child(preload("res://toll.gd").new())
    add_child(preload("res://mission_menu.gd").new())
    add_child(preload("res://places.gd").new())
    load_city(0)
    add_child(preload("res://intro.gd").new())


func load_city(idx: int) -> void:
    var all: Array = Cities.get_all()
    city_idx = clampi(idx, 0, all.size() - 1)
    var t: Dictionary = all[city_idx]
    if city:
        remove_child(city)
        city.queue_free()
    city = CityScript.new()
    city.set("cfg", t)
    add_child(city)
    _apply_theme(t)
    var spawn: Vector3 = city.get("spawn")
    # har dafa alag sadak par shuru (plaza ke aas paas)
    var line := 27.5 * (1.0 if randf() < 0.5 else -1.0)
    var along := randf_range(-90.0, 90.0)
    player.position = Vector3(line, spawn.y, along) if randf() < 0.5 else Vector3(along, spawn.y, line)
    player.velocity = Vector3.ZERO
    cam_yaw = 0.0
    cam_pitch = -0.12
    var lines: Array = city.get("lines")
    survival.call("respawn", lines, int(t["seed"]) + 1)
    traffic.call("respawn", city, lines, int(t["seed"]) + 4)
    combat.call("respawn", lines, int(t["seed"]) + 2)
    showroom.call("respawn", city, lines)
    bakery.call("respawn", city, lines)
    survival.call("_show_toast", str(t["name"]))


func _apply_theme(t: Dictionary) -> void:
    city_theme = t
    var horizon: Color = t["horizon"]
    sky_mat.set_shader_parameter("top_color", t["sky_top"])
    sky_mat.set_shader_parameter("horizon_color", horizon)
    env.fog_light_color = horizon
    env.fog_density = float(t["fog"]) * 0.7
    env.ambient_light_color = t["ambient"]
    sun.light_color = t["sun_color"]
    sun.rotation_degrees = t["sun_rot"]
    ground_mat.set_shader_parameter("col_a", t["ground_a"])
    ground_mat.set_shader_parameter("col_b", t["ground_b"])


func _make_world() -> void:
    var horizon := Color(0.62, 0.72, 0.82)
    var sky_shader := Shader.new()
    sky_shader.code = SKY_SHADER
    sky_mat = ShaderMaterial.new()
    sky_mat.shader = sky_shader
    sky_mat.set_shader_parameter("top_color", Color(0.18, 0.38, 0.75))
    sky_mat.set_shader_parameter("horizon_color", horizon)
    sky_mat.set_shader_parameter("ground_color", Color(0.3, 0.4, 0.3))
    var sky := Sky.new()
    sky.sky_material = sky_mat
    sky.radiance_size = Sky.RADIANCE_SIZE_32
    env = Environment.new()
    env.background_mode = Environment.BG_SKY
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.45, 0.5, 0.6)
    env.ambient_light_energy = 0.85
    env.ambient_light_sky_contribution = 0.35
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_white = 6.0
    env.adjustment_enabled = true
    env.adjustment_contrast = 1.12
    env.adjustment_saturation = 1.22
    # cinematic rang: thande saaye, garam roshni (FPS par na hone ke barabar asar)
    var grade := Gradient.new()
    grade.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
    grade.colors = PackedColorArray([Color(0.0, 0.0, 0.015), Color(0.23, 0.245, 0.27),
        Color(0.51, 0.5, 0.49), Color(0.775, 0.755, 0.725), Color(1.0, 0.985, 0.955)])
    var lut := GradientTexture1D.new()
    lut.gradient = grade
    lut.width = 256
    env.adjustment_color_correction = lut
    # halki chamak (glow): settings mein TEZ on ho to band
    env.glow_intensity = 0.6
    env.glow_strength = 0.9
    env.glow_bloom = 0.02
    env.glow_hdr_threshold = 0.95
    env.fog_enabled = true
    env.fog_light_color = horizon
    env.fog_density = 0.012
    env.fog_sun_scatter = 0.15
    env.fog_aerial_perspective = 0.15
    env.fog_sky_affect = 0.6
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)

    sun = DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-68, -30, 0)
    sun.light_color = Color(1.0, 0.95, 0.85)
    sun.light_energy = 1.25
    sun.shadow_enabled = false
    sun.shadow_blur = 1.4
    sun.shadow_bias = 0.03
    sun.shadow_normal_bias = 1.0
    sun.directional_shadow_max_distance = 40.0
    add_child(sun)

    var shader := Shader.new()
    shader.code = GROUND_SHADER
    ground_mat = ShaderMaterial.new()
    ground_mat.shader = shader
    if ResourceLoader.exists("res://assets/tex/ground_detail_diff.jpg"):
        ground_mat.set_shader_parameter("detail", load("res://assets/tex/ground_detail_diff.jpg"))
        ground_mat.set_shader_parameter("use_detail", 1.0)
    ground = _add_box(Vector3(0, -0.5, 0), Vector3(700, 1, 700), Color.WHITE, ground_mat)


func _add_box(pos: Vector3, size: Vector3, color: Color, mat: Material = null) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.position = pos
    var mesh := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    if mat == null:
        var sm := StandardMaterial3D.new()
        sm.albedo_color = color
        mat = sm
    bm.material = mat
    mesh.mesh = bm
    body.add_child(mesh)
    var col := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    col.shape = shape
    body.add_child(col)
    add_child(body)
    return body


func _make_player() -> void:
    player = CharacterBody3D.new()
    player.position = Vector3(0, 0.1, 0)
    add_child(player)

    avatar = HeroAvatarScript.new()
    avatar.call("setup")
    player.add_child(avatar)

    var col := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()
    shape.radius = 0.4
    shape.height = 1.8
    col.shape = shape
    col.position.y = 0.9
    player.add_child(col)

    cam_pivot = Node3D.new()
    add_child(cam_pivot)
    cam = Camera3D.new()
    cam.fov = 60.0
    cam.far = 400.0
    var arm := SpringArm3D.new()
    arm.spring_length = 5.0
    arm.margin = 0.2
    var arm_shape := SphereShape3D.new()
    arm_shape.radius = 0.3
    arm.shape = arm_shape
    arm.add_excluded_object(player.get_rid())
    cam_pivot.add_child(arm)
    arm.add_child(cam)


func _physics_process(delta: float) -> void:
    cam_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0.0)
    move_yaw = cam_yaw    # aage hamesha wahi jo camera dekh raha hai
    var dir := Vector3(stick.x, 0.0, stick.y).rotated(Vector3.UP, move_yaw)
    if driving or dying:
        dir = Vector3.ZERO
    if bool(avatar.get("busy")):
        dir = Vector3.ZERO
    run_on = not driving and stick.length() > 0.85
    var gun := get_tree().get_first_node_in_group("gun")
    if gun and gun.get("aiming"):
        run_on = false    # AIM mein joystick poora dabane se aim band na ho
    if run_on and not driving and dir.length() <= 0.1:
        dir = Vector3(0, 0, -1).rotated(Vector3.UP, cam_yaw)
    var moving := dir.length() > 0.1
    if not moving:
        run_on = false
    var running := run_on and moving
    var speed := RUN_SPEED if running else WALK_SPEED
    if not (gun and gun.get("aiming")):    # zoom mein FOV sirf gun.gd sambhalta hai
        cam.fov = lerpf(cam.fov, 70.0 if running else 60.0, 6.0 * delta)
    player.velocity.x = dir.x * speed
    player.velocity.z = dir.z * speed
    if player.is_on_floor():
        player.velocity.y = 0.0
    else:
        player.velocity.y -= GRAVITY * delta
    player.move_and_slide()
    avatar.call("animate", Vector2(player.velocity.x, player.velocity.z).length(), running, delta)
    ground.position.x = player.position.x
    ground.position.z = player.position.z
    if moving:
        var target := atan2(-dir.x, -dir.z)
        player.rotation.y = lerp_angle(player.rotation.y, target, 12.0 * delta)
    # neeche dekhte hue camera ka nishana sar se jism/pao ki taraf aata hai, upar dekhte hue sar ke upar
    var pivot_h := 1.6 + clampf(cam_pitch, 0.0, 0.8) * 0.5 - clampf(-cam_pitch, 0.0, 1.2) * 0.6
    cam_pivot.global_position = player.global_position + Vector3(0, pivot_h, 0)


func _process(_delta: float) -> void:
    if ui:
        ui.queue_redraw()


func _stick_base() -> Vector2:
    var vp := get_viewport().get_visible_rect().size
    # Settings: Right = FIRE button ke baayen
    var x := vp.x - 470.0 if bool(Engine.get_meta("walk_right", false)) else 230.0
    return Vector2(x, vp.y - 230.0) + Layout.off("move")


func _run_base() -> Vector2:
    var vp := get_viewport().get_visible_rect().size
    return Vector2(vp.x - 190.0, vp.y - 450.0) + Layout.off("run")


func _make_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    ui = Control.new()
    ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(ui)
    ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    ui.draw.connect(_draw_ui)


func _draw_ui() -> void:
    # gaari ke andar na joystick dikhta hai na RUN (wahan 4 arrows aate hain)
    if not driving:
        var c := _stick_base()
        ui.draw_circle(c, STICK_RADIUS, Color(1, 1, 1, 0.15))
        ui.draw_circle(c + stick * STICK_RADIUS, 70.0, Color(1, 1, 1, 0.5))

        var r := _run_base()
        var rcol := Color(1, 0.6, 0.2, 0.55) if run_on else Color(1, 1, 1, 0.2)
        ui.draw_circle(r, RUN_RADIUS, rcol)
        ui.draw_string(ThemeDB.fallback_font, r + Vector2(-100, 16), "RUN", HORIZONTAL_ALIGNMENT_CENTER, 200, 48)

    ui.draw_rect(Rect2(140, 50, 500, 26), Color(0, 0, 0, 0.45))
    ui.draw_rect(Rect2(140, 50, 500.0 * maxf(health, 0.0) / 100.0, 26), Color(0.85, 0.15, 0.15))


func _input(event: InputEvent) -> void:
    var vp := get_viewport().get_visible_rect().size
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        if t.pressed:
            if stick_touch == -1 and not driving and t.position.distance_to(_stick_base()) < STICK_RADIUS * 1.8 and not _over_button(t.position):
                stick_origin = _stick_base()    # joystick apni jagah par rehti hai
                stick_touch = t.index
                _update_stick(t.position)
            elif look_touch == -1 and not _over_button(t.position):
                look_touch = t.index
        else:
            if t.index == stick_touch:
                stick_touch = -1
                stick = Vector2.ZERO
            elif t.index == run_touch:
                run_touch = -1
            elif t.index == look_touch:
                look_touch = -1
    elif event is InputEventScreenDrag:
        var d := event as InputEventScreenDrag
        if d.index == stick_touch:
            _update_stick(d.position)
        elif d.index == look_touch:
            cam_yaw -= d.relative.x * 0.005 * minf(cam.fov / 60.0, 1.0) * float(Engine.get_meta("cam_sens", 1.0))
            cam_pitch = clampf(cam_pitch - d.relative.y * 0.0045 * minf(cam.fov / 60.0, 1.0) * float(Engine.get_meta("cam_sens", 1.0)), PITCH_MIN, PITCH_MAX)


# kya is jagah koi button hai? (to wahan se camera na ghume)
func _over_button(pos: Vector2) -> bool:
    for c in get_children():
        if c is CanvasLayer and _scan_buttons(c, pos):
            return true
    return false


func _scan_buttons(n: Node, pos: Vector2) -> bool:
    for c in n.get_children():
        var b := c as Control
        if b and (b is Button or b.is_in_group("zoom_ruler")) and b.is_visible_in_tree() and b.get_global_rect().has_point(pos):
            return true
        if _scan_buttons(c, pos):
            return true
    return false


func _update_stick(pos: Vector2) -> void:
    var v := (pos - stick_origin) / STICK_RADIUS
    v = v.limit_length(1.0)
    var k := clampf((v.length() - STICK_DEAD) / (1.0 - STICK_DEAD), 0.0, 1.0)
    stick = v.normalized() * k
