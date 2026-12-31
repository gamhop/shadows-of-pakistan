extends CanvasLayer
# Performance recorder: one sample per second. COPY puts a report on the clipboard.

const KEEP := 90
const PATH := "user://perf_history.txt"
const SEP := "\n=====\n"
const SESSIONS := 8    # itni dafa ka record yaad rahe

var past: PackedStringArray = []
var started := Time.get_datetime_string_from_system(false, true)

var main_node: Node
var rows: PackedStringArray = []
var wait := 0.0
var copy_btn: Button
var events: PackedStringArray = []    # FPS drops and recoveries
var modes: Dictionary = {}            # mode -> [seconds, fps sum, lowest]
var seconds := 0
var low_since := -1
var lowest := 999


func _ready() -> void:
    if FileAccess.file_exists(PATH):
        past = FileAccess.get_file_as_string(PATH).split(SEP, false)
    while past.size() >= SESSIONS:
        past.remove_at(0)
    layer = 50
    process_mode = Node.PROCESS_MODE_ALWAYS
    copy_btn = Button.new()
    copy_btn.text = "REC  |  COPY"
    copy_btn.focus_mode = Control.FOCUS_NONE
    copy_btn.add_theme_font_size_override("font_size", 28)
    copy_btn.position = Vector2(950, 24)
    copy_btn.custom_minimum_size = Vector2(260, 66)
    copy_btn.pressed.connect(_copy)
    add_child(copy_btn)


func _process(delta: float) -> void:
    if get_tree().paused:
        return
    wait += delta
    if wait < 1.0:
        return
    wait = 0.0
    var p := main_node.get("player") as Node3D
    var at := p.global_position if p else Vector3.ZERO
    rows.append("fps=%d draws=%d obj=%d tris=%dk cpu=%.1fms phys=%.1fms vram=%dMB car=%d pos=%d,%d" % [
        Engine.get_frames_per_second(),
        Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
        Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
        int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
        Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
        Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
        int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
        int(bool(main_node.get("driving"))), int(at.x), int(at.z)])
    _watch(int(Engine.get_frames_per_second()), at)
    if seconds % 10 == 0:
        _store()
    if rows.size() > KEEP:
        rows.remove_at(0)


func _session() -> String:
    return "SESSION %s | %ds\n%s\nEVENTS\n%s" % [started, seconds, _summary(), "\n".join(events)]


func _store() -> void:
    var f := FileAccess.open(PATH, FileAccess.WRITE)
    if f:
        var all := past.duplicate()
        all.append(_session())
        f.store_string(SEP.join(all))


func _mode() -> String:
    var gfx := "BOOST" if get_viewport().scaling_3d_scale < 0.9 else "QUALITY"
    var gun := get_tree().get_first_node_in_group("gun")
    var what := "drive" if bool(main_node.get("driving")) else "zoom" if gun and bool(gun.get("aiming")) else "walk"
    return gfx + " " + what


func _watch(fps: int, at: Vector3) -> void:
    seconds += 1
    if seconds <= 5:    # loading
        return
    var mode := _mode()
    var m: Array = modes.get(mode, [0, 0, 999])
    modes[mode] = [m[0] + 1, m[1] + fps, mini(m[2], fps)]
    var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
    var info := "t=%ds %s pos=%d,%d draws=%d" % [seconds, mode, int(at.x), int(at.z), draws]
    if low_since < 0 and fps < 22:
        low_since = seconds
        lowest = fps
        events.append("DOWN fps=%d %s" % [fps, info])
    elif low_since >= 0:
        lowest = mini(lowest, fps)
        if fps >= 26:
            events.append("UP fps=%d %s (low for %ds, lowest %d)" % [fps, info, seconds - low_since, lowest])
            low_since = -1
    var cpu := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
    if cpu > 90.0:    # jhatka: us waqt kya ban raha tha
        var b: Array = Engine.get_meta("last_build", [0, 0])
        events.append("HITCH cpu=%dms %s block built %.1fs ago, took %dms, nodes=%d" % [
            int(cpu), info, (Time.get_ticks_msec() - int(b[0])) / 1000.0, int(b[1]),
            get_tree().get_node_count()])
    if events.size() > 60:
        events.remove_at(0)


func _copy() -> void:
    var vp := get_viewport()
    var head := "DEVICE %s | GPU %s | screen %s | 3d scale %.2f | nodes %d" % [
        OS.get_model_name(), RenderingServer.get_video_adapter_name(),
        str(DisplayServer.window_get_size()), vp.scaling_3d_scale,
        get_tree().get_node_count()]
    # visible meshes per game part, heaviest first
    var parts: Array = []
    for c in main_node.get_children():
        var n := 0
        for m in c.find_children("*", "GeometryInstance3D", true, false):
            if (m as Node3D).is_visible_in_tree():
                n += 1
        if n > 0:
            var s: Script = c.get_script()
            parts.append([n, s.resource_path.get_file() if s else str(c.name)])
    parts.sort_custom(func(a, b): return a[0] > b[0])
    var top: PackedStringArray = []
    for x in parts.slice(0, 12):
        top.append("%s=%d" % [x[1], x[0]])
    _store()
    var now := head + "\nMESHES " + ", ".join(top) + "\n" + _city_count() + "\n" + _session() + "\nLAST SECONDS\n" + "\n".join(rows)
    DisplayServer.clipboard_set("PAST SESSIONS\n" + SEP.join(past) + SEP + "CURRENT\n" + now)
    copy_btn.text = "COPIED (%d sec)" % rows.size()


# shehar ke meshes kis cheez ke hain: naam=meshes/draw hisse
func _city_count() -> String:
    var kinds := {}
    var fix := "no"
    for c in main_node.get_children():
        var sc: Script = c.get_script()
        if sc == null or sc.resource_path.get_file() != "city.gd":
            continue
        if c.get("props") != null:
            fix = "yes"
        for g in c.find_children("*", "GeometryInstance3D", true, false):
            if not (g as Node3D).is_visible_in_tree():
                continue
            var kind: String = g.get_class()
            var parts := 1
            var mi := g as MeshInstance3D
            if mi and mi.mesh:
                kind = mi.mesh.get_class()
                parts = mi.mesh.get_surface_count()
            var up: Node = g
            while up and up != c:
                if up.scene_file_path != "":
                    kind = up.scene_file_path.get_file()
                    break
                up = up.get_parent()
            var v: Array = kinds.get(kind, [0, 0])
            kinds[kind] = [v[0] + 1, v[1] + parts]
    var keys := kinds.keys()
    keys.sort_custom(func(a, b): return kinds[a][1] > kinds[b][1])
    var out: PackedStringArray = []
    for k in keys.slice(0, 20):
        out.append("%s=%d/%d" % [k, kinds[k][0], kinds[k][1]])
    return "CITY lagfix=%s | %s" % [fix, ", ".join(out)]


func _summary() -> String:
    var out: PackedStringArray = []
    for k in modes:
        var m: Array = modes[k]
        out.append("MODE %s: %ds avg=%d lowest=%d" % [k, m[0], m[1] / m[0], m[2]])
    return "\n".join(out)
