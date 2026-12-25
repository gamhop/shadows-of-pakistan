extends Node

# Side stand sirf khari bike par nazar aaye

var stands: Array = []


func setup(model: Node) -> void:
    var nm := str(model.name)
    if nm.begins_with("Side_Stand") and model is Node3D:
        stands.append(model)
    for c in model.get_children():
        setup(c)


func _process(_delta: float) -> void:
    var parked: bool = int(get_parent().get("mode")) == 0    # vehicle.gd: Mode.PARKED
    for s in stands:
        s.visible = parked
