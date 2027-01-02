extends CanvasLayer

# Gaari ya bike se hare ghere mein aayein: 3, 2, 1, phir 2 chakkar.

const Roads := preload("res://roads.gd")
const SAVE := "user://race.json"
const LAPS := 2
const REWARD := 1000
const BONUS := 1000          # naya record
# plaza ke mashriq mein ramp aur loop wale blocks ke gird ki sadkein
const POINTS := [Vector3(32.5, 0, 32.5), Vector3(357.5, 0, 32.5), Vector3(357.5, 0, -162.5), Vector3(32.5, 0, -162.5)]

var main_node: Node
var ring: MeshInstance3D
var label: Label
var state := "wait"          # wait, count, run, done
var t := 0.0
var passed := 0
var best := 0.0
var rivals: Node3D
var clear_t := 0.0
var track: Node3D
const PLACE_PRIZE := [1.0, 0.5, 0.25, 0.0, 0.0]


func _ready() -> void:
    main_node = get_parent()
    layer = 8
    label = Label.new()
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", 38)
    label.add_theme_constant_override("outline_size", 10)
    label.add_theme_color_override("font_outline_color", Color.BLACK)
    add_child(label)
    label.anchor_right = 1.0
    label.offset_top = 215.0
    label.offset_bottom = 270.0

    var mesh := CylinderMesh.new()
    mesh.top_radius = 7.0
    mesh.bottom_radius = 7.0
    mesh.height = 1.0
    mesh.cap_top = false
    mesh.cap_bottom = false
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.2, 1.0, 0.4, 0.25)
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    mesh.material = mat
    ring = MeshInstance3D.new()
    ring.mesh = mesh
    add_child(ring)
    rivals = preload("res://racers.gd").new()
    add_child(rivals)
    track = preload("res://race_track.gd").new()
    add_child(track)
    track.setup(main_node, POINTS)

    if FileAccess.file_exists(SAVE):
        var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
        if data is Dictionary:
            best = float(data.get("best", 0.0))


# upar wala teer agle ghere ki taraf (taxi jaisa)
var aimed := -1


func _point_arrow(index: int) -> void:
    if index == aimed:
        return
    var map: Node = null
    for c in main_node.get_children():
        var sc: Script = c.get_script()
        if sc and sc.resource_path == "res://map.gd":
            map = c
    if map == null:
        return
    aimed = index
    if index < 0:
        if str(map.get("dest_name")) == "Race":
            map.call("_clear_dest")
        return
    var at: Vector3 = POINTS[index]
    map.set("dest", Vector2(at.x, at.z))
    map.set("dest_name", "Race")
    map.set("has_dest", true)
    var me: Array = map.call("_me")
    if not me.is_empty():
        map.call("_make_route", me[0])


func _process(delta: float) -> void:
    _point_arrow(passed % POINTS.size() if state == "run" else -1)
    var player := main_node.get("player") as Node3D
    if player == null:
        return
    var driving := bool(main_node.get("driving"))
    var here := player.global_position
    if driving:
        var drive = main_node.get("drive")
        if drive and is_instance_valid(drive.get("car")):
            here = (drive.get("car") as Node3D).global_position
    var target: Vector3 = POINTS[passed % POINTS.size()] - Roads.offset()
    var dist := Vector2(here.x - target.x, here.z - target.z).length()
    ring.position = target + Vector3(0, 0.5 + sin(Time.get_ticks_msec() * 0.003) * 0.15, 0)
    var inside := driving and dist < 9.0
    track.show_for("wait" if state == "done" and t <= 0.0 else state)

    if active():      # naye block ki khari gaariyan bhi hatti rahein
        clear_t -= delta
        if clear_t <= 0.0:
            clear_t = 0.5
            _clear_track()

    match state:
        "wait":
            label.text = "RACE: drive into the circle" if dist < 40.0 else ""
            if inside:
                state = "gather"
                var car: Node3D = main_node.get("drive").get("car")
                rivals.spawn(main_node, POINTS, car != null and (car.get("size") as Vector3).x < 1.0)
        "gather":
            label.text = "Racers are getting ready..."
            var all_ready: bool = rivals.gather(delta)
            if not inside:
                state = "wait"
                rivals.clear()
            elif all_ready:
                state = "count"
                t = 3.0
        "count":
            t -= delta
            label.text = "%d" % int(ceil(t))
            if not inside:
                state = "wait"
                rivals.clear()
            elif t <= 0.0:
                state = "run"
                t = 0.0
                passed = 1
        "run":
            t += delta
            var total := POINTS.size() * LAPS
            rivals.run(delta, POINTS, total, passed, here + Roads.offset())
            label.text = "Lap %d/%d    %.1f s    %d racers finished" % [mini((passed - 1) / POINTS.size() + 1, LAPS), LAPS, t, rivals.finished()]
            if inside:
                passed += 1
                if passed > total:
                    _finish()
            elif not driving or dist > 500.0:
                _end("Race over: you left the vehicle")
        "done":
            t -= delta
            if t <= 0.0:
                rivals.clear()
                if dist > 12.0:
                    state = "wait"


# naqshe ke liye: race chal rahi ho to track
func active() -> bool:
    return state in ["gather", "count", "run"]


# khari / chhori hui gaariyan track se hata do (aap ki apni nahi)
func _clear_track() -> void:
    var off := Roads.offset()
    var drive = main_node.get("drive")
    var mine = drive.get("car") if drive else null
    for n in get_tree().get_nodes_in_group("vehicles"):
        var v := n as Node3D
        if v == null or v == mine or v.is_queued_for_deletion() or v.has_meta("taxi") or v.has_meta("ambulance"):
            continue
        var w := v.global_position + off
        var p := Vector2(w.x, w.z)
        for i in POINTS.size():
            var a: Vector3 = POINTS[i]
            var b: Vector3 = POINTS[(i + 1) % POINTS.size()]
            var near := Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.z), Vector2(b.x, b.z))
            if near.distance_to(p) < 7.0:
                v.remove_from_group("vehicles")
                v.queue_free()
                break


func _end(text: String) -> void:
    label.text = text
    state = "done"
    passed = 0
    t = 4.0


func _finish() -> void:
    var time := t
    var record := best <= 0.0 or time < best
    var place: int = rivals.finished() + 1
    var prize := int(REWARD * PLACE_PRIZE[place - 1]) + (BONUS if record else 0)
    if record:
        best = time
        var f := FileAccess.open(SAVE, FileAccess.WRITE)
        if f:
            f.store_string(JSON.stringify({"best": best}))
            f.close()
    var eco = main_node.get("economy")
    if eco:
        eco.call("add_money", prize)
    _end("Number %d!  %.1f s  (record %.1f)  +Rs %d" % [place, time, best, prize])
