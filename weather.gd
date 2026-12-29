extends Node

# Mausam apne aap badalta hai. Har qadam: [naam, second, badal, barish, dhund]
const PLAN := [
    ["", 0.0, 0.0, 0.0, 0.0],                            # 0 saaf
    ["Clouds are gathering", 0.0, 1.0, 0.0, 0.0],        # 1 badal
    ["Rain", 0.0, 1.0, 1.0, 0.0],                        # 2 barish
    ["Fog", 0.0, 0.4, 0.0, 1.0],                         # 3 dhund
]
const TIMES := [[480.0, 720.0], [120.0, 180.0], [180.0, 270.0], [150.0, 240.0]]   # second
const RATE := 0.025         # badlao takreeban 40 second mein
const GREY := Color(0.48, 0.52, 0.57)

var main_node: Node
var step := 0
var left := 480.0          # pehle 8 minute saaf
var cloud := 0.0
var rain := 0.0
var fog := 0.0
var base := {}
var drops: CPUParticles3D
var drop_mat: StandardMaterial3D
var sound: AudioStreamPlayer


func _ready() -> void:
    main_node = get_parent()
    process_priority = 70

    drop_mat = StandardMaterial3D.new()
    drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    drop_mat.albedo_color = Color(0.75, 0.82, 0.95, 0.45)
    var drop := BoxMesh.new()
    drop.size = Vector3(0.012, 0.55, 0.012)
    drop.material = drop_mat
    drops = CPUParticles3D.new()
    drops.mesh = drop
    drops.amount = 450
    drops.lifetime = 0.6
    drops.local_coords = false
    drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    drops.emission_box_extents = Vector3(13, 0.5, 13)
    drops.direction = Vector3.DOWN
    drops.spread = 2.0
    drops.gravity = Vector3.ZERO
    drops.initial_velocity_min = 20.0
    drops.initial_velocity_max = 25.0
    drops.emitting = false
    add_child(drops)

    var noise := PackedByteArray()
    noise.resize(22050 * 2)
    var rng := RandomNumberGenerator.new()
    rng.seed = 7
    var soft := 0.0
    for i in 22050:
        soft = lerpf(soft, rng.randf_range(-1.0, 1.0), 0.45)
        noise.encode_s16(i * 2, int(soft * 9000.0))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = 22050
    wav.data = noise
    wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
    wav.loop_end = 22050
    sound = AudioStreamPlayer.new()
    sound.stream = wav
    add_child(sound)


# saaf ke baad aam tor par badal, kabhi kabhar dhund. Har badal barish nahi laate.
func _next_step() -> void:
    if step == 0:
        step = 3 if randf() < 0.15 else 1
    elif step == 1:
        step = 2 if randf() < 0.6 else 0
    else:
        step = 0
    left = randf_range(TIMES[step][0], TIMES[step][1])


func _process(delta: float) -> void:
    var env: Environment = main_node.get("env")
    var sun: DirectionalLight3D = main_node.get("sun")
    var sky: ShaderMaterial = main_node.get("sky_mat")
    var cam: Camera3D = main_node.get("cam")
    if env == null or sun == null or sky == null or cam == null:
        return
    if base.is_empty():
        var cover = sky.get_shader_parameter("cloud_cover")
        base = {"fog": env.fog_density, "fog_color": env.fog_light_color, "affect": env.fog_sky_affect,
            "sun": sun.light_energy, "top": sky.get_shader_parameter("top_color"),
            "horizon": sky.get_shader_parameter("horizon_color"), "cover": 0.45 if cover == null else float(cover)}

    left -= delta
    if left <= 0.0:
        _next_step()
        var survival = main_node.get("survival")
        if survival and PLAN[step][0] != "":
            survival.call("_show_toast", PLAN[step][0])
    cloud = move_toward(cloud, PLAN[step][2], RATE * delta)
    rain = move_toward(rain, PLAN[step][3], RATE * delta)
    fog = move_toward(fog, PLAN[step][4], RATE * delta)

    var dull := maxf(cloud, fog * 0.7)
    env.fog_enabled = bool(Engine.get_meta("smoke", true))    # Settings: Smoke On/Off
    env.fog_density = float(base["fog"]) + fog * 0.035 + rain * 0.007
    env.fog_light_color = (base["fog_color"] as Color).lerp(GREY, dull)
    env.fog_sky_affect = lerpf(float(base["affect"]), 0.95, fog)
    sun.light_energy = float(base["sun"]) * (1.0 - 0.55 * dull)
    sky.set_shader_parameter("top_color", (base["top"] as Color).lerp(GREY.darkened(0.3), dull * 0.85))
    sky.set_shader_parameter("horizon_color", (base["horizon"] as Color).lerp(GREY, dull * 0.85))
    sky.set_shader_parameter("cloud_cover", lerpf(float(base["cover"]), 0.95, cloud))

    # showroom ki chhat ke neeche barish nahi
    var player := main_node.get("player") as Node3D
    var inside := false
    if player:
        var at: Vector3 = player.global_position + Engine.get_meta("world_offset", Vector3.ZERO)
        inside = absf(at.x) < 9.0 and absf(at.z - 22.5) < 3.8
    drops.global_position = cam.global_position + Vector3(0, 9.0, 0) - cam.global_transform.basis.z * 6.0
    drops.emitting = rain > 0.15 and not inside
    drop_mat.albedo_color.a = 0.45 * rain

    if rain > 0.02:
        sound.bus = "Mahaul" if AudioServer.get_bus_index("Mahaul") >= 0 else "Master"
        sound.volume_db = linear_to_db(rain * (0.35 if inside else 0.8))
        if not sound.playing:
            sound.play()
    elif sound.playing:
        sound.stop()
