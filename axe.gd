extends Node3D

# Hero ki kulhari. GUN patti se chunein, FIRE se waar karein.
# Bandook ya rocket nikalte hi kulhari khud hat jati hai.

const Kit := preload("res://axe_kit.gd")
const Pose := preload("res://pose.gd")

var main_node: Node
var on := false
var kind := 0
var t := -1.0              # waar ka waqt; -1 = waar nahi ho raha
var hit_done := true
var models: Array = [null, null, null, null]
var skel: Skeleton3D
var pose: RefCounted


func _ready() -> void:
    add_to_group("axe")
    process_priority = 12      # animation, rifle aur mukke ke baad
    main_node = get_parent()


func _gun() -> Node:
    return get_tree().get_first_node_in_group("gun")


func _rocket() -> Node:
    return get_tree().get_first_node_in_group("rocket")


func equip(k: int) -> void:
    if bool(main_node.get("driving")) or bool(main_node.get("dying")):
        return
    var rocket := _rocket()
    if rocket and rocket.get("on"):
        rocket.call("toggle")
    var gun := _gun()
    if gun == null:
        return
    if not gun.get("holstered"):
        gun.call("_on_holster")
    if not gun.get("holstered") or gun.get("skel") == null:
        return
    if pose == null:
        skel = gun.get("skel")
        pose = Pose.new(skel)
    _stop()
    _hide_all()
    kind = k
    if models[k] == null:
        models[k] = Kit.make(k)
        if models[k] == null:
            return
        add_child(models[k])
    on = true
    var combat = main_node.get("combat")
    if combat:
        combat.set("cooldown", 1.0)


func off() -> void:
    if not on:
        return
    on = false
    _stop()
    _hide_all()
    var combat = main_node.get("combat")
    if combat:
        combat.set("cooldown", 0.3)


func _stop() -> void:
    if t >= 0.0 and pose:
        Kit.rest(pose)
    t = -1.0


func _hide_all() -> void:
    for m in models:
        if m:
            (m as Node3D).visible = false


func _punching() -> bool:
    for c in main_node.get_children():
        var s: Script = c.get_script()
        if s and s.resource_path == "res://melee.gd":
            return str(c.get("kind")) != ""
    return false


func _physics_process(_delta: float) -> void:
    if not on or bool(main_node.get("driving")):
        return
    var combat = main_node.get("combat")
    if combat == null:
        return
    combat.set("cooldown", 1.0)    # goli band
    if int(combat.get("fire_touch")) != -1 and t < 0.0 and not _punching():
        t = 0.0
        hit_done = false


func _process(delta: float) -> void:
    if not on:
        return
    var gun := _gun()
    var rocket := _rocket()
    if bool(main_node.get("dying")) or (gun and not gun.get("holstered")) or (rocket and rocket.get("on")):
        off()
        return
    var axe := models[kind] as Node3D
    var player := main_node.get("player") as Node3D
    if axe == null or player == null:
        return
    if bool(main_node.get("driving")):
        t = -1.0
        axe.visible = false
        return
    axe.visible = player.visible
    if t >= 0.0:
        var spec: Dictionary = Kit.KINDS[kind]
        player.rotation.y = main_node.get("cam_yaw")
        t += delta
        var a := clampf(t / float(spec["time"]), 0.0, 1.0)
        Kit.swing(pose, player.global_transform.basis, a)
        if not hit_done and a >= 0.55:
            hit_done = true
            _hit(spec)
        if a >= 1.0:
            Kit.rest(pose)
            t = -1.0
    Kit.hold(axe, kind, skel, player.global_transform.basis)


func _hit(spec: Dictionary) -> void:
    var combat = main_node.get("combat")
    var player := main_node.get("player") as Node3D
    if combat == null or player == null:
        return
    var holder = combat.get("holder")
    if holder == null or not is_instance_valid(holder):
        return
    var fwd := -player.global_transform.basis.z
    var struck := false
    for n in holder.get_children():
        var e := n as Node3D
        if e == null or not e.has_method("take_damage") or e.get("dead"):
            continue
        var to_e := e.global_position - player.global_position
        to_e.y = 0.0
        if to_e.length() > float(spec["range"]) or fwd.dot(to_e.normalized()) < 0.3:
            continue
        e.call("take_damage", float(spec["damage"]), e.global_position + Vector3(0, 1.2, 0), fwd, false)
        struck = true
        if kind != 1:      # sirf Great Axe ek waar mein kai dushman girati hai
            break
    if struck:
        var au := get_tree().get_first_node_in_group("audio")
        if au:
            au.call("play2d", "punch", 0.0)
        Input.vibrate_handheld(70)
