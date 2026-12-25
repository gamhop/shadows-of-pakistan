extends CanvasLayer

# Game khulte hi Udaan Beyond wali screen; 2.5 second baad ya chhoone par hat jati hai.

const IMAGE := "res://assets/ui/splash.png"
const HOLD := 2.5
const FADE := 0.5

var root: ColorRect
var t := 0.0


func _ready() -> void:
	layer = 128
	root = ColorRect.new()
	root.color = Color(0.06, 0.04, 0.03)
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pic := TextureRect.new()
	pic.texture = load(IMAGE) as Texture2D
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pic)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	t += minf(delta, 0.1)    # loading ke baad pehla frame lamba hota hai
	root.modulate.a = clampf((HOLD + FADE - t) / FADE, 0.0, 1.0)
	if t >= HOLD + FADE:
		queue_free()


# screen ke peeche ke buttons na dabein
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and t > 0.6:
		t = maxf(t, HOLD)
	get_viewport().set_input_as_handled()
