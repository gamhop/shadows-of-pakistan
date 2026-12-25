extends Node

# Supercar ki harkat: pahiye ghoomna, aage ke pahiye mudna, utarte/bethte darwaza.
# Model ka aage wala rukh +Z hai (game mein ulta ghumaya gaya hai).

const PLAYER_MODE := 2          # vehicle.gd: Mode.PLAYER
const DOOR_ANGLE := 1.1

var wheels: Array = []
var doors: Array = []
var spin := 0.0
var was_player := false


func setup(model: Node) -> void:
    _find(model)


func _find(n: Node) -> void:
    var nm := str(n.name)
    var node := n as Node3D
    if node:
        if nm.begins_with("Wheel_"):
            wheels.append({"node": node, "base": node.basis, "front": nm.begins_with("Wheel_F"),
                "side": 1.0 if node.position.x > 0.0 else -1.0})
        elif nm.begins_with("Steering_Wheel"):
            node.position.x = -absf(node.position.x)
        elif nm.begins_with("Door_"):
            # model +X wala darwaza ek taraf khulta hai, -X wala doosri taraf
            doors.append({"node": node, "base": node.basis, "right": nm.begins_with("Door_R"), "amount": 0.0})
    for c in n.get_children():
        _find(c)


func _process(delta: float) -> void:
    var car := get_parent()
    var is_player: bool = int(car.get("mode")) == PLAYER_MODE
    if is_player != was_player:
        was_player = is_player
        _open_and_close()

    var speed: float = car.get("speed")
    var yaw: float = -float(car.get("steer")) * float(car.get("steer_max"))
    spin = fmod(spin + speed / 0.34 * delta, TAU)
    for w in wheels:
        var turn := Basis(Vector3.UP, yaw if w["front"] else 0.0)
        var base: Basis = w["base"]
        w["node"].basis = turn * base * Basis(Vector3.RIGHT, spin * float(w["side"]))


func _open_and_close() -> void:
    open_door(true)     # driver (right)
    open_door(false)    # saath wali seat (left)


# Saathi ke liye baad mein sirf yeh bulana: open_door(false)
func open_door(right: bool) -> void:
    for d in doors:
        if d["right"] != right:
            continue
        var tw: Tween = d.get("tween")
        if tw:
            tw.kill()
        tw = create_tween()
        d["tween"] = tw
        tw.tween_method(_set_door.bind(d), float(d["amount"]), 1.0, 0.35)
        tw.tween_interval(0.5)
        tw.tween_method(_set_door.bind(d), 1.0, 0.0, 0.35)


func _set_door(v: float, d: Dictionary) -> void:
    d["amount"] = v
    var base: Basis = d["base"]
    var way := DOOR_ANGLE if d["right"] else -DOOR_ANGLE
    d["node"].basis = Basis(Vector3.UP, way * v) * base
