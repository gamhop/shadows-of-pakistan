extends AnimatableBody3D

# Race ke hareef ka thos dabba. Aap ki gaari takrae to dono par asar hota hai.

var entry: Dictionary = {}


func _init() -> void:
    sync_to_physics = false
    collision_layer = 1
    collision_mask = 0


func weight() -> float:
    var s: Vector3 = entry.get("size", Vector3(1.9, 1.5, 4.2))
    return maxf(s.x * s.z, 0.5)


# takkar: dheema ho jaye aur ek taraf sarak jaye
func bump(push: Vector3, _turn: float) -> void:
    if entry.is_empty():
        return
    var side := global_transform.basis.x
    entry["lane"] = clampf(float(entry["lane"]) + push.dot(side) * 0.12, -4.0, 4.0)
    var along := push.dot(-global_transform.basis.z)
    entry["speed"] = clampf(float(entry["speed"]) + along * 0.25, 0.0, 30.0)
