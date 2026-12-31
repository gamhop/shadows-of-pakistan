extends "res://soldier_rig.gd"

# Sardar aur gang: EK hi model (sardar.glb). look 0 = sardar, 1-6 = daku.
# Rifle pakarna, chalna, laat/mukka sab soldier_rig.gd wala hai.

const SARDAR_PATH := "res://assets/models/sardar.glb"
const MASK_PATH := "res://assets/models/daku_mask.png"
const SHADER := preload("res://daku.gdshader")
# [kapray, dhaat wala hissa, baal, baal ki motai, ganja, pehnne wali cheezein]
var looks := [
	[Color8(37, 34, 32), Color8(210, 96, 13), Color8(47, 29, 19), 0.0, false, []],
	[Color8(150, 120, 80), Color8(90, 60, 35), Color8(22, 18, 16), -0.022, false, ["x_turban", "x_beard"]],
	[Color8(78, 92, 52), Color8(60, 70, 40), Color8(22, 18, 16), -0.022, true, ["x_dome"]],
	[Color8(38, 52, 88), Color8(190, 190, 195), Color8(22, 18, 16), -0.022, false, ["x_cap"]],
	[Color8(112, 34, 36), Color8(40, 40, 42), Color8(22, 18, 16), -0.022, false, ["x_band", "x_mask"]],
	[Color8(196, 184, 158), Color8(30, 100, 90), Color8(16, 12, 10), 0.014, false, ["x_locks"]],
	[Color8(105, 108, 112), Color8(150, 110, 30), Color8(188, 186, 182), 0.02, false, ["x_beard"]],
]

const SUITS := [Color8(24, 24, 28), Color8(214, 170, 36), Color8(232, 230, 224)]   # kala, peela, safed
var look := 0
var suit := -1       # 0 se oopar ho to kapron ka rang SUITS se
var smat: ShaderMaterial
var sitting := false


func setup(_uniform: String = "fauji") -> bool:
	if not ResourceLoader.exists(SARDAR_PATH) or not ResourceLoader.exists(MASK_PATH):
		return false
	var scene := load(SARDAR_PATH) as PackedScene
	if scene == null:
		return false
	model = scene.instantiate() as Node3D
	if model == null:
		return false
	model.rotation.y = PI
	add_child(model)
	anim = _find(model, "AnimationPlayer") as AnimationPlayer
	skel = _find(model, "Skeleton3D") as Skeleton3D
	if anim == null or skel == null:
		return false
	_dress()
	for key in ["idle", "walk", "run", "rifle_idle", "rifle_walk", "rifle_run"]:
		if anim.has_animation(key):
			anim.get_animation(key).loop_mode = Animation.LOOP_LINEAR
	arm_r = _arm("Right")
	arm_l = _arm("Left")
	_build_rifle()
	pose = Pose.new(skel)
	process_priority = 10
	_play("rifle_idle", 0.0)
	return true


func _dress() -> void:
	var d: Array = looks[clampi(look, 0, looks.size() - 1)]
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.extra_cull_margin = 2.0
		var part := String(mi.name)
		if part.begins_with("x_"):
			mi.visible = (d[5] as Array).has(part)
			if look == 6 and part == "x_beard":
				var white := StandardMaterial3D.new()
				white.albedo_color = Color8(200, 198, 194)
				white.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.material_override = white
			continue
		var src := mi.get_active_material(0) as BaseMaterial3D
		if src == null:
			continue
		smat = ShaderMaterial.new()
		smat.shader = SHADER
		smat.set_shader_parameter("albedo_tex", src.albedo_texture)
		smat.set_shader_parameter("normal_tex", src.normal_texture)
		smat.set_shader_parameter("mask_tex", load(MASK_PATH))
		smat.set_shader_parameter("cloth_color", SUITS[suit % SUITS.size()] if suit >= 0 else d[0])
		smat.set_shader_parameter("accent_color", d[1])
		smat.set_shader_parameter("hair_color", d[2])
		smat.set_shader_parameter("cloth_base", Color8(37, 34, 32))
		smat.set_shader_parameter("accent_base", Color8(210, 96, 13))
		smat.set_shader_parameter("hair_base", Color8(47, 29, 19))
		smat.set_shader_parameter("skin_color", Color8(164, 113, 92))
		smat.set_shader_parameter("recolor", 0.0 if look == 0 else 1.0)
		smat.set_shader_parameter("hair_push", d[3])
		smat.set_shader_parameter("bald", 1.0 if d[4] else 0.0)
		mi.material_override = smat


# gaari mein baithna (model mein baithne ki animation nahi, is liye haddiyan mor kar).
# Wapas: koolhe ki oonchai.
func sit(on: bool) -> float:
	sitting = on
	skel.reset_bone_poses()
	turn_base.clear()
	turn_set.clear()
	if weapon:
		weapon.visible = not on
	if not on:
		cur = ""
		_play("rifle_idle", 0.0)
		return 0.95
	visible = true
	if anim.has_animation("idle"):
		anim.play("idle", 0.0)
		anim.advance(0.0)
	anim.pause()
	skel.force_update_all_bone_transforms()
	var hips := skel.find_bone("Hips")
	var high := 0.95
	if hips >= 0:
		high = to_local(skel.global_transform * skel.get_bone_global_pose(hips).origin).y
	var fwd := -global_transform.basis.z.normalized()
	var down := Vector3.DOWN
	var p := Pose.new(skel)
	for side in ["Left", "Right"]:
		p.point(side + "UpperLeg", side + "LowerLeg", fwd + down * 0.1, 1.0)
		p.point(side + "LowerLeg", side + "Foot", down + fwd * 0.15, 1.0)
		p.point(side + "UpperArm", side + "LowerArm", down + fwd * 0.35, 1.0)
		p.point(side + "LowerArm", side + "Hand", fwd + down * 0.35, 1.0)
	return high


func _process(delta: float) -> void:
	if sitting:
		return
	super._process(delta)
	if smat:
		smat.set_shader_parameter("flash", 0.0 if dead else flash_v)
