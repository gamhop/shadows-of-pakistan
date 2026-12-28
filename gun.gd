extends Node3D

# Hero ki rifle: seene ke aage crosshair ki taraf, dono haathon se pakri hui.
# Animations GLB ke andar: idle, walk, run, fire, reload, equip, inspect,
# aim, aim_fire, holster, melee, empty. Buttons: AIM, MELEE, HOLSTER, INSPECT.
# Model: res://assets/models/rifle.glb (naali -Z ki taraf)

const MODEL_PATH := "res://assets/models/rifle.glb"
const LENGTH := 0.85                         # rifle ki lambai (meter)
const GRIP := Vector3(0.0, -0.093, 0.233)    # model mein pistol grip ki jagah
const MUZZLE := Vector3(0.0, 0.036, -0.5)    # model mein naali ka sira
const FOREGRIP := Vector3(0.0, -0.08, -0.143) # model mein aage wali grip (baayan haath)
const MAG_POINT := Vector3(0.0, -0.15, -0.02) # magazine (reload mein baayan haath)
# rifle ki grip kandhon ke beech se kahan ho (daayen, ooper, aage). Zaroorat ho to badlein
const HOLD := Vector3(0.05, -0.17, -0.07)
const TORSO_TURN := -0.7                    # dhar thora tirchha, taake baayan haath rifle tak pohnche
const NO_HAND := Vector3(0.0, 1.45, 0.0)     # kandhon ki haddi na mile to yahan
const CARRY_PITCH := -0.05                    # bina fire ke rifle seedhi, hero ke muh wali taraf
const FRONT_RAISE := 0.09                     # aage se dekhne par rifle itni ooper (saaf nazar aaye)
# kalai grip se thora peeche rehti hai (daayen, ooper, aage)
const R_WRIST := Vector3(0.03, 0.0, -0.06)
const L_WRIST := Vector3(-0.05, -0.02, -0.03)
const RELOAD_TIME := 1.8                     # combat.gd wale ke barabar
const AIM_HOLD := 0.35                       # goli ke baad itni der seedhi rahe
const AIM_FOV := 40.0                        # AIM par zoom (chhota = zyada zoom)
const MELEE_DAMAGE := 60.0
const MELEE_RANGE := 2.2
const MELEE_TIME := 0.55
const MELEE_HIT_AT := 0.2                    # animation shuru hone ke kitni der baad chot lage

var zoom_k := 1.0
var main_node: Node
var model: Node3D
var skel: Skeleton3D
var hand := -1
var arm_r: Array = []    # [kandha, kohni, kalai] haddiyan
var arm_l: Array = []
var target := Vector3.ZERO
var has_target := false
var turn_base: Dictionary = {}
var turn_set: Dictionary = {}
var anim: AnimationPlayer
var mag: Node3D
var cur := ""
var aim_t := 0.0
var aim_dir := Vector3.FORWARD
var body: Node3D
var aiming := false
var holstered := false
var fov_now := 60.0
const ZoomRuler := preload("res://zoom_ruler.gd")
var ruler: Control
var scoped := false
var melee_left := 0.0
var melee_done := true
var buttons: CanvasLayer
var aim_btn: Button
var holster_btn: Button


func _ready() -> void:
    add_to_group("gun")
    process_priority = 10    # hero animation ke baad chale
    main_node = get_parent()
    if not ResourceLoader.exists(MODEL_PATH):
        _set_status("gun: file missing")
        set_process(false)
        visible = false
        return
    var scene := load(MODEL_PATH) as PackedScene
    if scene == null:
        _set_status("gun: load failed")
        set_process(false)
        visible = false
        return
    model = scene.instantiate() as Node3D
    model.scale = Vector3.ONE * LENGTH
    add_child(model)
    anim = _find_anim(model)
    mag = model.find_child("Magazine", true, false) as Node3D
    body = model.find_child("Body", true, false) as Node3D
    if anim:
        for key in ["idle", "walk", "run"]:
            if anim.has_animation(key):
                anim.get_animation(key).loop_mode = Animation.LOOP_LINEAR
    var avatar := main_node.get("avatar") as Node3D
    if avatar:
        skel = _find_skel(avatar)
    if skel:
        hand = _find_hand(false)
        arm_r = _arm(hand)
        arm_l = _arm(_find_hand(true))
    var st := "gun: ok"
    if arm_r.is_empty() or arm_l.is_empty():
        st = "gun: ok, arms R%d L%d" % [arm_r.size(), arm_l.size()]
    if anim == null:
        st += ", no animations"
    _set_status(st)
    _play("equip", 0.0)
    _build_buttons()


func _find_anim(n: Node) -> AnimationPlayer:
    if n is AnimationPlayer:
        return n
    for c in n.get_children():
        var r := _find_anim(c)
        if r:
            return r
    return null


func _play(key: String, blend: float = 0.15) -> void:
    if anim and anim.has_animation(key):
        cur = key
        anim.play(key, blend)


func _set_status(s: String) -> void:
    Engine.set_meta("gun_status", s)


func _find_skel(n: Node) -> Skeleton3D:
    if n is Skeleton3D:
        return n
    for c in n.get_children():
        var r := _find_skel(c)
        if r:
            return r
    return null


# daayen ya baayen haath ki haddi (ungliyan nahi)
func _find_hand(left: bool) -> int:
    var word := "left" if left else "right"
    var c := "l" if left else "r"
    for i in skel.get_bone_count():
        var b := skel.get_bone_name(i).to_lower()
        if b.find("hand") == -1:
            continue
        var skip := false
        for f in ["thumb", "index", "middle", "ring", "pinky", "little"]:
            if b.find(f) != -1:
                skip = true
        if skip:
            continue
        if b.find(word) != -1 or b.ends_with("_" + c) or b.ends_with("." + c) or b.begins_with(c + "_"):
            return i
    return -1


# haath se upar: [upper arm, forearm, hand]. "twist" haddiyan chhor di jati hain
func _arm(h: int) -> Array:
    if h < 0:
        return []
    var chain: Array = []
    var p := skel.get_bone_parent(h)
    while p >= 0 and chain.size() < 2:
        if skel.get_bone_name(p).to_lower().find("twist") == -1:
            chain.push_front(p)
        p = skel.get_bone_parent(p)
    if chain.size() < 2:
        return []
    chain.append(h)
    return chain


func _bone_pos(i: int) -> Vector3:
    return skel.get_bone_global_pose(i).origin


# haddi ko aise ghumao ke "child" wala point "goal" ki taraf ho (skeleton space)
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


# do haddiyon wala IK: haath "goal" (world) par, kohni "pole" (world rukh) ki taraf
func _reach(arm: Array, goal: Vector3, pole: Vector3, fingers: Vector3) -> void:
    if arm.is_empty():
        return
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
    # hatheli/ungliyan rifle ki taraf
    var kids := skel.get_bone_children(arm[2])
    if kids.is_empty():
        return
    var finger: int = kids[0]
    for k in kids:
        if skel.get_bone_name(k).to_lower().find("middle") != -1:
            finger = k
    _point_bone(arm[2], finger, _bone_pos(arm[2]) + (inv.basis * fingers).normalized())


# reerh ki haddiyon ko ghumata hai; bar bar chalne par ghumao jama nahi hota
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


func _release_arms() -> void:
    for bone_name in ["Spine", "Chest", "Neck"]:
        var i := skel.find_bone(bone_name)
        if i >= 0:
            skel.reset_bone_pose(i)
    turn_set.clear()
    for arm in [arm_r, arm_l]:
        for bone in arm:
            skel.reset_bone_pose(bone)


func _build_buttons() -> void:
    buttons = CanvasLayer.new()
    buttons.layer = 9
    var root := Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    buttons.add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    aim_btn = _button(root, "AIM", -920.0, -500.0)
    aim_btn.pressed.connect(_on_aim)
    ruler = ZoomRuler.new()
    ruler.gun = self
    root.add_child(ruler)
    _button(root, "MELEE", -690.0, -500.0).pressed.connect(_on_melee)
    holster_btn = _button(root, "HOLSTER", -920.0, -620.0)
    holster_btn.pressed.connect(_on_holster)
    _button(root, "INSPECT", -690.0, -620.0).pressed.connect(_on_inspect)
    # main ke neeche, taake camera aur doosri ungli wale button theek chalein
    main_node.add_child.call_deferred(buttons)


func _button(root: Control, text: String, x: float, y: float) -> Button:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size", 36)
    root.add_child(b)
    b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    b.offset_left = x
    b.offset_right = x + 210.0
    b.offset_top = y
    b.offset_bottom = y + 100.0
    return b


func _reloading() -> bool:
    var combat: Node = main_node.get("combat")
    if combat == null:
        return false
    var r: float = combat.get("reload_left")
    var e: float = combat.get("empty_left")
    return r > 0.0 or e > 0.0


func _on_aim() -> void:
    if holstered:
        return
    ruler.value = 0.0 if ruler.value > 0.0 else 0.35
    aiming = ruler.value > 0.0
    if aiming:
        main_node.set("run_on", false)


# zoom mein hero aur rifle gayab, sirf nishan; bahar aate hi wapas
func _set_scope(on: bool) -> void:
    if on:
        var p := main_node.get("player") as Node3D
        var c := main_node.get("cam") as Camera3D
        if p == null or c == null:
            return
        p.visible = false
        (c.get_parent() as SpringArm3D).spring_length = 0.0
    elif scoped:
        (main_node.get("player") as Node3D).visible = true
        var arm := (main_node.get("cam") as Camera3D).get_parent() as SpringArm3D
        arm.spring_length = 7.5 if main_node.get("driving") else 5.0
    scoped = on


func _on_holster() -> void:
    if melee_left > 0.0:
        return
    if holstered and bool(main_node.get("dying")):
        return    # girte waqt bandook dobara nahi nikalti
    holstered = not holstered
    aiming = false
    holster_btn.text = "DRAW" if holstered else "HOLSTER"
    if holstered:
        _play("holster", 0.1)
        if skel:
            _release_arms()
    else:
        model.visible = true
        _play("equip", 0.0)


func _on_melee() -> void:
    if holstered or melee_left > 0.0 or _reloading():
        return
    aiming = false
    melee_left = MELEE_TIME
    melee_done = false
    _look_ahead()
    aim_t = MELEE_TIME
    _face_aim()
    _play("melee", 0.05)


func _on_inspect() -> void:
    if holstered or aiming or melee_left > 0.0 or _reloading():
        return
    _play("inspect")


func _look_ahead() -> void:
    var cam := main_node.get("cam") as Camera3D
    if cam:
        aim_dir = -cam.global_transform.basis.z


func _melee_hit() -> void:
    var combat: Node = main_node.get("combat")
    var player := main_node.get("player") as Node3D
    if combat == null or player == null:
        return
    var holder := combat.get("holder") as Node3D
    if holder == null:
        return
    var yaw: float = main_node.get("cam_yaw")
    var fwd := Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
    for n in holder.get_children():
        var e := n as Node3D
        if e == null or not e.has_method("take_damage") or e.get("dead"):
            continue
        var to_e: Vector3 = e.global_position - player.global_position
        to_e.y = 0.0
        if to_e.length() > MELEE_RANGE or fwd.dot(to_e.normalized()) < 0.3:
            continue
        e.call("take_damage", MELEE_DAMAGE, e.global_position + Vector3(0, 1.2, 0), fwd, false)
        var snd := combat.get("snd_hit") as AudioStreamPlayer
        if snd:
            snd.play()
        Input.vibrate_handheld(60)
        return    # ek waar, ek dushman


# combat.gd goli chalane se pehle poochta hai
func ready_to_fire() -> bool:
    if holstered:
        _on_holster()    # FIRE dabane par rifle pehle nikle
        return false
    if melee_left > 0.0:
        return false
    return not (cur == "equip" and anim != null and anim.is_playing())


# combat.gd har goli par bulata hai
func kick(dir: Vector3) -> void:
    aim_dir = dir
    aim_t = AIM_HOLD
    _face_aim()
    _place()
    if anim:
        anim.stop()
    _play("aim_fire" if aiming else "fire", 0.0)


func muzzle_pos() -> Vector3:
    if body:
        return body.global_transform * MUZZLE
    return model.global_transform * MUZZLE if model else global_position


func _face_aim() -> void:
    var player := main_node.get("player") as Node3D
    if player:
        player.rotation.y = atan2(-aim_dir.x, -aim_dir.z)


func _process(delta: float) -> void:
    var was_hidden := not visible
    var in_car: bool = bool(main_node.get("driving"))
    visible = not in_car
    if buttons:
        buttons.visible = not in_car
    if in_car:
        cur = ""
        aiming = false
        if ruler:
            ruler.value = 0.0
        _set_scope(false)
        if skel and not was_hidden:
            _release_arms()    # gaari mein baithne ki animation saaf chale
        melee_left = 0.0
        return
    if was_hidden and not holstered:
        _play("equip", 0.0)

    if main_node.get("run_on"):
        aiming = false
    aim_btn.text = "AIM ON" if aiming else "AIM"
    # rocket launcher ke liye bhi zoom ruler
    var rocket := get_tree().get_first_node_in_group("rocket")
    var no_gun: bool = holstered and not (rocket != null and bool(rocket.get("on")))
    if main_node.get("run_on") or no_gun or melee_left > 0.0:
        ruler.value = 0.0
    aiming = ruler.value > 0.0
    ruler.visible = not no_gun
    aim_btn.text = "AIM ON" if aiming else "AIM"

    if melee_left > 0.0:
        melee_left -= delta
        if not melee_done and MELEE_TIME - melee_left >= MELEE_HIT_AT:
            melee_done = true
            _melee_hit()

    aim_t = maxf(aim_t - delta, 0.0)
    if aiming:
        _look_ahead()
        aim_t = maxf(aim_t, 0.05)
    if aim_t > 0.0:
        _face_aim()

    # AIM zoom (main.gd band hone par khud wapas la deta hai)
    var cam := main_node.get("cam") as Camera3D
    if cam:
        if aiming:
            fov_now = lerpf(fov_now, lerpf(45.0, 5.0, ruler.value), clampf(12.0 * delta, 0.0, 1.0))
            cam.fov = fov_now
        else:
            fov_now = cam.fov
        # zoom mein door ki gaari dabba nahin, poori gaari dikhe
        var k := 60.0 / maxf(cam.fov, 1.0) if aiming else 1.0
        if absf(k - zoom_k) > 0.25:
            zoom_k = k
            preload("res://sedan.gd").zoom_range(get_tree(), k)

    _animate()
    _place()
    _set_scope(aiming)
    var hero := main_node.get("player") as Node3D
    if model and (aiming or (hero and not hero.visible)):
        model.visible = false


# kaun si animation chale
func _animate() -> void:
    var player := main_node.get("player") as CharacterBody3D
    var combat: Node = main_node.get("combat")
    if anim == null or player == null:
        return
    if holstered:
        if cur != "holster":
            _play("holster", 0.1)
        elif not anim.is_playing():
            model.visible = false
        return
    model.visible = true
    var playing := anim.is_playing()
    var empty_t: float = combat.get("empty_left") if combat else 0.0
    var reload_t: float = combat.get("reload_left") if combat else 0.0

    if mag and cur != "reload":
        mag.position = Vector3.ZERO    # reload beech mein ruke to magazine wapas
    if (cur == "fire" or cur == "aim_fire") and playing:
        return
    if empty_t > 0.0:
        if cur != "empty":
            _play("empty", 0.05)
        return
    if reload_t > 0.0:
        if cur != "reload":
            _play("reload", 0.05)
            anim.seek(clampf(RELOAD_TIME - reload_t, 0.0, RELOAD_TIME), true)
        return
    if melee_left > 0.0 or (cur == "equip" and playing):
        return

    var speed := Vector2(player.velocity.x, player.velocity.z).length()
    if cur == "inspect" and playing and speed <= 0.3 and not aiming:
        return
    var want := "idle"
    if aiming:
        want = "aim"
    elif aim_t <= 0.0 and speed > 6.0:
        want = "run"
    elif aim_t <= 0.0 and speed > 0.3:
        want = "walk"
    if want != cur:
        _play(want)


# crosshair ke neeche duniya ka kaun sa point hai
func _physics_process(_delta: float) -> void:
    if main_node == null or model == null:
        return
    var cam := main_node.get("cam") as Camera3D
    var player := main_node.get("player") as CharacterBody3D
    var combat: Node = main_node.get("combat")
    if cam == null or player == null or combat == null:
        return
    var screen: Vector2 = combat.call("_aim_point")
    var from := cam.project_ray_origin(screen)
    var dir := cam.project_ray_normal(screen)
    var q := PhysicsRayQueryParameters3D.create(from, from + dir * 70.0)
    q.exclude = [player.get_rid()]
    var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
    target = from + dir * 70.0
    # bohot qareeb wali cheez (hero ke peeche/saath) par rifle na murre
    if not hit.is_empty():
        var p: Vector3 = hit["position"]
        if from.distance_to(p) > from.distance_to(player.global_position + Vector3(0, 1.4, 0)) + 1.5:
            target = p
    has_target = true


func _place() -> void:
    var player := main_node.get("player") as CharacterBody3D
    if player == null or model == null:
        return

    if skel and not holstered:
        _turn_bone("Spine", TORSO_TURN * 0.5)
        _turn_bone("Chest", TORSO_TURN * 0.5)
        _turn_bone("Neck", -TORSO_TURN)    # sar seedha nishane ki taraf

    var shoulders: Vector3 = player.global_transform * NO_HAND
    if not arm_r.is_empty() and not arm_l.is_empty():
        shoulders = skel.global_transform * ((_bone_pos(arm_r[0]) + _bone_pos(arm_l[0])) * 0.5)

    var yaw: float = player.global_rotation.y
    var pitch := -0.55    # daudte waqt: naali neeche
    var running: bool = main_node.get("run_on") and aim_t <= 0.0
    var hb := Basis(Vector3.UP, yaw)
    var grip_pos := shoulders + hb * HOLD

    # FIRE / AIM na ho to rifle jism ke saath rahe, warna camera ghumane par haath peeche chale jate hain
    var carry: bool = not running and aim_t <= 0.0
    if carry:
        pitch = CARRY_PITCH
        var view := main_node.get("cam") as Camera3D
        if view:
            var look := -view.global_transform.basis.z
            var facing := -(hb * Vector3.FORWARD).dot(Vector3(look.x, 0.0, look.z).normalized())
            grip_pos.y += FRONT_RAISE * smoothstep(0.7, 0.97, facing)

    # crosshair ki taraf: naali se nishane tak ki seedhi line
    if not running and not carry and has_target:
        var muzzle_from_grip: Vector3 = (MUZZLE - GRIP) * LENGTH
        var d := target - grip_pos
        for i in 2:
            yaw = atan2(-d.x, -d.z)
            pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.1, 1.1)
            var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
            grip_pos = shoulders + turn * HOLD
            d = target - (grip_pos + turn * muzzle_from_grip)
        yaw = atan2(-d.x, -d.z)
        pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.1, 1.1)

    var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
    global_transform = Transform3D(b, grip_pos - b * (GRIP * LENGTH))

    # dono haath rifle par
    if holstered or skel == null or body == null:
        return
    var right := b.x
    var up := b.y
    var fwd := -b.z
    var r_goal: Vector3 = body.global_transform * GRIP
    r_goal += right * R_WRIST.x + up * R_WRIST.y + fwd * R_WRIST.z
    var l_goal: Vector3 = body.global_transform * FOREGRIP
    l_goal += right * L_WRIST.x + up * L_WRIST.y + fwd * L_WRIST.z
    if cur == "reload" and mag and anim.is_playing():
        var t := anim.current_animation_position / RELOAD_TIME
        if t > 0.15 and t < 0.7:
            l_goal = mag.global_transform * MAG_POINT
    var down := Vector3.DOWN
    _reach(arm_r, r_goal, down + right * 0.7 - fwd * 0.3, fwd - right * 0.3)
    _reach(arm_l, l_goal, down - right * 0.6, fwd * 0.5 + right)
