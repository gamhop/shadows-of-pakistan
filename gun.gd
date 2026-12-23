extends Node3D

# Hero ki rifle: daayen haath ke sath chalti hai.
# Animations GLB ke andar: idle, walk, run, fire, reload, equip, inspect,
# aim, aim_fire, holster, melee, empty. Buttons: AIM, MELEE, HOLSTER, INSPECT.
# Model: res://assets/models/rifle.glb (naali -Z ki taraf)

const MODEL_PATH := "res://assets/models/rifle.glb"
const LENGTH := 0.9                          # rifle ki lambai (meter)
const GRIP := Vector3(0.0, -0.093, 0.233)    # model mein pistol grip ki jagah
const MUZZLE := Vector3(0.0, 0.036, -0.5)    # model mein naali ka sira
const HAND_FIX := Vector3(0.0, -0.03, 0.0)   # haath mein ooper/neeche adjust
const NO_HAND := Vector3(0.22, 1.05, -0.2)   # haath ki haddi na mile to yahan
const RELOAD_TIME := 1.8                     # combat.gd wale ke barabar
const AIM_HOLD := 0.35                       # goli ke baad itni der seedhi rahe
const AIM_FOV := 40.0                        # AIM par zoom (chhota = zyada zoom)
const MELEE_DAMAGE := 60.0
const MELEE_RANGE := 2.2
const MELEE_TIME := 0.55
const MELEE_HIT_AT := 0.2                    # animation shuru hone ke kitni der baad chot lage

var main_node: Node
var model: Node3D
var skel: Skeleton3D
var hand := -1
var anim: AnimationPlayer
var mag: Node3D
var cur := ""
var aim_t := 0.0
var aim_dir := Vector3.FORWARD
var body: Node3D
var aiming := false
var holstered := false
var fov_now := 60.0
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
        hand = _find_hand()
    var st := "gun: ok" if hand >= 0 else "gun: ok, hand not found"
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


# daayen haath ki haddi (ungliyan nahi)
func _find_hand() -> int:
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
        if b.find("right") != -1 or b.ends_with("_r") or b.ends_with(".r") or b.begins_with("r_"):
            return i
    return -1


func _build_buttons() -> void:
    buttons = CanvasLayer.new()
    buttons.layer = 9
    var root := Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    buttons.add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    aim_btn = _button(root, "AIM", -920.0, -500.0)
    aim_btn.pressed.connect(_on_aim)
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
    aiming = not aiming
    if aiming:
        main_node.set("run_on", false)


func _on_holster() -> void:
    if melee_left > 0.0:
        return
    holstered = not holstered
    aiming = false
    holster_btn.text = "DRAW" if holstered else "HOLSTER"
    if holstered:
        _play("holster", 0.1)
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
        melee_left = 0.0
        return
    if was_hidden and not holstered:
        _play("equip", 0.0)

    if main_node.get("run_on"):
        aiming = false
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
            fov_now = lerpf(fov_now, AIM_FOV, clampf(12.0 * delta, 0.0, 1.0))
            cam.fov = fov_now
        else:
            fov_now = cam.fov

    _animate()
    _place()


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


func _place() -> void:
    var player := main_node.get("player") as CharacterBody3D
    if player == null or model == null:
        return
    var yaw: float = player.global_rotation.y
    var pitch := -0.12           # aaram ki halat: naali thori neeche

    # goli chalate waqt nishane ki taraf
    if aim_t > 0.0:
        yaw = atan2(-aim_dir.x, -aim_dir.z)
        pitch = asin(clampf(aim_dir.y, -1.0, 1.0))

    var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
    var hand_pos: Vector3 = player.global_transform * NO_HAND
    if skel and hand >= 0:
        hand_pos = skel.global_transform * skel.get_bone_global_pose(hand).origin
    global_transform = Transform3D(b, hand_pos + HAND_FIX - b * (GRIP * LENGTH))
