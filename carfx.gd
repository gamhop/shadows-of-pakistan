extends RefCounted

# Gaari ka nuqsan (kharonch, kaalak, daraar jaisi lakeerein) aur brake / skid ke asar.

const MAX_MARKS := 60

static var shader: Shader
static var mark_mesh: PlaneMesh
static var marks: Array = []
static var screech: AudioStreamWAV


# level 1 se 3: jitna zyada, utni gaari kharab nazar aaye
static func damage(car: Node3D, level: int) -> void:
    if level <= int(car.get_meta("dent", 0)):
        return
    car.set_meta("dent", level)
    if shader == null:
        shader = Shader.new()
        shader.code = """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform float amount = 0.3;
varying vec3 p;
float hash(vec3 v) { return fract(sin(dot(v, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void vertex() { p = VERTEX; }
void fragment() {
    float soot = hash(floor(p * 4.0));
    float line = hash(floor(vec3(p.x * 6.0 + p.z * 9.0, p.y * 45.0, p.z * 3.0)));
    float s = step(1.0 - amount * 0.25, line);
    ALBEDO = mix(vec3(0.03, 0.025, 0.02), vec3(0.6), s);
    ALPHA = max(step(1.0 - amount * 0.6, soot) * 0.55, s * 0.8);
    ROUGHNESS = 0.9;
}
"""
    var mat := ShaderMaterial.new()
    mat.shader = shader
    mat.set_shader_parameter("amount", 0.25 * level)
    var driver = car.get("driver")
    for n in car.find_children("*", "MeshInstance3D", true, false):
        if n.has_meta("no_burn") or (driver != null and is_instance_valid(driver) and driver.is_ancestor_of(n)):
            continue
        (n as MeshInstance3D).material_overlay = mat


# tyre ka kala nishan, kuch der baad mit jata hai
static func mark(car: Node3D) -> void:
    if mark_mesh == null:
        var m := StandardMaterial3D.new()
        m.albedo_color = Color(0.02, 0.02, 0.02, 0.6)
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mark_mesh = PlaneMesh.new()
        mark_mesh.size = Vector2(0.22, 0.6)
        mark_mesh.material = m
    var sz: Vector3 = car.get("size")
    var scene := car.get_tree().current_scene
    var sides := [0.0] if sz.x < 1.0 else [-sz.x * 0.38, sz.x * 0.38]
    for x in sides:
        var mi := MeshInstance3D.new()
        mi.mesh = mark_mesh
        mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        mi.visibility_range_end = 60.0
        scene.add_child(mi)
        mi.global_position = car.to_global(Vector3(x, 0.05, sz.z * 0.33))
        mi.global_rotation.y = car.global_rotation.y
        marks.append(mi)
        car.get_tree().create_timer(8.0).timeout.connect(mi.queue_free)
    while marks.size() > MAX_MARKS:
        var old = marks.pop_front()
        if is_instance_valid(old):
            old.queue_free()


# tyre ki cheekh: code se bani awaz
static func screech_sound() -> AudioStreamWAV:
    if screech:
        return screech
    var rate := 22050
    var count := rate / 2
    var data := PackedByteArray()
    data.resize(count * 2)
    for i in count:
        var t := float(i) / rate
        var v := sin(TAU * 1180.0 * t + 2.0 * sin(TAU * 34.0 * t)) * 0.35 + randf_range(-0.25, 0.25)
        data.encode_s16(i * 2, int(v * 14000.0))
    screech = AudioStreamWAV.new()
    screech.format = AudioStreamWAV.FORMAT_16_BITS
    screech.mix_rate = rate
    screech.data = data
    screech.loop_mode = AudioStreamWAV.LOOP_FORWARD
    screech.loop_end = count
    return screech
