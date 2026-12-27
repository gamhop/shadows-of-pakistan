extends Node3D

# Chalti gaari ke silencer se dhuan (mesh aur shader: Stylized-Smoke-For-Godot4_5)

var main_node: Node
var smoke: CPUParticles3D


func _ready() -> void:
    main_node = get_parent()
    var noise := NoiseTexture2D.new()
    var fast := FastNoiseLite.new()
    fast.noise_type = FastNoiseLite.TYPE_CELLULAR
    fast.fractal_type = FastNoiseLite.FRACTAL_NONE
    noise.noise = fast
    noise.width = 128
    noise.height = 128
    noise.color_ramp = Gradient.new()
    var shade := Gradient.new()
    shade.colors = PackedColorArray([Color.WHITE, Color(0.45, 0.45, 0.45)])
    var shade_tex := GradientTexture1D.new()
    shade_tex.gradient = shade
    var curve := Curve.new()
    curve.add_point(Vector2(0.0, 1.0))
    curve.add_point(Vector2(0.9, 0.0))
    var alpha_tex := CurveTexture.new()
    alpha_tex.curve = curve

    var mat := ShaderMaterial.new()
    mat.shader = load("res://assets/smoke/smoke.gdshader")
    mat.set_shader_parameter("Color", Color(0.62, 0.62, 0.64, 1.0))
    mat.set_shader_parameter("Color_Gradiant", shade_tex)
    mat.set_shader_parameter("Vor_Noise", noise)
    mat.set_shader_parameter("Alpha_Curve", alpha_tex)
    mat.set_shader_parameter("Vor_Scale", 0.8)
    mat.set_shader_parameter("Vor_Speed", 0.2)
    mat.set_shader_parameter("Emmision_Power", 0.4)

    smoke = CPUParticles3D.new()
    smoke.mesh = load("res://assets/smoke/smoke_mesh.tres")
    smoke.material_override = mat
    smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    smoke.amount = 10
    smoke.lifetime = 1.1
    smoke.local_coords = false
    smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
    smoke.emission_sphere_radius = 0.05
    smoke.spread = 12.0
    smoke.gravity = Vector3(0.2, 0.9, 0.0)
    smoke.initial_velocity_min = 0.6
    smoke.initial_velocity_max = 1.2
    smoke.angle_min = -90.0
    smoke.angle_max = 90.0
    smoke.scale_amount_min = 0.11
    smoke.scale_amount_max = 0.16
    var grow := Curve.new()
    grow.add_point(Vector2(0.0, 0.3))
    grow.add_point(Vector2(0.77, 1.0))
    smoke.scale_amount_curve = grow
    var fade := Gradient.new()      # shader mein alpha barhne se dhuan ghulta hai
    fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0)])
    smoke.color_ramp = fade
    smoke.emitting = false
    add_child(smoke)


func _process(_delta: float) -> void:
    var car: Node3D = null
    var drive = main_node.get("drive")
    if bool(main_node.get("driving")) and drive and is_instance_valid(drive.get("car")):
        car = drive.get("car") as Node3D
    if car == null:
        smoke.emitting = false
        return
    var size: Vector3 = car.get("size")
    var side := 0.14 if size.x < 1.0 else size.x * 0.28
    var back := car.global_transform.basis.z.normalized()      # gaari ka pichla rukh
    smoke.global_position = car.global_transform * Vector3(side, 0.36, size.z * 0.5 + 0.05)
    smoke.direction = back
    smoke.scale_amount_max = 0.16 if size.x >= 1.0 else 0.10
    smoke.scale_amount_min = smoke.scale_amount_max * 0.7
    var speed: float = car.get("speed")
    smoke.speed_scale = 1.0 + clampf(absf(speed) / 20.0, 0.0, 1.0)
    smoke.emitting = true
