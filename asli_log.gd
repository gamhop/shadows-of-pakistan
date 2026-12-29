extends Node3D

# Qareeb ke raah chalte log: hero wala haddiyon wala model (hero_pak.glb), kapron ka rang alag alag.
# Door ke log sada (avatar.gd) hi rehte hain. ped.gd isay banata aur hatata hai.

const AxeKit := preload("res://axe_kit.gd")
const MODEL_PATH := "res://assets/models/hero_pak.glb"
const MAX := 4            # ek waqt mein itne hi (phone ke liye; har model ~35 hazar triangle)
const NEAR := 20.0        # is se qareeb aaye to asli model
const FAR := 26.0         # is se door jaye to wapas sada
# chehra aur haath waise hi, kapre naye rang ke
const CODE := """shader_type spatial;
uniform sampler2D tex;
uniform vec3 cloth;
void fragment() {
    vec3 c = texture(tex, UV).rgb;
    bool skin = c.r > c.g && c.g > c.b && c.r > 0.3 && (c.r - c.b) / c.r > 0.3;
    float l = dot(c, vec3(0.3, 0.59, 0.11));
    ALBEDO = pow(skin ? c : cloth * (0.35 + l), vec3(2.2));
    ROUGHNESS = 0.8;
}
"""

static var _shader: Shader
static var _mats: Dictionary = {}

var anim: AnimationPlayer
var skel: Skeleton3D
var axe: Node3D
var axe_kind := 0
var dead := false


func setup(color: Color, gear: String) -> bool:
    if not ResourceLoader.exists(MODEL_PATH):
        return false
    var scene := load(MODEL_PATH) as PackedScene
    if scene == null:
        return false
    var model := scene.instantiate() as Node3D
    model.rotation.y = PI      # model ka munh +Z hai
    add_child(model)
    var players := model.find_children("*", "AnimationPlayer", true, false)
    var skels := model.find_children("*", "Skeleton3D", true, false)
    if players.is_empty() or skels.is_empty():
        return false
    anim = players[0]
    skel = skels[0]
    for key in ["idle", "walk", "run"]:
        if anim.has_animation(key):
            anim.get_animation(key).loop_mode = Animation.LOOP_LINEAR
    _paint(model, color)
    _wear(gear)
    process_priority = 10      # animation ke baad haath mein kulhari
    animate(1.3)
    return true


func _paint(model: Node3D, color: Color) -> void:
    if _shader == null:
        _shader = Shader.new()
        _shader.code = CODE
    for m in model.find_children("*", "MeshInstance3D", true, false):
        var mi := m as MeshInstance3D
        var src := mi.get_active_material(0) as BaseMaterial3D
        if src == null or src.albedo_texture == null:
            continue
        var key := str(color) + str(src.albedo_texture.get_rid())
        if not _mats.has(key):
            var mat := ShaderMaterial.new()
            mat.shader = _shader
            mat.set_shader_parameter("tex", src.albedo_texture)
            mat.set_shader_parameter("cloth", Vector3(color.r, color.g, color.b))
            _mats[key] = mat
        mi.material_override = _mats[key]


func _wear(gear: String) -> void:
    if gear.begins_with("axe:"):
        axe_kind = int(gear.get_slice(":", 1))
        axe = AxeKit.make(axe_kind, FAR)
        if axe:
            add_child(axe)
    elif gear == "lathi":
        var stick := MeshInstance3D.new()
        var cm := CylinderMesh.new()
        cm.top_radius = 0.022
        cm.bottom_radius = 0.022
        cm.height = 1.2
        cm.radial_segments = 6
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color(0.36, 0.23, 0.12)
        cm.material = mat
        stick.mesh = cm
        stick.position = Vector3(0, 1.1, 0.22)      # peeth par
        stick.rotation.z = 0.6
        add_child(stick)
    elif gear.begins_with("rifle") and ResourceLoader.exists("res://assets/models/rifle.glb"):
        var gun := (load("res://assets/models/rifle.glb") as PackedScene).instantiate() as Node3D
        gun.scale = Vector3.ONE * 0.8
        gun.position = Vector3(0, 1.15, 0.22)
        gun.rotation = Vector3(PI / 2.0, 0.0, 0.5)
        add_child(gun)


func animate(speed: float) -> void:
    if dead or anim == null:
        return
    var want := "idle"
    var sc := 1.0
    if speed > 3.0:
        want = "run"
        sc = clampf(speed / 6.0, 0.7, 1.4)
    elif speed > 0.3:
        want = "walk"
        sc = clampf(speed / 2.6, 0.55, 1.4)
    if anim.has_animation(want) and anim.current_animation != want:
        anim.play(want, 0.2)
    anim.speed_scale = sc


func die() -> void:
    dead = true
    if axe:
        axe.visible = false
    if anim and anim.has_animation("fall"):
        anim.speed_scale = 1.0
        anim.play("fall", 0.1)


func _process(_delta: float) -> void:
    if axe and not dead:
        AxeKit.hold(axe, axe_kind, skel, global_transform.basis)
