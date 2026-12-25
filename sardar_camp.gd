extends CanvasLayer

# Sardar ka theekana: sadak par spawn se door, 6 dakuon ke gang ke saath.
# Upar beech mein "SARDAR 70 m" likha aata hai taake dhoond saken.

const DakuScript := preload("res://daku.gd")
const GANG := 6

var main_node: Node
var seen: Node3D
var boss: Node3D
var label: Label


func _ready() -> void:
	layer = 7
	main_node = get_parent()
	label = Label.new()
	label.add_theme_font_size_override("font_size", 34)
	label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.25))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	label.offset_left = -300.0
	label.offset_right = 300.0
	label.offset_top = 150.0
	label.offset_bottom = 200.0


func _process(_delta: float) -> void:
	var combat: Node = main_node.get("combat")
	if combat == null:
		return
	var holder = combat.get("holder")
	if holder != null and is_instance_valid(holder) and holder != seen and holder.is_inside_tree():
		seen = holder
		_spawn(holder, combat)
	var player := main_node.get("player") as Node3D
	if player and is_instance_valid(boss) and not boss.get("dead"):
		var d := player.global_position.distance_to(boss.global_position)
		var rel := (boss.global_position - player.global_position).rotated(Vector3.UP, -float(main_node.get("cam_yaw")))
		var where: String = "aage" if -rel.z > absf(rel.x) else ("peeche" if rel.z > absf(rel.x) else ("daayen" if rel.x > 0.0 else "baayen"))
		label.text = "SARDAR  %d m  (%s)" % [int(d), where]
	else:
		label.text = ""


func _spawn(holder: Node3D, combat: Node) -> void:
	var city: Node = main_node.get("city")
	var player := main_node.get("player") as Node3D
	if city == null or player == null:
		return
	var lines: Array = city.get("lines")
	var origin := player.global_position
	var spot := Vector3(float(lines[0]), 0.1, -70.0)
	var best := INF
	for c in lines:
		for z in [-75.0, -55.0, 55.0, 75.0]:
			var p := Vector3(float(c), 0.1, z)
			var score := absf(p.distance_to(origin) - 70.0)
			if score < best:
				best = score
				spot = p
	boss = _add(holder, combat, DakuScript.new(), spot)
	for i in GANG:
		var off := Vector3(2.5 if i % 2 == 0 else -2.5, 0.0, float(i / 2 - 1) * 4.0)
		var daku := DakuScript.new()
		daku.look = i + 1
		_add(holder, combat, daku, spot + off)


func _add(holder: Node3D, combat: Node, e: Node3D, pos: Vector3) -> Node3D:
	e.position = pos
	e.connect("died", Callable(combat, "_on_enemy_died"))
	holder.add_child(e)
	combat.set("alive", int(combat.get("alive")) + 1)
	return e
