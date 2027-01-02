extends RefCounted
# Gaari ke sada rang wale hisson ko ek surface mein jorta hai (kam draw calls = behtar FPS).
# Node wahi rehte hain, is liye pahiye, darwaze aur animation pehle ki tarah chalte hain.
# Paint, sheesha, tasveer (texture) wale aur chamakne wale hisse alag rehte hain.

static var done: Dictionary = {}     # asal mesh -> jura hua mesh


static func model(n: Node) -> void:
    var mi := n as MeshInstance3D
    if mi != null and mi.skin == null:
        var am := mi.mesh as ArrayMesh
        if am != null and am.get_blend_shape_count() == 0:
            if not done.has(am):
                done[am] = _bake(am)
            mi.mesh = done[am]
    for ch in n.get_children():
        model(ch)


static func _plain(mat: Material) -> bool:
    var m := mat as StandardMaterial3D
    if m == null:
        return false
    for start in ["Paint", "Glass", "Livery", "Em_"]:
        if m.resource_name.begins_with(start):
            return false
    return m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and m.albedo_texture == null \
        and m.normal_texture == null and m.roughness_texture == null and m.metallic_texture == null \
        and not m.emission_enabled


static func _bake(am: ArrayMesh) -> ArrayMesh:
    var groups: Dictionary = {}     # chamak / khurdurapan -> hisson ki list
    var rest: Array = []
    var count := 0
    for s in am.get_surface_count():
        if am.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
            return am
        var mat := am.surface_get_material(s)
        if _plain(mat):
            var m := mat as StandardMaterial3D
            var key := Vector3i(1 if m.metallic > 0.5 else 0, 1 if m.roughness > 0.45 else 0, m.cull_mode)
            if not groups.has(key):
                groups[key] = []
            groups[key].append(s)
            count += 1
        else:
            rest.append(s)
    if count <= groups.size():
        return am          # jorne se koi faida nahi
    var out := ArrayMesh.new()
    for s in rest:
        out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, am.surface_get_arrays(s))
        out.surface_set_material(out.get_surface_count() - 1, am.surface_get_material(s))
    for key in groups:
        var verts := PackedVector3Array()
        var normals := PackedVector3Array()
        var colors := PackedColorArray()
        var index := PackedInt32Array()
        for s in groups[key]:
            var a: Array = am.surface_get_arrays(s)
            var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
            var base := verts.size()
            verts.append_array(v)
            normals.append_array(a[Mesh.ARRAY_NORMAL])
            var paint := PackedColorArray()
            paint.resize(v.size())
            paint.fill((am.surface_get_material(s) as StandardMaterial3D).albedo_color)
            colors.append_array(paint)
            if a[Mesh.ARRAY_INDEX] == null:
                for i in v.size():
                    index.append(base + i)
            else:
                var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
                for i in ids:
                    index.append(base + i)
        var arrays: Array = []
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX] = verts
        arrays[Mesh.ARRAY_NORMAL] = normals
        arrays[Mesh.ARRAY_COLOR] = colors
        arrays[Mesh.ARRAY_INDEX] = index
        out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
        var mat := StandardMaterial3D.new()
        mat.vertex_color_use_as_albedo = true
        mat.vertex_color_is_srgb = true
        mat.metallic = 0.85 if key.x == 1 else 0.05
        mat.roughness = 0.75 if key.y == 1 else 0.25
        mat.cull_mode = key.z
        out.surface_set_material(out.get_surface_count() - 1, mat)
    return out
