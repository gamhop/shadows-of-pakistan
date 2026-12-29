#!/bin/sh
# ~/shadows-of-pakistan mein chalayein: har gaari aur bandook ki apni awaz.
cd "$(dirname "$0")" || exit 1
[ -f project.godot ] || { echo "Script ko project folder mein rakhein"; exit 1; }
P=$(mktemp) || exit 1
cat > "$P" <<'PATCH_EOF'
diff --git a/audio.gd b/audio.gd
index cee5ce7..7fcc6e0 100644
--- a/audio.gd
+++ b/audio.gd
@@ -5,6 +5,23 @@ extends Node
 # player/dushman ki chikhein, marna, dil ki dhadkan, saans, utha-na, khana/peena,
 # dawa, aur har button ki click.
 
+# har qism ki gaari ka engine: [dhamake/second, gehri sur Hz, shor, dhamake ki tezi] (poore Hz: loop saaf rahe)
+const ENGINES := {
+    "bike": [22.0, 130.0, 0.45, 4.0],
+    "rickshaw": [14.0, 95.0, 0.9, 9.0],
+    "car": [30.0, 70.0, 0.35, 2.0],
+    "sport": [44.0, 160.0, 0.25, 2.0],
+    "truck": [8.0, 45.0, 0.7, 3.0],
+    "tank": [6.0, 30.0, 1.3, 2.0],
+}
+# horn: [sur 1, sur 2, lambai, kitni "pon" ]
+const HORNS := {
+    "bike": [880.0, 1109.0, 0.3, 1],
+    "rickshaw": [620.0, 780.0, 0.55, 3],
+    "car": [420.0, 528.0, 0.5, 1],
+    "sport": [500.0, 630.0, 0.45, 2],
+    "truck": [185.0, 233.0, 1.0, 1],
+}
 const RATE := 11025
 const AMB_RATE := 8000
 
@@ -91,9 +108,9 @@ func _click() -> void:
 
 func _bus_for(kind: String) -> String:
     var bus := "Log"
-    if kind == "horn":
+    if kind.begins_with("horn"):
         bus = "Horn"
-    elif kind == "engine":
+    elif kind.begins_with("eng"):
         bus = "Engine"
     elif kind in ["wind", "traffic", "bird"]:
         bus = "Mahaul"
@@ -103,6 +120,31 @@ func _bus_for(kind: String) -> String:
 
 
 # ---------------- public ----------------
+# gaari ki qism us ke size aur raftar se
+func vehicle_kind(v: Node) -> String:
+    if preload("res://tank_fire.gd").is_tank(v):
+        return "tank"
+    var size = v.get("size")
+    if size == null:
+        return "car"
+    var sz: Vector3 = size
+    if sz.x < 1.0:
+        return "bike"
+    if sz.x < 1.5:
+        return "rickshaw"
+    if sz.z > 6.0:
+        return "truck"
+    var top = v.get("max_speed")
+    if top != null and float(top) >= 30.0:
+        return "sport"
+    return "car"
+
+
+func horn_for(v: Node) -> String:
+    var kind := vehicle_kind(v)
+    return "horn_" + ("truck" if kind == "tank" else kind)
+
+
 func play2d(kind: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
     if not bank.has(kind):
         return
@@ -147,9 +189,11 @@ func _process(delta: float) -> void:
         var sp := 0.0
         if cv:
             sp = absf(float(cv.get("speed")))
+        _engine("eng_" + vehicle_kind(cv) if cv else "engine")
         amb[2].volume_db = -13.0 + minf(sp, 15.0) * 0.25
         amb[2].pitch_scale = 0.8 + minf(sp / 14.0, 1.6)
     else:
+        _engine("engine")
         amb[2].pitch_scale = 1.0
 
     var player := main_node.get("player") as CharacterBody3D
@@ -203,6 +247,55 @@ func _process(delta: float) -> void:
 
 
 # ---------------- ambient loops ----------------
+func _engine(kind: String) -> void:
+    if bank.has(kind) and amb[2].stream != bank[kind]:
+        amb[2].stream = bank[kind]
+        amb[2].play()
+
+
+func _wav(buf: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
+    var data := PackedByteArray()
+    data.resize(buf.size() * 2)
+    for i in buf.size():
+        data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 30000.0))
+    var w := AudioStreamWAV.new()
+    w.format = AudioStreamWAV.FORMAT_16_BITS
+    w.mix_rate = rate
+    w.data = data
+    if loop:
+        w.loop_mode = AudioStreamWAV.LOOP_FORWARD
+        w.loop_end = buf.size()
+    return w
+
+
+func _gen_engine(p: Array) -> AudioStreamWAV:
+    var buf := PackedFloat32Array()
+    buf.resize(AMB_RATE * 2)
+    var r := RandomNumberGenerator.new()
+    r.seed = int(p[1])
+    var lp := 0.0
+    for i in buf.size():
+        var t := float(i) / float(AMB_RATE)
+        lp += (r.randf() * 2.0 - 1.0 - lp) * 0.15
+        var pulse := pow(absf(sin(PI * float(p[0]) * t)), float(p[3]))
+        buf[i] = (sin(TAU * float(p[1]) * t) * 0.45 + lp * float(p[2])) * pulse * 0.6 + sin(TAU * float(p[1]) * 0.5 * t) * 0.08
+    return _wav(buf, AMB_RATE, true)
+
+
+func _gen_horn(p: Array) -> AudioStreamWAV:
+    var dur: float = p[2]
+    var buf := PackedFloat32Array()
+    buf.resize(int(dur * float(RATE)))
+    var beat := dur / float(p[3])
+    for i in buf.size():
+        var t := float(i) / float(RATE)
+        var u := fmod(t, beat)
+        var env := clampf(u / 0.02, 0.0, 1.0) * clampf((beat * 0.8 - u) / 0.03, 0.0, 1.0)
+        var s := sin(TAU * float(p[0]) * t) + 0.8 * sin(TAU * float(p[1]) * t) + 0.4 * sin(TAU * float(p[0]) * 2.0 * t)
+        buf[i] = tanh(s * 1.6) * 0.3 * env
+    return _wav(buf, RATE, false)
+
+
 func _start_ambient() -> void:
     var names := ["wind", "traffic", "engine"]
     var vols := [-22.0, -23.0, -31.0]
@@ -237,6 +330,10 @@ func _build_bank() -> void:
     bank["wind"] = _gen(K_WIND, 3.0, AMB_RATE, true)
     bank["traffic"] = _gen(K_TRAFFIC, 3.0, AMB_RATE, true)
     bank["engine"] = _gen(K_ENGINE, 2.0, AMB_RATE, true)
+    for k in ENGINES:
+        bank["eng_" + k] = _gen_engine(ENGINES[k])
+    for k in HORNS:
+        bank["horn_" + k] = _gen_horn(HORNS[k])
 
 
 # insaani awaaz ke harmonics (formant gains)
diff --git a/combat.gd b/combat.gd
index 0920bb4..9e83c29 100644
--- a/combat.gd
+++ b/combat.gd
@@ -40,6 +40,15 @@ var holes: Array = []
 var hole_mat: StandardMaterial3D
 var rng := RandomNumberGenerator.new()
 var snd_shot: Array = []
+var gun_sounds: Array = []     # har bandook ki apni awaz
+var gun_kind := 0
+# [lambai, shor ki kami, gehri sur Hz, sur ki kami, karak]  (showroom ke WEAPONS ki tarteeb)
+const GUN_TONES := [
+    [0.28, 26.0, 85.0, 16.0, 0.5],     # Rifle
+    [0.24, 32.0, 120.0, 20.0, 0.9],    # Assault Rifle
+    [0.14, 48.0, 160.0, 34.0, 0.6],    # Machine Gun
+    [0.55, 10.0, 52.0, 7.0, 0.7],      # Heavy Rifle
+]
 var snd_idx := 0
 var snd_hit: AudioStreamPlayer
 var snd_head: AudioStreamPlayer
@@ -99,6 +108,7 @@ func _on_enemy_died() -> void:
 
 func set_weapon(dmg: float, rate: float, mag: int) -> void:
     w_damage = dmg
+    gun_kind = 0 if dmg < 25.0 else (1 if dmg < 29.0 else (2 if dmg < 40.0 else 3))
     w_rate = rate
     w_mag = mag
     ammo = mag
@@ -373,6 +383,8 @@ func _fire_feel(muzzle: Vector3) -> void:
     # gunshot sound (round-robin so shots overlap)
     var p: AudioStreamPlayer = snd_shot[snd_idx]
     snd_idx = (snd_idx + 1) % snd_shot.size()
+    if gun_kind < gun_sounds.size():
+        p.stream = gun_sounds[gun_kind]
     p.pitch_scale = rng.randf_range(0.93, 1.07)
     p.play()
     Input.vibrate_handheld(14)
@@ -492,9 +504,10 @@ func _bullet_hole(pos: Vector3, normal: Vector3) -> void:
 
 # ---------- procedural sounds (no audio files needed) ----------
 func _build_audio() -> void:
-    var shot := _synth(0.28, 0)
+    for tone in GUN_TONES:
+        gun_sounds.append(_shot(tone))
     for i in 4:
-        snd_shot.append(_player(shot, -4.0))
+        snd_shot.append(_player(gun_sounds[0], -4.0))
     snd_hit = _player(_synth(0.14, 1), -3.0)
     snd_head = _player(_synth(0.22, 2), -2.0)
     snd_wall = _player(_synth(0.1, 3), -8.0)
@@ -515,6 +528,25 @@ func _wave(kind: int, t: float, nz: float) -> float:
             return nz * exp(-t * 110.0) * 0.6 + sin(TAU * 2200.0 * t) * exp(-t * 120.0) * 0.3
 
 
+func _shot(p: Array) -> AudioStreamWAV:
+    var rate := 22050
+    var n := int(float(p[0]) * rate)
+    var data := PackedByteArray()
+    data.resize(n * 2)
+    var r := RandomNumberGenerator.new()
+    r.seed = int(p[2])
+    for i in n:
+        var t := float(i) / float(rate)
+        var nz := r.randf() * 2.0 - 1.0
+        var s := nz * exp(-t * float(p[1])) * 0.55 + sin(TAU * float(p[2]) * t) * exp(-t * float(p[3])) * 0.7 + nz * exp(-t * 90.0) * float(p[4])
+        data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
+    var w := AudioStreamWAV.new()
+    w.format = AudioStreamWAV.FORMAT_16_BITS
+    w.mix_rate = rate
+    w.data = data
+    return w
+
+
 func _player(stream: AudioStream, vol_db: float) -> AudioStreamPlayer:
     var p := AudioStreamPlayer.new()
     p.stream = stream
diff --git a/soldier_rig.gd b/soldier_rig.gd
index 465e298..57abbe1 100644
--- a/soldier_rig.gd
+++ b/soldier_rig.gd
@@ -166,7 +166,7 @@ func fire() -> void:
         if shots.is_empty():
             return
         sound = AudioStreamPlayer3D.new()
-        sound.stream = shots[0].stream
+        sound.stream = combat.get("gun_sounds")[0]
         sound.unit_size = 6.0
         sound.max_distance = 70.0
         sound.position = Vector3(0, 1.4, 0)
diff --git a/sound.gd b/sound.gd
index 558edcd..9c133a5 100644
--- a/sound.gd
+++ b/sound.gd
@@ -186,7 +186,7 @@ func _process(delta: float) -> void:
 func _honk(car: Node3D) -> void:
     var audio := get_tree().get_first_node_in_group("audio")
     if audio:
-        audio.call("play3d", "horn", car.global_position + Vector3(0, 1.2, 0), 4.0)
+        audio.call("play3d", audio.call("horn_for", car), car.global_position + Vector3(0, 1.2, 0), 4.0)
     var front := -car.global_transform.basis.z
     for v in get_tree().get_nodes_in_group("vehicles"):
         var other := v as Node3D
diff --git a/vehicle.gd b/vehicle.gd
index 89db3e3..fe88ca8 100644
--- a/vehicle.gd
+++ b/vehicle.gd
@@ -444,7 +444,7 @@ func _ai(delta: float) -> void:
         honk_cd = 5.0
         var au := get_tree().get_first_node_in_group("audio")
         if au:
-            au.call("play3d", "horn", global_position + Vector3(0, 1.2, 0), 0.0)
+            au.call("play3d", au.call("horn_for", self), global_position + Vector3(0, 1.2, 0), 0.0)
 
     # apni lane ki taraf narmi se mudna (steering), achanak nahi
     var want: Vector3
PATCH_EOF
if git apply --reverse --check "$P" 2>/dev/null; then echo "Pehle hi lag chuka hai"
elif git apply --check "$P"; then git apply "$P" && echo "Awazein lag gayin"
else echo "Nahi laga, kuch nahi badla"; rm -f "$P"; exit 1
fi
rm -f "$P"
