extends RefCounted

# Asli ghar (vinish.dev, CC BY 4.0). Har rihaishi block mein 6 ghar, rukh sadak ki taraf.

const HOMES := ["victorian-house", "townhouses", "container-home", "log-cabin", "beach-house",
	"bungalow", "family-house", "modern-house", "stone-cottage"]
const HAUNTED := ["haunted-farmhouse", "haunted-swamp-shack", "haunted-victorian-mansion"]
const Districts := preload("res://districts.gd")
const NEAR := 75.0       # is se door sirf halka dhancha (phone na atke)
const MAX_W := 16.0
const MAX_D := 12.5
# Karachi mein plaza ke bilkul paas (markaz se ginti: x = mashriq, y = junoob)
const NEAR_HOMES := [Vector2i(-1, 1), Vector2i(1, 1)]
const NEAR_HAUNTED := Vector2i(-2, 2)


# har abadi wala block asli gharon ka; sirf kuch park (khuli jagah) rehte hain
static func wants(city_id: int, spot: Vector2i, kind, key: Vector2i) -> bool:
	if city_id == 0 and spot == Vector2i(1, -1):
		return false      # plaza ke paas wala park
	if city_id == 0 and (NEAR_HOMES.has(spot) or spot == NEAR_HAUNTED):
		return true
	var roll := absi(hash(Vector3i(city_id, key.x, key.y))) % 100
	return roll >= (55 if kind == Districts.GARDENS else 5)


static func fill(city: Node3D, bx: float, bz: float, city_id: int, spot: Vector2i, key: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(city_id + 77, key.x, key.y))
	var haunted := (city_id == 0 and spot == NEAR_HAUNTED) or (not NEAR_HOMES.has(spot) and rng.randf() < 0.04)
	var list: Array = HAUNTED if haunted else HOMES
	var start := rng.randi() % list.size()
	# [sadak ka rukh, block ke kinare par jagah]
	var sites := [[0.0, -11.5], [0.0, 11.5], [PI, -11.5], [PI, 11.5], [PI / 2.0, 0.0], [-PI / 2.0, 0.0]]
	for i in sites.size():
		var holder := _place(city, list[(start + i) % list.size()], Vector3(bx, 0.08, bz), sites[i][0], sites[i][1])
		var kind = Districts.kind(city_id, Districts.zone(spot.x, spot.y))
		if holder and not haunted and (kind == Districts.BAZAAR or kind == Districts.MIXED):
			_shop_sign(holder, city, rng)
	_stairs(city, Vector3(bx, 0.08, bz))


static func _stairs(city: Node3D, centre: Vector3) -> void:
	preload("res://seerhi.gd").build(city, centre)


static func _place(city: Node3D, file: String, centre: Vector3, rot: float, along: float) -> Node3D:
	var path := "res://assets/models/ghar/%s.glb" % file
	if not ResourceLoader.exists(path):
		return null
	# High mein poora (HD) ghar door tak dikhe
	var near: float = 80.0 if bool(Engine.get_meta("fast", true)) else 140.0
	var holder := Node3D.new()
	var model := preload("res://batch.gd").scene(path).instantiate() as Node3D
	holder.add_child(model)
	city.add_child(holder)
	var box := AABB()
	var first := true
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var t := mi.transform
		var up := mi.get_parent() as Node3D
		while up != null and up != holder:
			t = up.transform * t
			up = up.get_parent() as Node3D
		var one: AABB = t * mi.get_aabb()
		box = one if first else box.merge(one)
		first = false
		mi.visibility_range_end = near
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := minf(1.0, minf(MAX_W / maxf(box.size.x, 0.1), MAX_D / maxf(box.size.z, 0.1)))
	var mid := box.get_center()
	model.scale = Vector3.ONE * s
	model.position = Vector3(-mid.x * s, -box.position.y * s, -mid.z * s)
	preload("res://batch.gd").model(model, "ghar_" + file, near)
	preload("res://jor.gd").model(model)      # sada rang wale hisse ek (kam draw)

	var out := Vector3(sin(rot), 0, cos(rot))          # sadak ki taraf
	var side := Vector3(cos(rot), 0, -sin(rot))
	holder.position = centre + out * (25.0 - 1.5 - box.size.z * s / 2.0) + side * along
	holder.rotation.y = rot

	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = Vector3(box.size.x * 0.9, box.size.y, box.size.z * 0.85) * s
	shape.shape = solid
	shape.position.y = solid.size.y / 2.0
	body.add_child(shape)
	holder.add_child(body)

	# door se: aik hi dabba, asli model ki jagah
	var far := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(box.size.x * 0.85, box.size.y * 0.8, box.size.z * 0.8) * s
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.from_hsv(float(absi(file.hash()) % 100) / 100.0, 0.25, 0.62)
	mesh.material = mat
	far.mesh = mesh
	far.position.y = mesh.size.y / 2.0
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.visibility_range_begin = near
	far.visibility_range_end = 220.0
	holder.add_child(far)
	holder.set_meta("front", box.size.z * s / 2.0)
	preload("res://daynight.gd").porch(holder, box.size.z * s / 2.0)
	return holder


# bazaar mein ghar ke aage dukaan ka board (dukan.gd isi se dukaan kholta hai)
static func _shop_sign(holder: Node3D, city: Node3D, rng: RandomNumberGenerator) -> void:
	var names = city.get("shops")
	if names == null or names.is_empty():
		return
	var front: float = holder.get_meta("front") + 0.25
	var label := Label3D.new()
	label.text = names[rng.randi() % names.size()]
	label.font_size = 64
	label.pixel_size = 0.01
	label.outline_size = 10
	label.position = Vector3(0, 3.55, front)
	label.visibility_range_end = 90.0
	label.add_to_group("dukan")
	holder.add_child(label)
