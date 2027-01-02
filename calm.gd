extends Node
# Race aur Survival ke waqt shehar khali: na traffic, na police, na aam log.
# Khari gaariyan, aap, guard aur saathi rehte hain. Engine meta "quiet" se sab ko pata chalta hai.

var main_node: Node
var t := 0.0
var on := false
var premium := false
var sweep_t := 0.0


func _ready() -> void:
    main_node = get_parent()
    Engine.set_meta("quiet", false)


func _mission_on() -> bool:
    for c in main_node.get_children():
        var sc: Script = c.get_script()
        if sc == null or c.is_queued_for_deletion():
            continue
        if sc.resource_path == "res://race.gd" and str(c.get("state")) in ["gather", "count", "run"]:
            return true
        if sc.resource_path == "res://waves.gd" and not bool(c.get("over")):
            return true
    return false


# aap ki chhori hui gaari: 40 second baad, aur aap door hon, to sadak se hata do
func _sweep(step: float) -> void:
    var player := main_node.get("player") as Node3D
    if player == null:
        return
    for n in get_tree().get_nodes_in_group("vehicles"):
        var v := n as Node3D
        if v == null or not v.has_meta("used") or v.has_meta("taxi") or v.has_meta("ambulance"):
            continue
        var m := int(v.get("mode"))
        if m != 0 and m != 3:      # sirf khari ya rukti hui
            continue
        var age := float(v.get_meta("left_t", 0.0)) + step
        v.set_meta("left_t", age)
        if age >= 40.0 and v.global_position.distance_to(player.global_position) > 60.0:
            v.queue_free()


func _process(delta: float) -> void:
    sweep_t += delta
    if sweep_t >= 1.0:
        _sweep(sweep_t)
        sweep_t = 0.0
    t -= delta
    if t > 0.0:
        return
    t = 0.25
    var now := _mission_on()
    _premium(now and not bool(Engine.get_meta("fast", true)))
    if now == false and on == false:
        return
    on = now
    Engine.set_meta("quiet", now)
    # naye block ke log bhi pakre jayen, is liye mission mein baar baar
    for p in get_tree().get_nodes_in_group("civil"):
        var n := p as Node3D
        if n == null or bool(n.get("dead")):
            continue
        n.visible = not now
        n.process_mode = Node.PROCESS_MODE_DISABLED if now else Node.PROCESS_MODE_INHERIT
        var body := n.get("body") as CollisionObject3D
        if body:
            body.collision_layer = 0 if now else 2


# Graphics High ho to mission mein sab se behtar tasveer: poori HD, saaf kinare, zyada chamak (glow)
func _premium(want: bool) -> void:
    if not want and not premium:
        return
    premium = want
    var env: Environment = main_node.get("env")
    var cam: Camera3D = main_node.get("cam")
    if want:      # Settings badlein to bhi mission mein yehi rahe
        var vp := get_viewport()
        vp.scaling_3d_scale = 1.0
        vp.msaa_3d = Viewport.MSAA_2X
        if env:
            env.glow_enabled = true
            env.glow_intensity = 1.0
            env.glow_strength = 1.0
            env.glow_bloom = 0.2
            env.glow_hdr_threshold = 0.85
        if cam and not bool(Engine.get_meta("track_on", false)):
            cam.far = 500.0
        return
    # mission khatam: pehle wali settings wapas
    if env:
        env.glow_intensity = 0.6
        env.glow_strength = 0.9
        env.glow_bloom = 0.02
        env.glow_hdr_threshold = 0.95
    for c in main_node.get_children():
        var sc: Script = c.get_script()
        if sc and sc.resource_path == "res://settings_menu.gd":
            c.call("_apply")
