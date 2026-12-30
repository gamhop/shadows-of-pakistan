extends RefCounted
# Sakin cheezon ko material ke hisaab se jod kar kam draw calls banata hai.
# Nazar mein kuch nahi badalta; sirf phone ko kam hukm milte hain.

static var cache: Dictionary = {}    # model ka naam -> juda hua mesh
static var scenes: Dictionary = {}   # file -> load kiya hua model, dobara disk se na parhna pare


static func scene(path: String) -> PackedScene:
    if not scenes.has(path):
        scenes[path] = load(path)
    return scenes[path]


static func _ok(mi: MeshInstance3D) -> bool:
    if mi.mesh == null or mi.skin != null or not mi.visible or mi.get_child_count() > 0:
        return false
    if mi.transparency > 0.0 or mi.material_overlay != null:
        return false
    var am := mi.mesh as ArrayMesh
    if am:
        if am.get_blend_shape_count() > 0:
            return false
        for s in am.get_surface_count():
            if am.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
                return false
    return true


# har surface ki pehchan: ek material + ek jaisi banawat hi jud sakti hai
static func _key(mi: MeshInstance3D, s: int) -> String:
    var mat: Material = mi.get_active_material(s)
    var am := mi.mesh as ArrayMesh
    var fmt: int = am.surface_get_format(s) if am else 0
    return "%d_%d_%d" % [mat.get_instance_id() if mat else 0, fmt, 1 if am else 0]


static func _gain(list: Array) -> bool:
    var keys: Dictionary = {}
    var total := 0
    for item in list:
        var mi: MeshInstance3D = item[0]
        for s in mi.mesh.get_surface_count():
            keys[_key(mi, s)] = true
            total += 1
    return keys.size() < total


static func _combine(list: Array) -> ArrayMesh:
    var tools: Dictionary = {}
    for item in list:
        var mi: MeshInstance3D = item[0]
        var xf: Transform3D = item[1]
        for s in mi.mesh.get_surface_count():
            var k := _key(mi, s)
            if not tools.has(k):
                var fresh := SurfaceTool.new()
                fresh.begin(Mesh.PRIMITIVE_TRIANGLES)
                tools[k] = [fresh, mi.get_active_material(s)]
            var st: SurfaceTool = tools[k][0]
            st.append_from(mi.mesh, s, xf)
    var out := ArrayMesh.new()
    for k in tools:
        var tool_st: SurfaceTool = tools[k][0]
        var mat: Material = tools[k][1]
        tool_st.set_material(mat)
        tool_st.commit(out)
    return out


static func _add(to: Node3D, mesh: ArrayMesh, far: float) -> void:
    var node := MeshInstance3D.new()
    node.mesh = mesh
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.visibility_range_end = far
    to.add_child(node)


# ek GLB model (ghar, darakht): pehli dafa jodo, phir har copy wahi mesh le
static func model(root: Node3D, name: String, far: float) -> void:
    var list: Array = []
    for m in root.find_children("*", "MeshInstance3D", true, false):
        var mi := m as MeshInstance3D
        if not _ok(mi):
            continue
        var t: Transform3D = mi.transform
        var up := mi.get_parent() as Node3D
        while up != null and up != root:
            t = up.transform * t
            up = up.get_parent() as Node3D
        if t.basis.determinant() > 0.0:
            list.append([mi, t])
    if list.size() < 2 or not _gain(list):
        return
    if not cache.has(name):
        cache[name] = _combine(list)
    _add(root, cache[name], far)
    for item in list:
        var old: MeshInstance3D = item[0]
        old.get_parent().remove_child(old)
        old.queue_free()


# block ke sakin dabbe (sadak, taar, khambe)
static func boxes(block: Node3D, nodes: Array, far: float = 0.0) -> void:
    var list: Array = []
    for n in nodes:
        var mi := n as MeshInstance3D
        if mi and _ok(mi):
            var xf: Transform3D = mi.transform
            var up := mi.get_parent() as Node3D
            if up != block:            # thele ke hisse: thele ki jagah bhi shamil
                xf = up.transform * xf
            list.append([mi, xf])
    if list.size() < 2 or not _gain(list):
        return
    _add(block, _combine(list), far)
    for item in list:
        var old: MeshInstance3D = item[0]
        old.get_parent().remove_child(old)
        old.queue_free()
