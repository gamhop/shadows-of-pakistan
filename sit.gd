extends CanvasLayer
# SIT button: hero kahin bhi baith jaye. Bench/kursi jaisi unchi cheez ho to us par, warna zameen par.

const Pose := preload("res://pose.gd")
const Layout := preload("res://layout.gd")
const AT := Vector2(-650, -470)     # neeche daayen kone se (markaz)
const R := 52.0

var main_node: Node
var btn: Button
var sitting := false
var chair := false
var seat_y := 0.14
var skel: Skeleton3D
var pose: RefCounted


func _ready() -> void:
    layer = 9
    process_priority = 11      # animation ke baad
    main_node = get_parent()
    btn = Button.new()
    btn.text = "SIT"
    btn.focus_mode = Control.FOCUS_NONE
    btn.add_theme_font_size_override("font_size", 28)
    var box := StyleBoxFlat.new()
    box.bg_color = Color(0.04, 0.06, 0.09, 0.45)
    box.border_color = Color(1, 1, 1, 0.65)
    box.set_border_width_all(3)
    box.set_corner_radius_all(int(R))
    for style in ["normal", "hover", "pressed"]:
        btn.add_theme_stylebox_override(style, box)
    add_child(btn)
    btn.anchor_left = 1.0
    btn.anchor_right = 1.0
    btn.anchor_top = 1.0
    btn.anchor_bottom = 1.0
    btn.pressed.connect(_toggle)


func _place() -> void:
    var at := AT + Layout.off("sit")
    btn.offset_left = at.x - R
    btn.offset_right = at.x + R
    btn.offset_top = at.y - R
    btn.offset_bottom = at.y + R


func _toggle() -> void:
    if sitting:
        _stand()
    else:
        _sit()


func _sit() -> void:
    var player := main_node.get("player") as CharacterBody3D
    var av := main_node.get("avatar") as Node3D
    if player == null or av == null or av.get("anim") == null or not player.is_on_floor():
        return
    var found := av.find_children("*", "Skeleton3D", true, false)
    if found.is_empty():
        return
    skel = found[0] as Skeleton3D
    pose = Pose.new(skel)
    # peeche bench jaisi cheez hai?
    var back := player.global_transform.basis.z
    var from := player.global_position + Vector3(0, 1.0, 0) + back * 0.35
    var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 0.95, 0))
    q.exclude = [player.get_rid()]
    var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
    chair = false
    seat_y = 0.14
    if not hit.is_empty():
        var h: float = hit["position"].y - player.global_position.y
        if h > 0.25 and h < 0.8:
            chair = true
            seat_y = h + 0.1
    sitting = true
    btn.text = "STAND"
    av.set("busy", true)          # chalne wali animation ruki rahe
    av.set("acting", "")
    av.set("act_end", 1.0e12)
    var anim: AnimationPlayer = av.get("anim")
    anim.speed_scale = 1.0
    av.call("_play", "sit_idle" if anim.has_animation("sit_idle") else "sit", 0.25)


func _stand() -> void:
    sitting = false
    btn.text = "SIT"
    var av := main_node.get("avatar") as Node3D
    if av == null:
        return
    av.set("busy", false)
    av.set("act_end", 0.0)
    av.set("cur", "")
    if not bool(main_node.get("driving")):
        av.position = Vector3.ZERO    # gaari mein drive.gd khud rakhta hai


func _process(_delta: float) -> void:
    var driving := bool(main_node.get("driving"))
    var dead := bool(main_node.get("dying"))
    btn.visible = not driving and not dead and not get_tree().paused
    _place()
    if not sitting or get_tree().paused:
        return
    var melee := _melee()
    var moving := (main_node.get("stick") as Vector2).length() > 0.3
    if driving or dead or moving or (melee and str(melee.get("kind")) != ""):
        _stand()
        return
    var av := main_node.get("avatar") as Node3D
    var player := main_node.get("player") as Node3D
    if av == null or player == null or not is_instance_valid(skel):
        return
    if not chair:                 # zameen par: tangein aage
        var fwd := -player.global_transform.basis.z
        var right := player.global_transform.basis.x
        for side in ["Left", "Right"]:
            var out := right * (-0.18 if side == "Left" else 0.18)
            pose.point(side + "UpperLeg", side + "LowerLeg", fwd + out + Vector3.UP * 0.3, 1.0)
            pose.point(side + "LowerLeg", side + "Foot", fwd + out - Vector3.UP * 0.35, 1.0)
    var i := skel.find_bone("Hips")
    if i >= 0:
        var rel := av.to_local(skel.global_transform * skel.get_bone_global_pose(i).origin)
        av.position.y = seat_y - (av.basis * rel).y


func _melee() -> Node:
    for c in main_node.get_children():
        var s: Script = c.get_script()
        if s and s.resource_path == "res://melee.gd":
            return c
    return null
