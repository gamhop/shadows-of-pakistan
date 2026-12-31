extends Node

# Gaari se nikala hua malik: uthta hai, gaari tak jata hai aur wapas le leta hai.

const VehicleScript := preload("res://vehicle.gd")

var car: Node3D
var home := Vector3.ZERO
var t := 0.0
var up := false
var rig: Node3D


func _process(delta: float) -> void:
    t += delta
    if t < 3.0:        # abhi gira hua
        return
    var d := get_parent() as Node3D
    if car == null or not is_instance_valid(car) or car.has_meta("wreck") or t > 30.0 or d.global_position.distance_to(car.global_position) > 60.0:
        d.queue_free()
        return
    if not up:
        up = true
        d.rotation = Vector3(0.0, d.rotation.y, 0.0)
        d.global_position.y = 0.1
        for c in d.get_children():
            if c != self and c.has_method("sit"):
                rig = c
                rig.call("sit", false)
                var gun = rig.get("weapon")
                if gun:
                    gun.visible = false
                for g in rig.find_children("*", "GeometryInstance3D", true, false):
                    g.visibility_range_end = 90.0
    var sz: Vector3 = car.get("size")
    var lp := car.to_local(d.global_position)
    var near := absf(lp.x) < sz.x / 2.0 + 1.0 and absf(lp.z) < sz.z / 2.0 + 1.0
    var pace := 0.0
    if not near:
        pace = 4.0
        var goal := car.global_position
        goal.y = d.global_position.y
        var to := goal - d.global_position
        d.rotation.y = atan2(-to.x, -to.z)
        d.global_position = d.global_position.move_toward(goal, pace * delta)
    if rig:
        rig.call("animate", pace, delta)
    if not near or car.has_meta("fallen"):
        return
    if car.get("mode") == VehicleScript.Mode.PLAYER:
        if absf(float(car.get("speed"))) > 3.0:
            return
        var main := get_tree().current_scene
        main.get("drive").call("_exit")      # aap ko bahir kheencha
        main.set("health", float(main.get("health")) - 8.0)
    elif car.get("driver") != null:
        return
    car.call("seat_owner", home)
    d.queue_free()
