extends CanvasLayer

# Sirf sehat: aahista wapas aati hai, khatam ho to YOU DIED. Saath mein chhote paighaam (toast).
# Bhook, pyaas, saman aur bag hata diye gaye hain.

const REGEN := 1.0    # sehat per second

var main_node: Node
var toast: Label
var toast_time := 0.0
var death_menu: Control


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
    if health <= 0.0:
        get_tree().paused = true
        death_menu.visible = true
        return
    if health < 100.0:
        main_node.set("health", minf(health + REGEN * delta, 100.0))
    if toast_time > 0.0:
        toast_time -= delta
        if toast_time <= 0.0:
            toast.visible = false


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
        eco.call("save_game")
    if FileAccess.file_exists("user://friends.json"):
        DirAccess.remove_absolute("user://friends.json")
    get_tree().paused = false
    get_tree().reload_current_scene()
