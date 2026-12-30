extends CanvasLayer
# Survival Waves: each wave brings more enemies. Stay alive, earn money.

const EnemyScript := preload("res://enemy.gd")
const PATH := "user://waves.cfg"
const MAX_ALIVE := 8        # more than this would slow the phone
const BREAK := 10.0
const SPAWN_NEAR := 20.0
const SPAWN_FAR := 32.0
const TOO_FAR := 90.0

var main_node: Node
var wave := 0
var to_spawn := 0
var wait := 5.0
var tick := 0.0
var best := 0
var over := false
var enemies: Array = []
var rng := RandomNumberGenerator.new()
var info: Label
var note: Label
var note_t := 0.0


func _ready() -> void:
    layer = 8
    main_node = get_parent()
    rng.randomize()
    var cfg := ConfigFile.new()
    if cfg.load(PATH) == OK:
        best = int(cfg.get_value("waves", "best", 0))
    info = _label(30, Color(1.0, 0.85, 0.4), 110.0)
    note = _label(48, Color.WHITE, 200.0)
    _say("SURVIVAL: get ready!", 4.0)


func _label(size: int, color: Color, top: float) -> Label:
    var l := Label.new()
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    l.add_theme_color_override("font_outline_color", Color.BLACK)
    l.add_theme_constant_override("outline_size", 8)
    add_child(l)
    l.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    l.offset_top = top
    l.offset_bottom = top + size + 20.0
    return l


func _say(text: String, seconds: float) -> void:
    note.text = text
    note_t = seconds


func _process(delta: float) -> void:
    note_t -= delta
    note.visible = note_t > 0.0
    var player := main_node.get("player") as Node3D
    if player == null or over:
        return
    var health: float = main_node.get("health")
    if health <= 0.0:
        over = true
        var done := maxi(wave - 1, 0)
        _say("You survived %d waves  (best %d)" % [done, maxi(best, done)], 6.0)
        _keep(done)
        return
    var alive := _alive(player)
    info.text = "WAVE %d   |   Enemies %d   |   Best %d" % [wave, alive + to_spawn, best]
    if to_spawn == 0 and alive == 0:
        if wait <= 0.0:    # a wave was just cleared
            var prize := wave * 500
            _reward(prize)
            _keep(wave)
            _say("Wave %d cleared!  +Rs %d" % [wave, prize], 4.0)
            wait = BREAK
        else:
            wait -= delta
            if wait <= 0.0:
                wave += 1
                to_spawn = 3 + (wave - 1) * 2
                wait = 0.0
                _say("WAVE %d" % wave, 3.0)
        return
    tick -= delta
    if tick <= 0.0 and to_spawn > 0 and alive < MAX_ALIVE:
        tick = 1.2
        _spawn(player)


# living enemies; the ones left far behind are brought back later
func _alive(player: Node3D) -> int:
    var keep: Array = []
    for e in enemies:
        if not is_instance_valid(e) or bool(e.get("dead")):
            continue
        if (e as Node3D).global_position.distance_to(player.global_position) > TOO_FAR:
            e.queue_free()
            to_spawn += 1
            continue
        keep.append(e)
    enemies = keep
    return enemies.size()


# a free spot on the ground that the enemy can walk straight from
func _spawn(player: Node3D) -> void:
    var space := player.get_world_3d().direct_space_state
    var here := player.global_position
    for i in 16:
        var turn := rng.randf() * TAU
        var spot := here + Vector3(cos(turn), 0.0, sin(turn)) * rng.randf_range(SPAWN_NEAR, SPAWN_FAR)
        var down := PhysicsRayQueryParameters3D.create(spot + Vector3(0, 30.0, 0), spot + Vector3(0, -6.0, 0))
        var floor_hit := space.intersect_ray(down)
        if floor_hit.is_empty():
            continue
        var ground: Vector3 = floor_hit["position"]
        if absf(ground.y - here.y) > 1.5:    # a roof or a hole
            continue
        var path := PhysicsRayQueryParameters3D.create(here + Vector3(0, 1.0, 0), ground + Vector3(0, 1.0, 0))
        if player is CollisionObject3D:
            path.exclude = [(player as CollisionObject3D).get_rid()]
        if i < 12 and not space.intersect_ray(path).is_empty():
            continue
        var combat := get_tree().get_first_node_in_group("combat")
        var home: Node = combat.get("holder") if combat else null
        if home == null or not home.is_inside_tree():    # guns only aim at enemies kept here
            return
        var e = EnemyScript.new()
        e.set("hunter", true)
        e.set("holds_fire", wave < 3)    # first two waves only punch
        home.add_child(e)
        e.global_position = ground + Vector3(0, 0.1, 0)
        enemies.append(e)
        to_spawn -= 1
        return


func _reward(amount: int) -> void:
    for c in main_node.get_children():
        var s: Script = c.get_script()
        if s and s.resource_path == "res://economy.gd":
            c.call("add_money", amount)
            return


func _keep(done: int) -> void:
    if done <= best:
        return
    best = done
    var cfg := ConfigFile.new()
    cfg.set_value("waves", "best", best)
    cfg.save(PATH)


func stop() -> void:
    for e in enemies:
        if is_instance_valid(e):
            e.queue_free()
    enemies.clear()
    queue_free()
