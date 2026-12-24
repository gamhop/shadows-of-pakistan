extends Node3D

# Hero: assets/models/hero_pak.glb (skeleton + 14 animations). Sirf yehi ek hero hai, koi purana fallback nahi.
# main.gd: setup(), animate(speed, running, delta).  drive.gd: sit_in(), stand_out().
# Rifle haath mein ho to rifle_idle / rifle_walk / rifle_run chalti hain.
# Halat neeche build label mein "hero ..." likhi aati hai.

const MODEL_PATH := "res://assets/models/hero_pak.glb"
const FLIP := true            # model ka munh +Z hai, game -Z mein chalta hai
const WALK_SPEED := 4.5
const RUN_SPEED := 9.5
const SEAT_LIFT := 0.30       # gaari mein baithne par hero itna ooper
const LOOPS := ["idle", "walk", "run", "drive", "rifle_idle", "rifle_walk", "rifle_run"]

var anim: AnimationPlayer
var cur := ""
var in_car := false
var standing_up := false
var meshes: Array = []
var status_t := 0.0


func _set_status(s: String) -> void:
    Engine.set_meta("hero_status", s)


func setup() -> void:
    var scene: PackedScene = null
    if ResourceLoader.exists(MODEL_PATH):
        scene = load(MODEL_PATH) as PackedScene
    if scene == null:
        _show_error("hero: hero_pak.glb nahi mili/load nahi hui")
        return
    var inst := scene.instantiate() as Node3D
    if inst == null:
        _show_error("hero: instantiate failed")
        return
    if FLIP:
        inst.rotation.y = PI
    add_child(inst)
    _fix_meshes(inst)
    anim = _find_anim(inst)
    if anim == null or meshes.is_empty():
        _show_error("hero: mesh %d, animations %s" % [meshes.size(), "nahi" if anim == null else "ok"])
        return
    for key in LOOPS:
        if anim.has_animation(key):
            anim.get_animation(key).loop_mode = Animation.LOOP_LINEAR
    anim.animation_finished.connect(_on_anim_done)
    _set_status("hero: loaded m%d" % meshes.size())


# masla ho to hero ghaib na rahe: gulabi capsule dikhta hai, wajah label mein
func _show_error(s: String) -> void:
    _set_status(s)
    anim = null
    var cap := CapsuleMesh.new()
    cap.radius = 0.35
    cap.height = 1.8
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(1.0, 0.1, 0.7)
    cap.material = m
    var mi := MeshInstance3D.new()
    mi.mesh = cap
    mi.position.y = 0.9
    add_child(mi)


func _ready() -> void:
    if anim:
        _play("idle", 0.0)


# Skinned mesh galat bounding box ki wajah se screen se "cull" ho sakta hai, isliye margin bara
func _fix_meshes(n: Node) -> void:
    var mi := n as MeshInstance3D
    if mi:
        mi.extra_cull_margin = 16384.0
        mi.ignore_occlusion_culling = true
        meshes.append(mi)
    for c in n.get_children():
        _fix_meshes(c)


func _find_anim(n: Node) -> AnimationPlayer:
    if n is AnimationPlayer:
        return n
    for c in n.get_children():
        var r := _find_anim(c)
        if r:
            return r
    return null


func _play(key: String, blend: float = 0.2) -> void:
    if anim and anim.has_animation(key):
        cur = key
        anim.play(key, blend)


func _armed() -> bool:
    if not is_inside_tree():
        return false
    var gun := get_tree().get_first_node_in_group("gun")
    return gun != null and gun.get("model") != null and not gun.get("holstered")


func animate(speed: float, running: bool, _delta: float) -> void:
    if anim == null or in_car:
        return
    if standing_up:
        if speed > 0.3:
            standing_up = false
        else:
            return
    var want := "idle"
    var sc := 1.0
    if speed > 0.3:
        if running:
            want = "run"
            sc = clampf(speed / RUN_SPEED, 0.6, 1.4)
        else:
            want = "walk"
            sc = clampf(speed / WALK_SPEED, 0.6, 1.4)
            # peeche ki taraf chalte waqt animation ulti chale
            var player := get_parent() as CharacterBody3D
            if player and player.velocity.dot(-player.global_transform.basis.z) < -0.5:
                sc = -sc
    if _armed():
        want = "rifle_" + want
    if want != cur or not anim.is_playing():
        _play(want)
    anim.speed_scale = sc


# Gaari mein baithte waqt. Wapas: position mein jorne wala farq
func sit_in() -> Vector3:
    if anim == null:
        return Vector3.ZERO
    in_car = true
    standing_up = false
    anim.speed_scale = 1.0
    _play("sit")
    return Vector3(0.0, SEAT_LIFT, 0.0)


func stand_out() -> void:
    if not in_car:
        return
    in_car = false
    if anim == null:
        return
    standing_up = true
    anim.speed_scale = 1.0
    _play("stand_up", 0.15)


func _on_anim_done(n: StringName) -> void:
    var nm := str(n)
    if in_car and nm == "sit":
        _play("drive", 0.15)
    elif standing_up and nm == "stand_up":
        standing_up = false
        cur = ""
