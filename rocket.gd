extends Node3D

# Rocket launcher (assets/models/rocket_launcher.glb, vinish.dev, CC BY 4.0).
# GUN menu mein ROCKET dabayein, FIRE se rocket chalta hai. 8 rocket, har 15s ek wapas.

const PATH := "res://assets/models/rocket_launcher.glb"
const MAX_ROCKETS := 8
const WAIT := 2.0
const REFILL := 15.0
const SPEED := 45.0
const BLAST := 7.0

var main_node: Node
var on := false
var left := MAX_ROCKETS
var wait := 0.0
var refill_t := 0.0
var model: Node3D
var loaded: Node3D            # launcher ke andar wala rocket
var flying: Array = []        # [node, rukh, umar]
var target := Vector3.ZERO
var arms_used := false
var boom_sound: AudioStream
var fire_sound: AudioStream


func _ready() -> void:
    add_to_group("rocket")
    process_priority = 11     # gun ke baad
    main_node = get_parent()
    if not ResourceLoader.exists(PATH):
        return
    var scene := load(PATH) as PackedScene
    if scene == null:
        return
    model = Node3D.new()
    var inner := scene.instantiate() as Node3D
    inner.rotation.y = PI     # model ka aage +Z hai
    model.add_child(inner)
    model.visible = false
    add_child(model)
    loaded = inner.find_child("Rocket", true, false) as Node3D
    boom_sound = _noise(0.9, 5.0, 0.12)
    fire_sound = _noise(0.5, 7.0, 0.5)
    var real := preload("res://real_snd.gd")
    var boom = real.mix_of(["explosion_crunch_01", "explosion_crunch_02", "explosion_crunch_03"])
    if boom:
        boom_sound = boom
    var shot = real.one("howitzer_02")
    if shot:
        fire_sound = shot


func ready_ok() -> bool:
    return model != null


func _gun() -> Node:
    return get_tree().get_first_node_in_group("gun")


func toggle() -> void:
    if model == null or bool(main_node.get("driving")) or bool(main_node.get("dying")):
        return
    var gun := _gun()
    if on:
        _off()
        if gun and gun.get("holstered"):
            gun.call("_on_holster")
    else:
        var eco = main_node.get("economy")
        if eco and not eco.call("has_arm", "rocket"):
            var sv = main_node.get("survival")
            if sv:
                sv.call("_show_toast", "Buy the Rocket Launcher in the Showroom")
            return
        if gun and not gun.get("holstered"):
            gun.call("_on_holster")
        on = true
        var combat = main_node.get("combat")
        if combat:
            combat.set("cooldown", 1.0)


func _off() -> void:
    on = false
    model.visible = false
    var gun := _gun()
    if gun and gun.get("ruler"):
        gun.get("ruler").set("value", 0.0)    # rocket ka zoom bandook par na rahe
    if arms_used and gun and gun.get("skel"):
        gun.call("_release_arms")
    arms_used = false
    var combat = main_node.get("combat")
    if combat:
        combat.set("cooldown", 0.3)


func _physics_process(delta: float) -> void:
    if model == null:
        return
    wait = maxf(wait - delta, 0.0)
    if left < MAX_ROCKETS:
        refill_t += delta
        if refill_t >= REFILL:
            refill_t = 0.0
            left += 1
    _fly(delta)
    if not on or bool(main_node.get("driving")):
        return
    var combat = main_node.get("combat")
    var player := main_node.get("player") as CharacterBody3D
    var cam := main_node.get("cam") as Camera3D
    if combat == null or player == null or cam == null:
        return
    combat.set("cooldown", 1.0)    # rifle ki goli band
    var screen: Vector2 = combat.call("_aim_point")
    var from := cam.project_ray_origin(screen)
    var dir := cam.project_ray_normal(screen)
    target = from + dir * 120.0
    var q := PhysicsRayQueryParameters3D.create(from, target)
    q.exclude = [player.get_rid()]
    var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
    if not hit.is_empty():
        var p: Vector3 = hit["position"]
        if from.distance_to(p) > from.distance_to(player.global_position) + 1.5:
            target = p
    if int(combat.get("fire_touch")) != -1 and wait <= 0.0:
        _launch()


func _process(_delta: float) -> void:
    if model == null:
        return
    var gun := _gun()
    if on and gun and not gun.get("holstered"):
        _off()                      # rifle wapas nikal li
    if on and bool(main_node.get("dying")):
        _off()                      # marte waqt launcher band
    if not on:
        return
    var player := main_node.get("player") as Node3D
    if player == null or bool(main_node.get("driving")):
        if model.visible:
            _off()
            on = true               # gaari se utre to launcher phir haath mein
        return
    model.visible = (main_node.get("player") as Node3D).visible    # zoom ya camera qareeb ho to chhupa
    if loaded:
        loaded.visible = wait <= 0.0 and left > 0
    var fire_combat = main_node.get("combat")
    if fire_combat and int(fire_combat.get("fire_touch")) != -1 and not main_node.get("run_on"):
        var to := target - player.global_position    # fire karte waqt nishane ki taraf
        if Vector2(to.x, to.z).length() > 0.5:
            player.rotation.y = atan2(-to.x, -to.z)

    var shoulder: Vector3 = player.global_transform * Vector3(0.2, 1.42, 0.0)
    var skel: Skeleton3D = gun.get("skel") if gun else null
    var arm_r: Array = gun.get("arm_r") if gun else []
    var arm_l: Array = gun.get("arm_l") if gun else []
    if skel and not arm_r.is_empty():
        shoulder = skel.global_transform * skel.get_bone_global_pose(arm_r[0]).origin
    var d := target - shoulder
    var yaw: float = player.global_rotation.y
    var pitch := -0.1
    var ahead := -player.global_transform.basis.z
    var front := Vector2(ahead.x, ahead.z).dot(Vector2(d.x, d.z).normalized()) > 0.3
    if front and not main_node.get("run_on") and d.length() > 2.0:
        yaw = atan2(-d.x, -d.z)
        pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.7, 0.9)
    var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
    model.global_transform = Transform3D(b, shoulder + b * Vector3(0.0, -0.01, -0.02))

    var melee_busy := false
    for c in main_node.get_children():
        var s: Script = c.get_script()
        if s and s.resource_path == "res://melee.gd":
            melee_busy = str(c.get("kind")) != ""
    if skel == null or arm_r.is_empty() or arm_l.is_empty() or melee_busy:
        return
    arms_used = true
    var down := Vector3.DOWN
    gun.call("_reach", arm_r, shoulder + b * Vector3(0.02, -0.08, -0.22), down + b.x * 0.7, -b.z - b.x * 0.3)
    gun.call("_reach", arm_l, shoulder + b * Vector3(-0.03, -0.06, -0.36), down - b.x * 0.6, -b.z * 0.5 + b.x)


# ------------------------------------------------------------ rocket
func _launch() -> void:
    if left <= 0:
        wait = 1.0
        var sv = main_node.get("survival")
        if sv:
            sv.call("_show_toast", "Out of rockets, wait a moment")
        return
    left -= 1
    wait = WAIT
    var muzzle: Vector3 = model.global_transform * Vector3(0.0, 0.12, -0.75)
    var dir := (target - muzzle).normalized()
    var shot := Node3D.new()
    if loaded:
        var body := loaded.duplicate() as Node3D
        body.visible = true
        body.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
        shot.add_child(body)
    var glow := OmniLight3D.new()
    glow.light_color = Color(1.0, 0.6, 0.2)
    glow.light_energy = 3.0
    glow.omni_range = 6.0
    glow.position = Vector3(0, 0, 0.2)
    shot.add_child(glow)
    add_child(shot)
    var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
    shot.global_transform = Transform3D(Basis.looking_at(dir, up), muzzle)
    flying.append([shot, dir, 0.0])
    _play(fire_sound, muzzle)
    Input.vibrate_handheld(80)


func _fly(delta: float) -> void:
    if flying.is_empty():
        return
    var player := main_node.get("player") as CharacterBody3D
    var space := get_world_3d().direct_space_state
    for f in flying.duplicate():
        var shot: Node3D = f[0]
        var dir: Vector3 = f[1]
        f[2] += delta
        var from := shot.global_position
        var to := from + dir * SPEED * delta
        var q := PhysicsRayQueryParameters3D.create(from, to)
        if player:
            q.exclude = [player.get_rid()]
        var hit := space.intersect_ray(q)
        var at := to
        var boom: bool = f[2] > 3.0 or to.y <= 0.05
        if not hit.is_empty():
            at = hit["position"]
            boom = true
        for c in get_tree().get_nodes_in_group("police_car"):
            var car := c as Node3D
            if car and (car.global_position + Vector3(0, 0.8, 0)).distance_to(to) < 2.2:
                at = to
                boom = true
        shot.global_position = at
        if boom:
            flying.erase(f)
            shot.queue_free()
            _explode(at)


func _explode(at: Vector3) -> void:
    var ball := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 1.0
    sm.height = 2.0
    sm.radial_segments = 16
    sm.rings = 8
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.albedo_color = Color(1.0, 0.55, 0.1, 0.9)
    sm.material = m
    ball.mesh = sm
    add_child(ball)
    ball.global_position = at
    ball.scale = Vector3.ONE * 0.5
    var light := OmniLight3D.new()
    light.light_color = Color(1.0, 0.6, 0.2)
    light.light_energy = 8.0
    light.omni_range = 18.0
    ball.add_child(light)
    var tw := ball.create_tween()
    tw.set_parallel(true)
    tw.tween_property(ball, "scale", Vector3.ONE * 4.0, 0.35)
    tw.tween_property(m, "albedo_color", Color(0.2, 0.2, 0.2, 0.0), 0.6)
    tw.tween_property(light, "light_energy", 0.0, 0.5)
    tw.chain().tween_callback(ball.queue_free)
    _play(boom_sound, at)
    Input.vibrate_handheld(200)
    _damage(at)


func _damage(at: Vector3) -> void:
    get_tree().call_group("asar", "blast", at)
    get_tree().call_group("civil", "blast", at)
    var combat = main_node.get("combat")
    var police := get_tree().get_first_node_in_group("police")
    var at_war := false
    if police:
        at_war = police.call("_enemy_near", at, 45.0)
    if combat:
        var holder = combat.get("holder")
        if holder and is_instance_valid(holder):
            for e in holder.get_children():
                if e is Node3D and e.has_method("take_damage") and not e.get("dead"):
                    var away: Vector3 = e.global_position - at
                    if away.length() < BLAST:
                        e.call("take_damage", 200.0, e.global_position + Vector3(0, 1.0, 0), away.normalized(), false)
    var wrecked := false
    for c in get_tree().get_nodes_in_group("police_car"):
        var car := c as Node3D
        if car and car.global_position.distance_to(at) < BLAST:
            car.queue_free()
            wrecked = true
    if police:
        if wrecked:
            police.call("report", "police_car", at)
        elif not at_war:
            police.call("report", "blast", at)
    # khud bhi qareeb ho to chot
    var player := main_node.get("player") as Node3D
    if player and not bool(main_node.get("driving")) and player.global_position.distance_to(at) < 4.0:
        main_node.set("health", maxf(float(main_node.get("health")) - 30.0, 5.0))


# ------------------------------------------------------------ awaaz
func _noise(length: float, fade: float, soft: float) -> AudioStreamWAV:
    var rate := 11025
    var n := int(rate * length)
    var data := PackedByteArray()
    data.resize(n * 2)
    var low := 0.0
    for i in n:
        low = lerpf(low, randf_range(-1.0, 1.0), soft)
        var v := clampf(low * exp(-float(i) / rate * fade) * 2.5, -1.0, 1.0)
        data.encode_s16(i * 2, int(v * 30000.0))
    var w := AudioStreamWAV.new()
    w.format = AudioStreamWAV.FORMAT_16_BITS
    w.mix_rate = rate
    w.data = data
    return w


func _play(stream: AudioStream, at: Vector3) -> void:
    var s := AudioStreamPlayer3D.new()
    s.stream = stream
    s.unit_size = 14.0
    s.max_distance = 200.0
    add_child(s)
    s.global_position = at
    s.finished.connect(s.queue_free)
    s.play()
