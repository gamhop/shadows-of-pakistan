extends RefCounted

# Haddiyon se mukka aur laat: hero aur fauji dono ke liye.
# Animation chalne ke BAAD bulana hai. basis = character ka rukh (-Z aage).

var skel: Skeleton3D
var base: Dictionary = {}
var last: Dictionary = {}


func _init(s: Skeleton3D) -> void:
    skel = s


# haddi ko duniya ke "axis" par "angle" ghumao; bar bar bulane se jama nahi hota
func swing(bone_name: String, axis: Vector3, angle: float) -> void:
    var i := skel.find_bone(bone_name)
    if i < 0:
        return
    var now := skel.get_bone_pose_rotation(i)
    if not (last.has(i) and now.is_equal_approx(last[i])):
        base[i] = now
    var pb := Basis()
    var parent := skel.get_bone_parent(i)
    if parent >= 0:
        pb = skel.get_bone_global_pose(parent).basis.orthonormalized()
    var ax := (skel.global_transform.basis.inverse() * axis).normalized()
    var from: Quaternion = base[i]
    var q := (pb.inverse() * Basis(ax, angle) * pb * Basis(from)).orthonormalized().get_rotation_quaternion()
    skel.set_bone_pose_rotation(i, q)
    last[i] = q
    skel.force_update_all_bone_transforms()


# haddi ko is taraf seedha karo (k = 0 se 1)
func point(bone_name: String, child_name: String, world_dir: Vector3, k: float) -> void:
    var i := skel.find_bone(bone_name)
    var c := skel.find_bone(child_name)
    if i < 0 or c < 0:
        return
    var now := skel.global_transform.basis * (skel.get_bone_global_pose(c).origin - skel.get_bone_global_pose(i).origin)
    if now.length() < 0.0001:
        return
    var a := now.normalized()
    var b := world_dir.normalized()
    var axis := a.cross(b)
    if axis.length() < 0.001:
        return
    swing(bone_name, axis.normalized(), a.angle_to(b) * k)


func punch(basis: Basis, k: float) -> void:
    var fwd := -basis.z
    var right := basis.x
    swing("Chest", Vector3.UP, 0.45 * k)      # kandha aage
    point("RightUpperArm", "RightLowerArm", fwd - right * 0.2, k)
    point("RightLowerArm", "RightHand", fwd - right * 0.1, k)
    point("LeftUpperArm", "LeftLowerArm", Vector3.DOWN + fwd * 0.4, k)
    point("LeftLowerArm", "LeftHand", fwd + Vector3.UP * 0.8, k)


func kick(basis: Basis, k: float) -> void:
    var right := basis.x
    swing("RightUpperLeg", right, 1.45 * k)
    swing("RightLowerLeg", right, -0.35 * sin(PI * k))
    swing("Spine", right, 0.18 * k)          # dhar thora peeche


# poori laat, u = 0 se 1: ghutna uthao, tang jhatke se seedhi, thora roko, wapas
func full_kick(basis: Basis, u: float) -> void:
    var fwd := -basis.z
    var w := smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.68, 1.0, u))
    var out := smoothstep(0.25, 0.48, u) * (1.0 - smoothstep(0.68, 0.88, u))
    for bone_name in ["Spine", "RightUpperLeg", "RightLowerLeg"]:
        var i := skel.find_bone(bone_name)
        if i >= 0 and base.has(i) and skel.get_bone_pose_rotation(i).is_equal_approx(last[i]):
            skel.set_bone_pose_rotation(i, base[i])
    skel.force_update_all_bone_transforms()
    swing("Spine", basis.x, 0.3 * w)          # dhar peeche
    var thigh := (fwd + Vector3.UP * 0.12).normalized()
    var folded := (Vector3.DOWN - fwd * 0.35).normalized()
    point("RightUpperLeg", "RightLowerLeg", thigh, w)
    point("RightLowerLeg", "RightFoot", folded.slerp(thigh, out), w)


func rest(what: String) -> void:
    var names := ["Chest", "RightUpperArm", "RightLowerArm", "LeftUpperArm", "LeftLowerArm"]
    if what == "kick":
        names = ["RightUpperLeg", "RightLowerLeg", "Spine"]
    for bone_name in names:
        var i := skel.find_bone(bone_name)
        if i >= 0 and base.has(i):
            skel.set_bone_pose_rotation(i, base[i])
            base.erase(i)
            last.erase(i)
