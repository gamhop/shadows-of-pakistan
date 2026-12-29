extends Node3D

# Fauji / dushman / police: hero wala haddiyon wala model (hero_pak.glb), sirf vardi alag.
# Hero wali animations (idle, walk, run, rifle_*, fall) aur dono haathon mein rifle.
# setup("fauji" | "dushman" | "police"), animate(speed, delta), aim(point), lower(),
# fire(), reload(), flash(), die().

const Pose := preload("res://pose.gd")
const AxeKit := preload("res://axe_kit.gd")
const MODEL_PATH := "res://assets/models/hero_pak.glb"
const RIFLE_PATH := "res://assets/models/rifle.glb"
const UNIFORMS := {
    "dushman": "res://assets/textures/uniform_dushman.jpg",
    "police": "res://assets/textures/uniform_police.jpg",
}
# rifle pakarne ke naap gun.gd wale hain
const LENGTH := 0.85
const GRIP := Vector3(0.0, -0.093, 0.233)
const MUZZLE := Vector3(0.0, 0.036, -0.5)
const FOREGRIP := Vector3(0.0, -0.08, -0.143)
const MAG_POINT := Vector3(0.0, -0.15, -0.02)
const HOLD := Vector3(0.05, -0.17, -0.07)
const TORSO_TURN := -0.7
const R_WRIST := Vector3(0.03, 0.0, -0.06)
const L_WRIST := Vector3(-0.05, -0.02, -0.03)
const RELOAD_TIME := 1.8
const SHOW_DIST := 90.0        # is se door ke fauji draw nahi hote (FPS)

var anim: AnimationPlayer
var gun_anim: AnimationPlayer
var skel: Skeleton3D
var model: Node3D
var mat: StandardMaterial3D
var weapon: Node3D
var body: Node3D
var mag: Node3D
var sound: AudioStreamPlayer3D
var arm_r: Array = []
var arm_l: Array = []
var turn_base: Dictionary = {}
var turn_set: Dictionary = {}
var cur := ""
var speed_now := 0.0
var aiming := false
var aim_point := Vector3.ZERO
var reload_left := 0.0
var fire_left := 0.0
var flash_v := 0.0
var dead := false
var pose: RefCounted
var melee_kind := ""
var melee_t := 0.0
var axe: Node3D
var axe_kind := 0


# true agar model load ho gaya
func setup(uniform: String = "fauji") -> bool:
    if not ResourceLoader.exists(MODEL_PATH):
        return false
    var scene := load(MODEL_PATH) as PackedScene
    if scene == null:
        return false
    model = scene.instantiate() as Node3D
    if model == null:
        return false
    model.rotation.y = PI      # model ka munh +Z hai
    add_child(model)
    anim = _find(model, "AnimationPlayer") as AnimationPlayer
    skel = _find(model, "Skeleton3D") as Skeleton3D
    var mi := _find(model, "MeshInstance3D") as MeshInstance3D
    if anim == null or skel == null or mi == null:
        return false
    var src := mi.get_active_material(0) as BaseMaterial3D
    if src:
        mat = src.duplicate() as StandardMaterial3D
        if mat:
            if UNIFORMS.has(uniform) and ResourceLoader.exists(UNIFORMS[uniform]):
                mat.albedo_texture = load(UNIFORMS[uniform]) as Texture2D
            mat.emission_enabled = true
            mat.emission = Color(0, 0, 0)
            mi.material_override = mat
    for key in ["idle", "walk", "run", "rifle_idle", "rifle_walk", "rifle_run"]:
        if anim.has_animation(key):
            anim.get_animation(key).loop_mode = Animation.LOOP_LINEAR
    arm_r = _arm("Right")
    arm_l = _arm("Left")
    _build_rifle()
    pose = Pose.new(skel)
    process_priority = 10      # animation ke baad haath rifle par rakhte hain
    _play("rifle_idle", 0.0)
    return true


func _build_rifle() -> void:
    if not ResourceLoader.exists(RIFLE_PATH):
        return
    var scene := load(RIFLE_PATH) as PackedScene
    if scene == null:
        return
    var inst := scene.instantiate() as Node3D
    inst.scale = Vector3.ONE * LENGTH
    weapon = Node3D.new()
    weapon.add_child(inst)
    add_child(weapon)
    gun_anim = _find(inst, "AnimationPlayer") as AnimationPlayer
    body = inst.find_child("Body", true, false) as Node3D
    mag = inst.find_child("Magazine", true, false) as Node3D


func _find(n: Node, type: String) -> Node:
    if n.is_class(type):
        return n
    for c in n.get_children():
        var r := _find(c, type)
        if r:
            return r
    return null


func _arm(side: String) -> Array:
    var out: Array = []
    for part in ["UpperArm", "LowerArm", "Hand"]:
        var i := skel.find_bone(side + part)
        if i < 0:
            return []
        out.append(i)
    return out


func _play(key: String, blend: float = 0.2) -> void:
    if anim and anim.has_animation(key):
        cur = key
        anim.play(key, blend)


func animate(speed: float, _delta: float) -> void:
    speed_now = speed


func aim(point: Vector3) -> void:
    aiming = true
    aim_point = point


func lower() -> void:
    aiming = false


func muzzle_pos() -> Vector3:
    if body:
        return body.global_transform * MUZZLE
    return global_position + Vector3(0, 1.4, 0)


func fire() -> void:
    fire_left = 0.12
    if gun_anim and gun_anim.has_animation("aim_fire"):
        gun_anim.stop()
        gun_anim.play("aim_fire")
    if sound == null:
        var combat := get_tree().get_first_node_in_group("combat")
        if combat == null:
            return
        var shots: Array = combat.get("snd_shot")
        if shots.is_empty():
            return
        sound = AudioStreamPlayer3D.new()
        sound.stream = combat.get("gun_sounds")[0]
        sound.unit_size = 6.0
        sound.max_distance = 70.0
        sound.position = Vector3(0, 1.4, 0)
        add_child(sound)
    sound.play()


func reload() -> void:
    reload_left = RELOAD_TIME
    if gun_anim and gun_anim.has_animation("reload"):
        gun_anim.play("reload", 0.05)


# rifle ki jagah kulhari
func use_axe(k: int) -> bool:
    var made := AxeKit.make(k, SHOW_DIST)
    if made == null:
        return false
    axe = made
    axe_kind = k
    add_child(axe)
    if weapon:
        weapon.queue_free()
    weapon = null
    body = null
    mag = null
    gun_anim = null
    return true


func melee(kind: String) -> void:
    melee_kind = "axe" if axe else kind
    melee_t = 0.0


func flash() -> void:
    flash_v = 0.9
    if mat:
        mat.emission = Color(flash_v, flash_v, flash_v)


func die() -> void:
    dead = true
    visible = true
    if mat:
        mat.emission = Color(0, 0, 0)
    if weapon:
        weapon.visible = false
    if axe:
        axe.visible = false
    if anim:
        anim.speed_scale = 1.0
    _play("fall", 0.1)


func _process(delta: float) -> void:
    if dead or anim == null:
        return
    if flash_v > 0.0:
        flash_v = maxf(flash_v - delta * 14.0, 0.0)
        if mat:
            mat.emission = Color(flash_v, flash_v, flash_v)
    var cam := get_viewport().get_camera_3d()
    visible = cam == null or cam.global_position.distance_to(global_position) < SHOW_DIST
    if not visible:
        anim.pause()
        return

    var want := "rifle_idle"
    var sc := 1.0
    if speed_now > 3.0:
        want = "rifle_run"
        sc = clampf(speed_now / 6.0, 0.7, 1.4)
    elif speed_now > 0.3:
        want = "rifle_walk"
        sc = clampf(speed_now / 2.6, 0.55, 1.4)
    if axe:
        want = want.trim_prefix("rifle_")
    if want != cur or not anim.is_playing():
        _play(want)
    anim.speed_scale = sc

    reload_left = maxf(reload_left - delta, 0.0)
    fire_left = maxf(fire_left - delta, 0.0)
    if gun_anim and reload_left <= 0.0 and fire_left <= 0.0 and gun_anim.current_animation != "idle":
        if mag:
            mag.position = Vector3.ZERO
        if gun_anim.has_animation("idle"):
            gun_anim.play("idle", 0.1)
    _hold_rifle()
    if axe:
        if melee_kind == "axe":
            melee_t += delta
            AxeKit.swing(pose, global_transform.basis, clampf(melee_t / 0.7, 0.0, 1.0))
            if melee_t >= 0.7:
                AxeKit.rest(pose)
                melee_kind = ""
        AxeKit.hold(axe, axe_kind, skel, global_transform.basis)
        return
    if melee_kind == "kick":
        melee_t += delta
        pose.kick(global_transform.basis, sin(PI * clampf(melee_t / 0.6, 0.0, 1.0)))
        if melee_t >= 0.6:
            pose.rest("kick")
            melee_kind = ""
    elif melee_kind != "":
        melee_t += delta
        if melee_t >= 0.4:
            melee_kind = ""


# rifle seene ke aage, naali nishane ki taraf; dono haath us par
func _hold_rifle() -> void:
    if weapon == null or arm_r.is_empty() or arm_l.is_empty():
        return
    _turn_bone("Spine", TORSO_TURN * 0.5)
    _turn_bone("Chest", TORSO_TURN * 0.5)
    _turn_bone("Neck", -TORSO_TURN)
    var shoulders: Vector3 = skel.global_transform * ((_bone_pos(arm_r[0]) + _bone_pos(arm_l[0])) * 0.5)
    var yaw: float = global_rotation.y
    var pitch := -0.55 if speed_now > 3.0 else -0.3    # nishana na ho to naali neeche
    var grip_pos := shoulders + Basis(Vector3.UP, yaw) * HOLD
    if aiming:
        var d := aim_point - grip_pos
        yaw = atan2(-d.x, -d.z)
        pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.1, 1.1)
        grip_pos = shoulders + Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * HOLD
    var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
    if melee_kind == "punch":
        grip_pos += -b.z * 0.35 * sin(PI * clampf(melee_t / 0.4, 0.0, 1.0))
    weapon.global_transform = Transform3D(b, grip_pos - b * (GRIP * LENGTH))
    if body == null:
        return
    var right := b.x
    var up := b.y
    var fwd := -b.z
    var r_goal: Vector3 = body.global_transform * GRIP
    r_goal += right * R_WRIST.x + up * R_WRIST.y + fwd * R_WRIST.z
    var l_goal: Vector3 = body.global_transform * FOREGRIP
    l_goal += right * L_WRIST.x + up * L_WRIST.y + fwd * L_WRIST.z
    if reload_left > 0.0 and mag:
        var t := 1.0 - reload_left / RELOAD_TIME
        if t > 0.15 and t < 0.7:
            l_goal = mag.global_transform * MAG_POINT
    var down := Vector3.DOWN
    _reach(arm_r, r_goal, down + right * 0.7 - fwd * 0.3, fwd - right * 0.3)
    _reach(arm_l, l_goal, down - right * 0.6, fwd * 0.5 + right)


func _bone_pos(i: int) -> Vector3:
    return skel.get_bone_global_pose(i).origin


func _point_bone(bone: int, child: int, goal: Vector3) -> void:
    var from := _bone_pos(child) - _bone_pos(bone)
    var to := goal - _bone_pos(bone)
    if from.length() < 0.0001 or to.length() < 0.0001:
        return
    var q := Quaternion(from.normalized(), to.normalized())
    var now := skel.get_bone_global_pose(bone).basis.orthonormalized()
    var parent := skel.get_bone_parent(bone)
    var pb := Basis()
    if parent >= 0:
        pb = skel.get_bone_global_pose(parent).basis.orthonormalized()
    var local := pb.inverse() * (Basis(q) * now)
    skel.set_bone_pose_rotation(bone, local.orthonormalized().get_rotation_quaternion())
    skel.force_update_all_bone_transforms()


func _reach(arm: Array, goal: Vector3, pole: Vector3, fingers: Vector3) -> void:
    var inv := skel.global_transform.affine_inverse()
    var t := inv * goal
    var pl := (inv.basis * pole).normalized()
    var s := _bone_pos(arm[0])
    var a := s.distance_to(_bone_pos(arm[1]))
    var b := _bone_pos(arm[1]).distance_to(_bone_pos(arm[2]))
    if a < 0.0001 or b < 0.0001 or s.distance_to(t) < 0.0001:
        return
    var dir := (t - s).normalized()
    var d := clampf(s.distance_to(t), absf(a - b) + 0.001, a + b - 0.001)
    var cos_a := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
    var side := (pl - dir * pl.dot(dir)).normalized()
    var elbow := s + dir * (a * cos_a) + side * (a * sqrt(1.0 - cos_a * cos_a))
    _point_bone(arm[0], arm[1], elbow)
    _point_bone(arm[1], arm[2], s + dir * d)
    var kids := skel.get_bone_children(arm[2])
    if kids.is_empty():
        return
    var finger: int = kids[0]
    for k in kids:
        if skel.get_bone_name(k).to_lower().find("middle") != -1:
            finger = k
    _point_bone(arm[2], finger, _bone_pos(arm[2]) + (inv.basis * fingers).normalized())


func _turn_bone(bone_name: String, angle: float) -> void:
    var i := skel.find_bone(bone_name)
    if i < 0:
        return
    var now := skel.get_bone_pose_rotation(i)
    if not (turn_set.has(i) and now.is_equal_approx(turn_set[i])):
        turn_base[i] = now
    var pb := Basis()
    var parent := skel.get_bone_parent(i)
    if parent >= 0:
        pb = skel.get_bone_global_pose(parent).basis.orthonormalized()
    var axis := (skel.global_transform.affine_inverse().basis * Vector3.UP).normalized()
    var base: Quaternion = turn_base[i]
    var local := pb.inverse() * Basis(axis, angle) * pb * Basis(base)
    var q := local.orthonormalized().get_rotation_quaternion()
    skel.set_bone_pose_rotation(i, q)
    turn_set[i] = q
    skel.force_update_all_bone_transforms()
