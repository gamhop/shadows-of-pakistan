extends "res://enemy.gd"

# Sardar (look 0) aur uske 6 daku. Har ek ka apna dimagh aur andaz.

const DakuRig := preload("res://daku_rig.gd")

var look := 0
var title := "Sardar"
var max_hp := 600.0       # aam dushman 100
var reward := 5000
var extra_cd := -0.6      # goli ke darmiyan waqfa: minus = tez
var size := 1.12


func _ready() -> void:
	if look > 0:
		title = "Daku %d" % look
		max_hp = 130.0
		reward = 700
		extra_cd = 0.8
		size = 1.0
		if look == 2:
			holds_fire = true    # goli nahi: bhaag kar laat/mukka
			max_hp = 180.0
		elif look == 5:
			extra_cd = -0.3      # tez fire
		elif look == 6:
			max_hp = 220.0       # purana, mazboot
	super._ready()
	var r := DakuRig.new()
	r.look = look
	if r.call("setup"):
		if rig:
			rig.queue_free()
		rig = r
		add_child(rig)
		rig.scale = Vector3.ONE * size
	else:
		r.free()


func take_damage(amount: float, hit_pos: Vector3 = Vector3.ZERO, hit_dir: Vector3 = Vector3.ZERO, head: bool = false) -> void:
	super.take_damage(amount * MAX_HEALTH / max_hp, hit_pos, hit_dir, head)
	if look == 0:
		knock *= 0.2
		stagger = 0.0


func _shoot(dist: float) -> void:
	super._shoot(dist)
	attack_cd = maxf(attack_cd + extra_cd, 0.3)


func _die() -> void:
	super._die()
	var economy: Node = main_node.get("economy")
	if economy:
		economy.call("add_money", reward)
	var survival: Node = main_node.get("survival")
	if survival:
		survival.call("_show_toast", "%s mara gaya!  +Rs %d" % [title, reward])
