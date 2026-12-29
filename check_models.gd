# GitHub build ka test: har model khulta hai aur us ki textures lagi hain ya nahi.
extends SceneTree

const DIR := "res://assets/models/"
var bad := 0


func _init() -> void:
	var count := 0
	for f in DirAccess.get_files_at(DIR):
		if not f.ends_with(".glb"):
			continue
		count += 1
		var scene := load(DIR + f) as PackedScene
		if scene == null:
			_fail(f, "model did not open")
			continue
		var inst := scene.instantiate()
		_check(inst, _textured(DIR + f), f)
		inst.free()
	print("MODEL TEST: ", count, " models, ", bad, " kharabi")
	quit(1 if bad > 0 or count == 0 else 0)


func _fail(f: String, why: String) -> void:
	bad += 1
	print("::error::", f, ": ", why)


# GLB ke andar jin materials par rang wali texture honi chahiye
func _textured(path: String) -> Dictionary:
	var out := {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return out
	file.seek(12)
	var n := file.get_32()
	file.get_32()
	var j = JSON.parse_string(file.get_buffer(n).get_string_from_utf8())
	for m in j.get("materials", []):
		if m.get("pbrMetallicRoughness", {}).has("baseColorTexture"):
			out[str(m.get("name", ""))] = true
	return out


func _check(node: Node, want: Dictionary, f: String) -> void:
	if node is MeshInstance3D and node.mesh != null:
		for i in node.mesh.get_surface_count():
			var mat = node.get_active_material(i)
			if mat is BaseMaterial3D and want.has(mat.resource_name) and mat.albedo_texture == null:
				_fail(f, "texture ghayab: " + mat.resource_name)
	for child in node.get_children():
		_check(child, want, f)
