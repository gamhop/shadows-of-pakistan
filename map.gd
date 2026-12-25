extends CanvasLayer

# Naqsha: kone mein chhota naqsha, dabane par poora mulk. Bare naqshe par kisi jagah
# ko chhoo kar nishan lagao; peeli lakeer aur upar wala teer raasta batate hain.
# Uttar (north) hamesha upar. Naqshe ki har jagah asal (offset wali) jagah hai.

const Roads := preload("res://roads.gd")
const Cities := preload("res://cities.gd")

const MINI_ZOOM := 0.45            # pixel fi meter
const MAX_ZOOM := 0.6
const SEA_Z := 6600.0
const LAND := Rect2(-27000, -56000, 57000, 62600)

var main_node: Node
var mini: Button
var mini_view: Control
var arrow: Control
var full: Control
var canvas: Control
var names: Array = []

var view := Vector2.ZERO           # bare naqshe ka markaz (meter)
var zoom := 0.02
var drag_from := Vector2.ZERO
var dragged := false

var has_dest := false
var dest := Vector2.ZERO
var dest_name := ""
var route := PackedVector2Array()
var route_len := 0.0
var trail := PackedVector2Array()  # aap kahan se aaye
var last_city := ""
var tick := 0.0
var slow := 1.0


func _ready() -> void:
    layer = 9
    process_mode = Node.PROCESS_MODE_ALWAYS
    main_node = get_parent()
    for c in Cities.get_all():
        names.append(str(c["name"]))

    mini = Button.new()
    mini.focus_mode = Control.FOCUS_NONE
    mini.position = Vector2(40, 100)
    mini.size = Vector2(320, 250)
    mini.pressed.connect(_open)
    add_child(mini)
    mini_view = Control.new()
    mini_view.clip_contents = true
    mini_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
    mini_view.position = Vector2.ZERO
    mini_view.size = mini.size
    mini_view.draw.connect(_draw_mini)
    mini.add_child(mini_view)

    arrow = Control.new()
    arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(arrow)
    arrow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    arrow.draw.connect(_draw_arrow)

    var top := CanvasLayer.new()      # bara naqsha baqi sab buttons ke upar
    top.layer = 30
    add_child(top)
    full = Control.new()
    top.add_child(full)
    full.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    full.visible = false
    canvas = Control.new()
    canvas.clip_contents = true
    full.add_child(canvas)
    canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    canvas.draw.connect(_draw_full)
    canvas.gui_input.connect(_map_input)
    _btn("BAND KARO", Control.PRESET_TOP_RIGHT, Vector2(-340, 30), _close)
    _btn("+", Control.PRESET_TOP_RIGHT, Vector2(-340, 160), _zoom_by.bind(1.8))
    _btn("-", Control.PRESET_TOP_RIGHT, Vector2(-340, 280), _zoom_by.bind(1.0 / 1.8))
    _btn("MAIN KAHAN", Control.PRESET_TOP_RIGHT, Vector2(-340, 400), _find_me)
    _btn("NISHAN HATAO", Control.PRESET_TOP_RIGHT, Vector2(-340, 520), _clear_dest)


func _btn(text: String, preset: int, at: Vector2, cb: Callable) -> void:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size", 34)
    full.add_child(b)
    b.set_anchors_preset(preset)
    b.offset_left = at.x
    b.offset_right = at.x + 300.0
    b.offset_top = at.y
    b.offset_bottom = at.y + 95.0
    b.pressed.connect(cb)


# ------------------------------------------------------------ haalat
func _flat(p: Vector3) -> Vector2:
    return Vector2(p.x, p.z)


# aap ki jagah (gaari mein ho to gaari ki) aur rukh
func _me() -> Array:
    var node := main_node.get("player") as Node3D
    if node == null:
        return []
    if bool(main_node.get("driving")):
        var drive = main_node.get("drive")
        if drive:
            var car = drive.get("car")
            if car != null and is_instance_valid(car):
                node = car
    var yaw: float = node.global_rotation.y
    return [_flat(node.global_position + Roads.offset()), Vector2(-sin(yaw), -cos(yaw))]


func _city_at(p: Vector2) -> int:
    for i in Roads.CITY_POS.size():
        var c := _flat(Roads.CITY_POS[i])
        var h: float = Roads.half(i)
        if absf(p.x - c.x) <= h and absf(p.y - c.y) <= h:
            return i
    return -1


func _process(delta: float) -> void:
    tick += delta
    if tick < 0.1:
        return
    slow += tick
    tick = 0.0
    var other_menu := get_tree().paused and not full.visible
    mini.visible = not other_menu and not full.visible
    arrow.visible = mini.visible
    var me := _me()
    if me.is_empty():
        return
    var p: Vector2 = me[0]
    if slow >= 0.5:
        slow = 0.0
        _remember(p)
        _make_route(p)
    if full.visible:
        canvas.queue_redraw()
    else:
        mini_view.queue_redraw()
        arrow.queue_redraw()


func _remember(p: Vector2) -> void:
    var c := _city_at(p)
    if c >= 0:
        last_city = names[c]
    if trail.is_empty() or trail[trail.size() - 1].distance_to(p) > 40.0:
        trail.append(p)
    if trail.size() > 2000:
        var half := PackedVector2Array()
        for i in range(0, trail.size(), 2):
            half.append(trail[i])
        trail = half
    if has_dest and p.distance_to(dest) < 60.0:
        var sv = main_node.get("survival")
        if sv:
            sv.call("_show_toast", "Pahunch gaye: " + dest_name)
        _clear_dest()


# ------------------------------------------------------------ raasta
# highway par ho to [number, s], warna [-1, 0]
func _on_highway(p: Vector2) -> Array:
    if _city_at(p) >= 0:
        return [-1, 0.0]
    for h in Roads.HIGHWAYS.size():
        var pts: Array = Roads.HIGHWAYS[h]
        var start := 0.0
        for k in range(pts.size() - 1):
            var a := _flat(pts[k])
            var b := _flat(pts[k + 1])
            var near := Geometry2D.get_closest_point_to_segment(p, a, b)
            if near.distance_to(p) < 60.0:
                return [h, start + a.distance_to(near)]
            start += a.distance_to(b)
    return [-1, 0.0]


# highway h ka s0 se s1 tak ka tukra
func _piece(h: int, s0: float, s1: float) -> PackedVector2Array:
    var lo := minf(s0, s1)
    var hi := maxf(s0, s1)
    var out := PackedVector2Array([_flat(Roads.at(h, lo)[0])])
    var pts: Array = Roads.HIGHWAYS[h]
    var start := 0.0
    for k in range(pts.size() - 1):
        var a: Vector3 = pts[k]
        var b: Vector3 = pts[k + 1]
        start += a.distance_to(b)
        if start > lo and start < hi:
            out.append(_flat(b))
    out.append(_flat(Roads.at(h, hi)[0]))
    if s0 > s1:
        out.reverse()
    return out


func _link(edges: Array, a: int, b: int, pts: PackedVector2Array, cost: float) -> void:
    var back := pts.duplicate()
    back.reverse()
    edges[a].append([b, cost, pts])
    edges[b].append([a, cost, back])


# shehar ke andar ek sire se doosre tak seedha (sadkein chaukor hain, is liye x + z)
func _inside(edges: Array, a: int, b: int, pa: Vector2, pb: Vector2, stretch: float) -> void:
    var cost := (absf(pa.x - pb.x) + absf(pa.y - pb.y)) * stretch
    _link(edges, a, b, PackedVector2Array([pa, pb]), cost)


func _make_route(p: Vector2) -> void:
    route = PackedVector2Array()
    route_len = 0.0
    if not has_dest:
        return
    # nuqte: 0 = aap, 1 = nishan, phir har highway ke dono sire
    var spot: Array = [p, dest]
    var city_of: Array = [_city_at(p), _city_at(dest)]
    var edges: Array = []
    for h in Roads.HIGHWAYS.size():
        var total: float = Roads.length(h)
        for s in [0.0, total]:
            var q := _flat(Roads.at(h, s)[0])
            var best := 0
            for i in Roads.CITY_POS.size():
                if q.distance_to(_flat(Roads.CITY_POS[i])) < q.distance_to(_flat(Roads.CITY_POS[best])):
                    best = i
            spot.append(q)
            city_of.append(best)
    for i in spot.size():
        edges.append([])
    for h in Roads.HIGHWAYS.size():
        var total: float = Roads.length(h)
        _link(edges, 2 + h * 2, 3 + h * 2, _piece(h, 0.0, total), total)
    for i in range(2, spot.size()):
        for j in range(i + 1, spot.size()):
            if city_of[i] == city_of[j]:
                _inside(edges, i, j, spot[i], spot[j], 1.0)
    for n in 2:
        var here: Vector2 = spot[n]
        var hw := _on_highway(here)
        var h: int = hw[0]
        if h >= 0:
            var s: float = hw[1]
            var total: float = Roads.length(h)
            _link(edges, n, 2 + h * 2, _piece(h, s, 0.0), s)
            _link(edges, n, 3 + h * 2, _piece(h, s, total), total - s)
        else:
            var c: int = city_of[n]
            for i in range(2, spot.size()):
                if c < 0:
                    _inside(edges, n, i, here, spot[i], 1.5)
                elif city_of[i] == c:
                    _inside(edges, n, i, here, spot[i], 1.0)
    var direct_same: bool = city_of[0] >= 0 and city_of[0] == city_of[1]
    if direct_same or p.distance_to(dest) < 400.0:
        _inside(edges, 0, 1, p, dest, 1.0)
    else:
        _inside(edges, 0, 1, p, dest, 2.5)

    var dist: Array = []
    var prev: Array = []
    var path: Array = []
    var done: Array = []
    for i in spot.size():
        dist.append(INF)
        prev.append(-1)
        path.append(PackedVector2Array())
        done.append(false)
    dist[0] = 0.0
    while true:
        var u := -1
        for i in spot.size():
            if not done[i] and dist[i] < INF and (u < 0 or dist[i] < dist[u]):
                u = i
        if u < 0 or u == 1:
            break
        done[u] = true
        for e in edges[u]:
            var v: int = e[0]
            var nd: float = dist[u] + e[1]
            if nd < dist[v]:
                dist[v] = nd
                prev[v] = u
                path[v] = e[2]
    if dist[1] == INF:
        return
    route_len = dist[1]
    var at := 1
    var parts: Array = []
    while at > 0:
        parts.push_front(path[at])
        at = prev[at]
    for part in parts:
        route.append_array(part)


# agla mor jis taraf jana hai
func _next_point(p: Vector2) -> Vector2:
    for q in route:
        if q.distance_to(p) > 80.0:
            return q
    return dest


# ------------------------------------------------------------ drawing
func _to_screen(w: Vector2, centre: Vector2, z: float, box: Vector2) -> Vector2:
    return box / 2.0 + (w - centre) * z


func _draw_world(on: Control, centre: Vector2, z: float) -> void:
    var box := on.size
    var seen := Rect2(centre - box / (2.0 * z), box / z)
    on.draw_rect(Rect2(Vector2.ZERO, box), Color(0.05, 0.12, 0.22))
    var a := _to_screen(LAND.position, centre, z, box)
    on.draw_rect(Rect2(a, LAND.size * z), Color(0.55, 0.47, 0.3))
    var sea := _to_screen(Vector2(LAND.position.x, SEA_Z), centre, z, box)
    on.draw_rect(Rect2(sea, Vector2(LAND.size.x * z, maxf(box.y - sea.y, 0.0))), Color(0.1, 0.3, 0.55))

    for i in Roads.CITY_POS.size():
        var c := _flat(Roads.CITY_POS[i])
        var h: float = Roads.half(i)
        var r := Rect2(c - Vector2(h, h), Vector2(h, h) * 2.0)
        if not r.intersects(seen):
            continue
        on.draw_rect(Rect2(_to_screen(r.position, centre, z, box), r.size * z), Color(0.38, 0.38, 0.4))
        # shehar ki sadkein (zoom kam ho to har chauthi)
        var step := 1
        while 65.0 * step * z < 14.0 and step < 64:
            step *= 4
        if 65.0 * step * z < 14.0:
            continue
        var grid: int = Roads.CITY_GRID[i]
        var w := maxf(10.0 * z, 2.0)
        for k in range(0, grid + 1, step):
            var off := (k - grid / 2.0) * 65.0
            if c.x + off > seen.position.x and c.x + off < seen.end.x:
                on.draw_line(_to_screen(Vector2(c.x + off, r.position.y), centre, z, box), _to_screen(Vector2(c.x + off, r.end.y), centre, z, box), Color(0.75, 0.75, 0.75), w)
            if c.y + off > seen.position.y and c.y + off < seen.end.y:
                on.draw_line(_to_screen(Vector2(r.position.x, c.y + off), centre, z, box), _to_screen(Vector2(r.end.x, c.y + off), centre, z, box), Color(0.75, 0.75, 0.75), w)

    for water in Roads.WATERS:
        var line := PackedVector2Array()
        for q in water["pts"]:
            line.append(_to_screen(_flat(q), centre, z, box))
        on.draw_polyline(line, Color(0.2, 0.55, 0.9), maxf(float(water["w"]) * z, 3.0))
    for h in Roads.HIGHWAYS:
        var line := PackedVector2Array()
        for q in h:
            line.append(_to_screen(_flat(q), centre, z, box))
        on.draw_polyline(line, Color(0.93, 0.93, 0.93), maxf(10.0 * z, 4.0))


func _draw_line_world(on: Control, pts: PackedVector2Array, centre: Vector2, z: float, color: Color, w: float) -> void:
    if pts.size() < 2:
        return
    var line := PackedVector2Array()
    for q in pts:
        line.append(_to_screen(q, centre, z, on.size))
    on.draw_polyline(line, color, w)


func _draw_me(on: Control, at: Vector2, dir: Vector2) -> void:
    var side := Vector2(-dir.y, dir.x)
    var tri := PackedVector2Array([at + dir * 22.0, at - dir * 14.0 + side * 14.0, at - dir * 6.0, at - dir * 14.0 - side * 14.0])
    on.draw_colored_polygon(tri, Color(1.0, 0.25, 0.2))
    on.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[3], tri[0]]), Color.WHITE, 2.0)


func _draw_flag(on: Control, at: Vector2) -> void:
    on.draw_line(at, at + Vector2(0, -34), Color.BLACK, 4.0)
    on.draw_colored_polygon(PackedVector2Array([at + Vector2(2, -34), at + Vector2(28, -26), at + Vector2(2, -17)]), Color(1.0, 0.85, 0.1))
    on.draw_circle(at, 6.0, Color(1.0, 0.85, 0.1))


func _text(on: Control, at: Vector2, t: String, fs: int, color: Color = Color.WHITE) -> void:
    var font := ThemeDB.fallback_font
    on.draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0, 0, 0, 0.9))
    on.draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


# qareeb ki gaariyan (peeli) aur dushman (lal)
func _draw_people(centre: Vector2, z: float) -> void:
    var box := mini_view.size
    var reach := box.length() / (2.0 * z) + 20.0
    var off := Roads.offset()
    var mine = null
    var drive = main_node.get("drive")
    if drive and bool(main_node.get("driving")):
        mine = drive.get("car")
    for n in get_tree().get_nodes_in_group("vehicles"):
        var v := n as Node3D
        if v == null or v == mine:
            continue
        var w := _flat(v.global_position + off)
        if w.distance_to(centre) < reach:
            mini_view.draw_circle(_to_screen(w, centre, z, box), 6.0, Color(1.0, 0.85, 0.2))
    var traffic = main_node.get("traffic")
    if traffic:
        for c in traffic.get("cars"):
            if c["node"] != null or absf(float(c["wx"]) - centre.x) > reach + 200.0 or absf(float(c["wz"]) - centre.y) > reach + 200.0:
                continue
            var info: Array = traffic.call("_place_of", c)
            var w := _flat(info[0])
            if w.distance_to(centre) < reach:
                mini_view.draw_circle(_to_screen(w, centre, z, box), 5.0, Color(0.8, 0.7, 0.3))
    var combat = main_node.get("combat")
    if combat:
        var holder = combat.get("holder")
        if holder != null and is_instance_valid(holder):
            for e in holder.get_children():
                if e is Node3D and e.get("dead") == false:
                    var w := _flat(e.global_position + off)
                    if w.distance_to(centre) < reach:
                        mini_view.draw_circle(_to_screen(w, centre, z, box), 7.0, Color(1.0, 0.15, 0.1))


func _draw_mini() -> void:
    var me := _me()
    if me.is_empty():
        return
    var p: Vector2 = me[0]
    var box := mini_view.size
    var z := MINI_ZOOM
    _draw_world(mini_view, p, z)
    _draw_line_world(mini_view, trail, p, z, Color(0.3, 0.8, 1.0, 0.7), 4.0)
    _draw_line_world(mini_view, route, p, z, Color(1.0, 0.85, 0.1), 8.0)
    _draw_people(p, z)
    if has_dest:
        var at := _to_screen(dest, p, z, box).clamp(Vector2(20, 40), box - Vector2(32, 20))
        _draw_flag(mini_view, at)
    _draw_me(mini_view, box / 2.0, me[1])
    _text(mini_view, Vector2(box.x - 34, 34), "N", 30)
    if has_dest:
        _text(mini_view, Vector2(10, box.y - 44), "Jana: %s  %.1f km" % [dest_name, route_len / 1000.0], 24, Color(1.0, 0.9, 0.3))
    if last_city != "":
        _text(mini_view, Vector2(10, box.y - 14), ("Shehar: " if _city_at(p) >= 0 else "Aaye: ") + last_city, 24)
    mini_view.draw_rect(Rect2(Vector2.ZERO, box), Color.WHITE, false, 4.0)


# screen ke upar teer: camera ke hisaab se kis taraf jana hai
func _draw_arrow() -> void:
    var me := _me()
    if me.is_empty() or not has_dest:
        return
    var p: Vector2 = me[0]
    var to := _next_point(p) - p
    var yaw: float = main_node.get("cam_yaw")
    var fwd := Vector2(-sin(yaw), -cos(yaw))
    var dir := to.normalized().rotated(-fwd.angle() - PI / 2.0)
    var at := Vector2(arrow.size.x / 2.0, 170.0)
    var side := Vector2(-dir.y, dir.x)
    arrow.draw_circle(at, 52.0, Color(0, 0, 0, 0.45))
    arrow.draw_colored_polygon(PackedVector2Array([at + dir * 46.0, at - dir * 30.0 + side * 28.0, at - dir * 12.0, at - dir * 30.0 - side * 28.0]), Color(1.0, 0.85, 0.1))
    _text(arrow, at + Vector2(62, 10), "%.1f km" % (route_len / 1000.0), 32)


func _draw_full() -> void:
    _draw_world(canvas, view, zoom)
    _draw_line_world(canvas, trail, view, zoom, Color(0.3, 0.8, 1.0), 5.0)
    _draw_line_world(canvas, route, view, zoom, Color(1.0, 0.85, 0.1), 9.0)
    var box := canvas.size
    for i in Roads.CITY_POS.size():
        var at := _to_screen(_flat(Roads.CITY_POS[i]), view, zoom, box)
        _text(canvas, at + Vector2(-60, -8), names[i].to_upper(), 34)
    if zoom > 0.03:
        var shop := _to_screen(Vector2(0, 22.5), view, zoom, box)
        canvas.draw_circle(shop, 9.0, Color(0.2, 1.0, 0.4))
        _text(canvas, shop + Vector2(14, 8), "Showroom", 26)
    if has_dest:
        _draw_flag(canvas, _to_screen(dest, view, zoom, box))
    var me := _me()
    if not me.is_empty():
        var at := _to_screen(me[0], view, zoom, box)
        _draw_me(canvas, at, me[1])
        _text(canvas, at + Vector2(24, 34), "AAP", 28, Color(1.0, 0.5, 0.4))
    var help := "Jahan jana hai wahan chhuo. Ungli ghasit kar naqsha hilao."
    if has_dest:
        help = "Jana: %s, %.1f km (peeli lakeer)" % [dest_name, route_len / 1000.0]
    _text(canvas, Vector2(40, box.y - 90), help, 34)
    _text(canvas, Vector2(40, box.y - 40), "Neeli lakeer: aap jahan se aaye", 30, Color(0.5, 0.85, 1.0))


# ------------------------------------------------------------ bara naqsha
func _open() -> void:
    if get_tree().paused:
        return
    # dabi hui ungliyan chhor do, warna band karne ke baad atak jati hain
    main_node.set("stick_touch", -1)
    main_node.set("stick", Vector2.ZERO)
    main_node.set("look_touch", -1)
    main_node.set("run_touch", -1)
    var drive = main_node.get("drive")
    if drive:
        drive.get("pad_touches").clear()
    var combat = main_node.get("combat")
    if combat:
        combat.set("fire_touch", -1)
    get_tree().paused = true
    full.visible = true
    mini.visible = false
    arrow.visible = false
    var box := get_viewport().get_visible_rect().size
    zoom = minf(box.x / LAND.size.x, box.y / LAND.size.y)
    view = LAND.get_center()
    var me := _me()
    if not me.is_empty():
        _make_route(me[0])
    canvas.queue_redraw()


func _close() -> void:
    full.visible = false
    get_tree().paused = false


func _zoom_by(k: float) -> void:
    var box := canvas.size
    var least := minf(box.x / LAND.size.x, box.y / LAND.size.y)
    zoom = clampf(zoom * k, least, MAX_ZOOM)
    canvas.queue_redraw()


func _find_me() -> void:
    var me := _me()
    if not me.is_empty():
        view = me[0]
        zoom = maxf(zoom, 0.12)
        canvas.queue_redraw()


func _clear_dest() -> void:
    has_dest = false
    route = PackedVector2Array()
    route_len = 0.0
    canvas.queue_redraw()


func _set_dest(w: Vector2) -> void:
    dest = w.clamp(LAND.position, Vector2(LAND.end.x, SEA_Z - 20.0))
    dest_name = "Nishan"
    var c := _city_at(dest)
    if c >= 0:
        dest_name = names[c]
        # door se poora shehar chuna ho to us ke markaz par
        if zoom < 0.04:
            dest = _flat(Roads.CITY_POS[c]) + Vector2(32.5, 32.5)
    has_dest = true
    var me := _me()
    if not me.is_empty():
        _make_route(me[0])
    canvas.queue_redraw()


func _map_input(event: InputEvent) -> void:
    var mb := event as InputEventMouseButton
    if mb and mb.button_index == MOUSE_BUTTON_LEFT:
        if mb.pressed:
            drag_from = mb.position
            dragged = false
        elif not dragged:
            _set_dest(view + (mb.position - canvas.size / 2.0) / zoom)
        return
    var mm := event as InputEventMouseMotion
    if mm and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
        if mm.position.distance_to(drag_from) > 20.0:
            dragged = true
        if dragged:
            view -= mm.relative / zoom
            view = view.clamp(LAND.position, LAND.end)
            canvas.queue_redraw()
