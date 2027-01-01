extends CanvasLayer

# Karachi ka hospital ilaqa: andar ja sakne wala ground floor (reception + 6 kamre),
# peechhe General Hospital ki imarat, aas paas clinic, care home, office, helipad.
# Imaraton ke models: vinish.dev (CC BY 4.0)

const Roads := preload("res://roads.gd")
const AvatarScript := preload("res://avatar.gd")
const MAIN := Vector2i(-1, -1)          # markaz se block ki ginti
const SPOTS := {Vector2i(-1, -1): "general-hospital", Vector2i(-2, -1): "medical-clinic",
	Vector2i(-1, -2): "care-home", Vector2i(-2, -2): "medical-office-building", Vector2i(-3, -2): "hospital-helipad"}
const SIZES := {"medical-clinic": 0.85, "care-home": 0.7, "medical-office-building": 0.75, "hospital-helipad": 1.0}
const WALL_H := 3.8

var main_node: Node
var btn: Button
var service := ""


# ================= imarat =================

static func build(city: Node3D, bx: float, bz: float, spot: Vector2i) -> void:
	var file: String = SPOTS[spot]
	var holder := Node3D.new()
	holder.position = Vector3(bx, 0.08, bz)
	city.add_child(holder)
	if spot == MAIN:
		_model(holder, file, Vector3(-0.45, 0.0, -12.8), 0.55)
		_wing(holder)
		var S := preload("res://seerhi.gd")
		var steps: Array = []
		S.flight(holder, steps, 21.1, 17.0, 7.0, 0.0, 4.05)
		S._box(holder, steps, Vector3(2.0, 0.2, 2.0), Vector3(20.9, 3.95, 6.0), Color(0.5, 0.48, 0.45))
	else:
		_model(holder, file, Vector3.ZERO, float(SIZES[file]))


static func _model(holder: Node3D, file: String, at: Vector3, size: float) -> void:
	var path := "res://assets/models/hospital/%s.glb" % file
	if not ResourceLoader.exists(path):
		return
	var model := (load(path) as PackedScene).instantiate() as Node3D
	model.position = at
	model.scale = Vector3.ONE * size
	holder.add_child(model)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		mi.visibility_range_end = 220.0
		mi.create_trimesh_collision()


static func _mat(c: Color, cache: Dictionary) -> StandardMaterial3D:
	if not cache.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.8
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b) * 0.22      # chhat ke neeche andhera na ho
		if c.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cache[c] = m
	return cache[c]


static func _box(to: Node3D, cache: Dictionary, size: Vector3, at: Vector3, c: Color, solid := false, far := 55.0) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = _mat(c, cache)
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = far
	to.add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.position = at
		body.add_child(shape)
		to.add_child(body)


static func _sign(to: Node3D, text: String, at: Vector3, rot: float, px: float, color: Color, far := 45.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 72
	l.pixel_size = px
	l.modulate = color
	l.outline_size = 8
	l.outline_modulate = Color.WHITE
	l.position = at
	l.rotation.y = rot
	l.double_sided = false
	l.visibility_range_end = far
	to.add_child(l)


static func _person(to: Node3D, at: Vector3, rot: float, shirt: Color, legs: Color, lying := false) -> void:
	var p: Node3D = AvatarScript.new()
	p.call("configure", {"kameez": shirt, "shalwar": legs, "headwear": 0, "beard": randf() < 0.4})
	to.add_child(p)
	p.position = at
	p.rotation = Vector3(-PI / 2.0 if lying else 0.0, rot, 0.0)
	for m in p.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).visibility_range_end = 40.0


# bistar: sar -z ki taraf
static func _bed(to: Node3D, c: Dictionary, at: Vector3, patient: bool) -> void:
	var steel := Color(0.62, 0.65, 0.7)
	_box(to, c, Vector3(1.1, 0.12, 2.3), at + Vector3(0, 0.55, 0), steel, true)
	for x in [-0.48, 0.48]:
		for z in [-1.05, 1.05]:
			_box(to, c, Vector3(0.07, 0.5, 0.07), at + Vector3(x, 0.25, z), steel)
	_box(to, c, Vector3(1.0, 0.16, 2.2), at + Vector3(0, 0.69, 0), Color(0.95, 0.96, 0.97))
	_box(to, c, Vector3(0.75, 0.12, 0.4), at + Vector3(0, 0.83, -0.85), Color.WHITE)
	_box(to, c, Vector3(1.15, 0.8, 0.07), at + Vector3(0, 0.8, -1.18), steel)
	# drip
	_box(to, c, Vector3(0.05, 1.9, 0.05), at + Vector3(0.8, 0.95, -0.9), steel)
	_box(to, c, Vector3(0.18, 0.28, 0.1), at + Vector3(0.8, 1.75, -0.9), Color(0.75, 0.9, 1.0, 0.7))
	if patient:
		_person(to, at + Vector3(0, 0.88, 0.85), 0.0, Color(0.6, 0.8, 0.85), Color(0.6, 0.8, 0.85), true)
		_box(to, c, Vector3(1.02, 0.14, 1.2), at + Vector3(0, 0.93, 0.45), Color(0.45, 0.68, 0.8))


static func _wing(h: Node3D) -> void:
	var c := {}
	var white := Color(0.93, 0.94, 0.93)
	var teal := Color(0.2, 0.55, 0.6)
	var steel := Color(0.62, 0.65, 0.7)
	var wood := Color(0.5, 0.33, 0.18)
	var red := Color(0.82, 0.05, 0.05)
	var doctor := Color(0.96, 0.97, 0.98)
	var nurse := Color(0.55, 0.78, 0.9)
	var dark := Color(0.15, 0.17, 0.22)

	_box(h, c, Vector3(40.0, 0.04, 28.0), Vector3(0, 0.02, 7.0), Color(0.78, 0.8, 0.82), false, 120.0)     # farsh
	_box(h, c, Vector3(40.4, 0.25, 28.4), Vector3(0, WALL_H + 0.12, 7.0), Color(0.8, 0.82, 0.84), true, 220.0)   # chhat
	# bahar ki deewarein
	for x in [-20.0, 20.0]:
		_box(h, c, Vector3(0.3, WALL_H, 28.0), Vector3(x, WALL_H / 2.0, 7.0), white, true, 220.0)
	_box(h, c, Vector3(40.0, WALL_H, 0.3), Vector3(0, WALL_H / 2.0, -7.0), white, true, 220.0)
	# saamne: beech mein 5 m ka darwaza, dono taraf sheeshe ki khirkiyan
	for side in [-1.0, 1.0]:
		_box(h, c, Vector3(17.5, 1.0, 0.3), Vector3(side * 11.25, 0.5, 21.0), teal, true, 220.0)
		_box(h, c, Vector3(17.5, 0.7, 0.3), Vector3(side * 11.25, WALL_H - 0.35, 21.0), white, true, 220.0)
		_box(h, c, Vector3(17.5, 2.1, 0.06), Vector3(side * 11.25, 2.05, 21.0), Color(0.5, 0.75, 0.9, 0.3), true, 150.0)
		for i in 5:
			_box(h, c, Vector3(0.14, WALL_H, 0.34), Vector3(side * (2.55 + i * 4.36), WALL_H / 2.0, 21.0), white, false, 150.0)
	_box(h, c, Vector3(9.0, 0.18, 2.6), Vector3(0, 3.35, 22.2), teal, false, 220.0)
	_box(h, c, Vector3(12.0, 1.5, 0.2), Vector3(0, WALL_H + 1.0, 21.0), white, false, 220.0)
	_sign(h, "GENERAL HOSPITAL", Vector3(0.6, WALL_H + 1.0, 21.13), 0.0, 0.012, red, 220.0)
	_box(h, c, Vector3(0.9, 0.3, 0.06), Vector3(-5.2, WALL_H + 1.0, 21.14), red, false, 220.0)
	_box(h, c, Vector3(0.3, 0.9, 0.06), Vector3(-5.2, WALL_H + 1.0, 21.15), red, false, 220.0)

	# kamre: rasta x -2.5..2.5
	var left := ["EMERGENCY", "WARD A", "OPERATION THEATRE"]
	var right := ["PHARMACY", "ICU", "DOCTOR"]
	for side in [-1.0, 1.0]:
		var x: float = side * 2.5
		for i in 3:
			var z0 := 5.0 - i * 6.0
			# rasta wali deewar, beech mein 2.2 m darwaza
			_box(h, c, Vector3(0.22, WALL_H, 1.9), Vector3(x, WALL_H / 2.0, z0 + 0.95), white, true)
			_box(h, c, Vector3(0.22, WALL_H, 1.9), Vector3(x, WALL_H / 2.0, z0 + 5.05), white, true)
			_box(h, c, Vector3(0.22, WALL_H - 2.5, 2.2), Vector3(x, (WALL_H + 2.5) / 2.0, z0 + 3.0), teal)
			var title: String = left[i] if side < 0.0 else right[i]
			_sign(h, title, Vector3(x - side * 0.13, 2.85, z0 + 3.0), -side * PI / 2.0, 0.0042, teal)
			_box(h, c, Vector3(0.6, 0.06, 0.6), Vector3(side * 11.0, WALL_H - 0.05, z0 + 3.0), Color(1.0, 1.0, 0.9))
		for z in [-1.0, 5.0, 11.0]:
			_box(h, c, Vector3(17.5, WALL_H, 0.22), Vector3(side * 11.25, WALL_H / 2.0, z), white, true)
			_box(h, c, Vector3(17.4, 0.25, 0.25), Vector3(side * 11.25, 1.0, z), teal)

	# EMERGENCY (baayen, saamne) aur WARD A (baayen, beech)
	for z0 in [5.0, -1.0]:
		for i in 3:
			var bed := Vector3(-6.5 - i * 4.8, 0.0, z0 + 1.6)
			_bed(h, c, bed, i != 1)
			_box(h, c, Vector3(0.5, 0.75, 0.5), bed + Vector3(-1.0, 0.37, -0.9), wood, true)
			_box(h, c, Vector3(0.55, 0.4, 0.08), bed + Vector3(-1.0, 1.0, -0.9), dark)
			_box(h, c, Vector3(0.45, 0.03, 0.09), bed + Vector3(-1.0, 1.0, -0.85), Color(0.2, 1.0, 0.4))
	_person(h, Vector3(-8.8, 0.0, 8.4), 0.6, doctor, dark)
	_person(h, Vector3(-13.5, 0.0, 2.8), -0.5, nurse, doctor)
	# OPERATION THEATRE
	_bed(h, c, Vector3(-11.0, 0.0, -4.2), true)
	_box(h, c, Vector3(0.12, 1.4, 0.12), Vector3(-11.0, WALL_H - 0.7, -4.0), steel)
	_box(h, c, Vector3(1.4, 0.18, 0.9), Vector3(-11.0, 2.35, -4.0), Color(1.0, 1.0, 0.92))
	for p in [Vector3(-12.4, 0, -4.0), Vector3(-9.6, 0, -4.4), Vector3(-9.8, 0, -2.6)]:
		_person(h, p, atan2(-11.0 - p.x, -4.0 - p.z), Color(0.15, 0.55, 0.45), Color(0.15, 0.55, 0.45))
	_box(h, c, Vector3(1.6, 0.9, 0.6), Vector3(-16.0, 0.45, -6.4), steel, true)
	# PHARMACY
	_box(h, c, Vector3(0.7, 1.05, 3.6), Vector3(6.0, 0.52, 8.0), teal, true)
	for row in 4:
		_box(h, c, Vector3(0.45, 0.05, 5.0), Vector3(19.5, 0.6 + row * 0.65, 8.0), wood)
		for i in 9:
			_box(h, c, Vector3(0.2, 0.3, 0.32), Vector3(19.45, 0.79 + row * 0.65, 5.9 + i * 0.52),
				Color.from_hsv(float((row * 3 + i * 7) % 20) / 20.0, 0.55, 0.85))
	_person(h, Vector3(7.0, 0.0, 8.0), -PI / 2.0, doctor, dark)
	# ICU
	for i in 3:
		var bed := Vector3(6.5 + i * 4.8, 0.0, 0.6)
		_bed(h, c, bed, true)
		_box(h, c, Vector3(0.6, 1.3, 0.45), bed + Vector3(-1.05, 0.65, -0.9), steel, true)
		_box(h, c, Vector3(0.5, 0.35, 0.05), bed + Vector3(-1.05, 1.5, -0.7), dark)
		_box(h, c, Vector3(0.42, 0.03, 0.06), bed + Vector3(-1.05, 1.5, -0.68), Color(0.2, 1.0, 0.4))
	_person(h, Vector3(9.0, 0.0, 2.8), 2.5, nurse, doctor)
	# DOCTOR
	_box(h, c, Vector3(1.0, 0.82, 2.0), Vector3(10.0, 0.41, -4.0), wood, true)
	_box(h, c, Vector3(0.08, 0.4, 0.6), Vector3(9.8, 1.03, -4.3), dark)
	_box(h, c, Vector3(0.55, 0.5, 0.55), Vector3(8.6, 0.25, -4.0), dark, true)
	_person(h, Vector3(11.1, 0.0, -4.0), -PI / 2.0, doctor, dark)
	_bed(h, c, Vector3(17.0, 0.0, -4.5), false)

	# reception aur intezar gah
	_box(h, c, Vector3(5.0, 1.1, 0.8), Vector3(-9.0, 0.55, 14.0), wood, true)
	_box(h, c, Vector3(5.2, 0.08, 1.0), Vector3(-9.0, 1.14, 14.0), white)
	_sign(h, "RECEPTION", Vector3(-9.0, 2.6, 11.14), 0.0, 0.006, teal)
	_person(h, Vector3(-9.0, 0.0, 13.0), 0.0, nurse, dark)
	for row in 2:
		for i in 6:
			var at := Vector3(6.0 + i * 1.5, 0.0, 13.0 + row * 3.0)
			_box(h, c, Vector3(0.8, 0.12, 0.7), at + Vector3(0, 0.45, 0), teal, true)
			_box(h, c, Vector3(0.8, 0.6, 0.1), at + Vector3(0, 0.8, -0.32), teal)
	_person(h, Vector3(14.5, 0.0, 18.0), PI, Color(0.5, 0.35, 0.25), dark)


# ================= khidmat (button) =================

func _ready() -> void:
	main_node = get_parent()
	layer = 10
	btn = Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 28)
	btn.pressed.connect(_use)
	add_child(btn)
	btn.anchor_left = 0.5
	btn.anchor_right = 0.5
	btn.offset_left = -300.0
	btn.offset_right = 300.0
	btn.offset_top = 650.0
	btn.offset_bottom = 730.0
	btn.visible = false


func _process(_delta: float) -> void:
	service = ""
	var player := main_node.get("player") as Node3D
	if player and not bool(main_node.get("driving")) and not get_tree().paused:
		var at := player.global_position + Roads.offset() - Vector3(MAIN.x * 65.0, 0, MAIN.y * 65.0)
		if at.x > 2.6 and at.x < 9.0 and at.z > 5.0 and at.z < 11.0:
			service = "pharmacy"
		elif at.x > 2.6 and at.x < 13.0 and at.z > -7.0 and at.z < -1.0:
			service = "doctor"
	btn.visible = service != ""
	if btn.visible:
		btn.text = "Buy medicine  Rs 300  (health +50)" if service == "pharmacy" else "Doctor check-up  Rs 800  (full health)"


func _use() -> void:
	var eco = main_node.get("economy")
	var survival = main_node.get("survival")
	if eco == null or survival == null:
		return
	var price := 300 if service == "pharmacy" else 800
	if float(main_node.get("health")) >= 100.0:
		survival.call("_show_toast", "Health is already full")
	elif not eco.call("spend", price):
		survival.call("_show_toast", "Not enough money: you need Rs %d" % price)
	else:
		var health := 100.0
		if service == "pharmacy":
			health = minf(float(main_node.get("health")) + 50.0, 100.0)
		main_node.set("health", health)
		survival.call("_show_toast", "You feel better")
