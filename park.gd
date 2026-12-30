extends RefCounted

# Park: bajri ke raaste, phool wale chowk aur char darwaze (models: vinish.dev, CC BY 4.0)

const TILE := 4.0          # model 2 m ka hai, dugna karke


static func build(city: Node3D, bx: float, bz: float) -> void:
	var straight: Array = []
	var curve: Array = []
	var cross: Array = [_at(0, 0, 0.0)]
	for d in [4.0, 8.0, 16.0, 20.0]:
		straight.append(_at(0, -d, 0.0))
		straight.append(_at(0, d, 0.0))
		straight.append(_at(-d, 0, PI / 2.0))
		straight.append(_at(d, 0, PI / 2.0))
	# beech ka chakor raasta
	for s in [-12.0, 12.0]:
		cross.append(_at(0, s, 0.0))
		cross.append(_at(s, 0, 0.0))
		for k in [-8.0, -4.0, 4.0, 8.0]:
			straight.append(_at(k, s, PI / 2.0))
			straight.append(_at(s, k, 0.0))
	curve.append(_at(-12, -12, 0.0))
	curve.append(_at(12, -12, -PI / 2.0))
	curve.append(_at(12, 12, PI))
	curve.append(_at(-12, 12, PI / 2.0))

	var centre := Vector3(bx, 0.09, bz)
	_many(city, "gravel-path-straight", centre, straight)
	_many(city, "gravel-path-curve", centre, curve)
	_many(city, "path-junction-flower-bed", centre, cross)

	var gates: Array = []
	for g in [[Vector3(0, 0, -23.5), 0.0], [Vector3(0, 0, 23.5), PI], [Vector3(-23.5, 0, 0), PI / 2.0], [Vector3(23.5, 0, 0), -PI / 2.0]]:
		gates.append(Transform3D(Basis(Vector3.UP, g[1]).scaled(Vector3.ONE * 1.5), g[0]))
		var side := Basis(Vector3.UP, g[1]) * Vector3.RIGHT
		for x in [-2.8, 2.8]:
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.7, 4.0, 0.7)
			shape.shape = box
			body.add_child(shape)
			body.position = centre + g[0] + side * x + Vector3(0, 2.0, 0)
			city.add_child(body)
	_many(city, "park-entrance-gates", centre, gates, false)


static func _at(x: float, z: float, rot: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(TILE / 2.0, TILE / 2.0, TILE / 2.0)), Vector3(x, 0, z))


# aik model ki bohot si copies aik hi dafa mein draw hoti hain (phone na atke)
static func _many(city: Node3D, file: String, centre: Vector3, places: Array, _flat := true) -> void:
	var path := "res://assets/models/park/%s.glb" % file
	if not ResourceLoader.exists(path):
		return
	var model := preload("res://batch.gd").scene(path).instantiate() as Node3D
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var t := mi.transform
		var up := mi.get_parent() as Node3D
		while up != null and up != model:
			t = up.transform * t
			up = up.get_parent() as Node3D
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mi.mesh
		multi.instance_count = places.size()
		for i in places.size():
			multi.set_instance_transform(i, (places[i] as Transform3D) * t)
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.position = centre
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 140.0
		city.add_child(node)
	model.free()
