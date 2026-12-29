extends CanvasLayer

# Sirf sehat: aahista wapas aati hai, khatam ho to YOU DIED. Saath mein chhote paighaam (toast).
# Bhook, pyaas, saman aur bag hata diye gaye hain.

const REGEN := 1.0    # sehat per second
const FALL_TIME := 2.0  # girne ki animation ke baad menu

var main_node: Node
var toast: Label
var toast_time := 0.0
var death_menu: Control
var last_health := 100.0
var shake_t := 0.0
var shake_amp := 0.0
var shake_prev := Vector2.ZERO
var dying := false
var dying_t := 0.0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    layer = 11
    main_node = get_parent()
    _build_ui()


func respawn(_lines: Array, _seed_v: int) -> void:
    pass


func _build_ui() -> void:
    var root := Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    toast = Label.new()
    toast.add_theme_font_size_override("font_size", 44)
    toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    toast.visible = false
    root.add_child(toast)
    toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    toast.offset_top = 170.0
    toast.offset_bottom = 240.0

    death_menu = Control.new()
    death_menu.visible = false
    root.add_child(death_menu)
    death_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var dim := ColorRect.new()
    dim.color = Color(0.35, 0, 0, 0.7)
    death_menu.add_child(dim)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var center := CenterContainer.new()
    death_menu.add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 12)
    center.add_child(box)
    var title := Label.new()
    title.text = "YOU DIED"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 52)
    box.add_child(title)
    var restart_btn := Button.new()
    restart_btn.text = "Restart"
    restart_btn.add_theme_font_size_override("font_size", 40)
    restart_btn.custom_minimum_size = Vector2(760, 100)
    restart_btn.pressed.connect(_restart)
    box.add_child(restart_btn)


func _process(delta: float) -> void:
    if get_tree().paused:
        return
    var health: float = main_node.get("health")
    _watch_hits(health, delta)
    if health <= 0.0:
        if not dying:
            _start_dying()
        dying_t += delta
        if dying_t >= FALL_TIME:
            get_tree().paused = true
            death_menu.visible = true
        return
    if health < 100.0:
        main_node.set("health", minf(health + REGEN * delta, 100.0))
    if toast_time > 0.0:
        toast_time -= delta
        if toast_time <= 0.0:
            toast.visible = false


func _start_dying() -> void:
    dying = true
    dying_t = 0.0
    main_node.set("dying", true)
    var gun := get_tree().get_first_node_in_group("gun")
    if gun and not gun.get("holstered"):
        gun.call("_on_holster")
    var av := main_node.get("avatar") as Node3D
    var started := false
    if av and av.has_method("fall") and not bool(main_node.get("driving")):
        started = bool(av.call("fall"))
    if not started:
        dying_t = FALL_TIME      # gaari mein ya animation na ho to foran menu


# Sehat girne par: hero ka jhatka + kamre ka halka hilna. melee.gd bhi add_shake() bulata hai.
func _watch_hits(health: float, delta: float) -> void:
    var drop := last_health - health
    last_health = health
    if drop > 0.5 and health > 0.0 and not bool(get("dying")) and not bool(main_node.get("driving")):
        var av := main_node.get("avatar") as Node3D
        if av and av.has_method("flinch"):
            av.call("flinch", clampf(drop / 12.0, 0.5, 1.5))
        add_shake(clampf(drop / 25.0, 0.25, 1.0))
    _tick_shake(delta)


func add_shake(power: float) -> void:
    shake_amp = maxf(shake_amp, 0.012 * power)
    shake_t = 0.22


func _tick_shake(delta: float) -> void:
    var off := Vector2.ZERO
    if shake_t > 0.0:
        shake_t -= delta
        var k := clampf(shake_t / 0.22, 0.0, 1.0)
        off = Vector2(sin(shake_t * 90.0), cos(shake_t * 70.0)) * shake_amp * k
        var gun := get_tree().get_first_node_in_group("gun")
        var lens := get_viewport().get_camera_3d()
        if gun and lens and bool(gun.get("aiming")):
            off *= lens.fov / 60.0 * 0.4    # zoom mein hilna bohat kam
    elif shake_prev != Vector2.ZERO:
        shake_amp = 0.0
    var yaw: float = main_node.get("cam_yaw")
    var pit: float = main_node.get("cam_pitch")
    main_node.set("cam_yaw", yaw - shake_prev.x + off.x)
    main_node.set("cam_pitch", pit - shake_prev.y + off.y)
    shake_prev = off


func _show_toast(text: String) -> void:
    toast.text = text
    toast.visible = true
    toast_time = 1.4


func _restart() -> void:
    # marne ke baad: saathi aur bandookein khatam, paisa baqi
    var eco = main_node.get("economy")
    if eco:
        eco.set("weapons_owned", [0])
        eco.set("weapon", 0)
        eco.set("arms", [])
        eco.call("save_game")
    if FileAccess.file_exists("user://friends.json"):
        DirAccess.remove_absolute("user://friends.json")
    get_tree().paused = false
    get_tree().reload_current_scene()
