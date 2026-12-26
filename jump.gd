extends Node

# Unchi jagah se gaari ya bike hawa mein jaye to utarne par inaam

const MIN_AIR := 0.5        # itne second hawa mein
const MIN_HEIGHT := 1.5     # itni unchai se

var main_node: Node
var car: CharacterBody3D
var last_y := 0.0
var rise := 0.0             # zameen par upar charhne ki raftar
var air := 0.0
var from_y := 0.0


func _ready() -> void:
    main_node = get_parent()
    process_physics_priority = 100     # gaari ke baad


func _physics_process(delta: float) -> void:
    var drive = main_node.get("drive")
    var now: CharacterBody3D = null
    if bool(main_node.get("driving")) and drive and is_instance_valid(drive.get("car")):
        now = drive.get("car") as CharacterBody3D
    if now != car:
        car = now
        air = 0.0
        rise = 0.0
        if car:
            last_y = car.global_position.y
    if car == null:
        return
    var y := car.global_position.y
    if car.is_on_floor():
        if air > MIN_AIR and from_y > MIN_HEIGHT:
            _reward()
        air = 0.0
        rise = clampf((y - last_y) / delta, 0.0, 12.0)
    else:
        if air == 0.0:
            from_y = last_y
            if rise > 1.0:
                car.velocity.y = rise     # ramp ke kinare se uchhaal
        air += delta
    last_y = y


func _reward() -> void:
    var prize := int(air * 4.0) * 100
    var eco = main_node.get("economy")
    if eco:
        eco.call("add_money", prize)
    var survival = main_node.get("survival")
    if survival:
        survival.call("_show_toast", "Chhalang %.1f second  +Rs %d" % [air, prize])
