#!/bin/sh
# ~/shadows-of-pakistan mein chalayein: Settings mein Restart button.
cd "$(dirname "$0")" || exit 1
[ -f project.godot ] || { echo "Script ko project folder mein rakhein"; exit 1; }
P=$(mktemp) || exit 1
cat > "$P" <<'PATCH_EOF'
diff --git a/settings_menu.gd b/settings_menu.gd
index 357eab9..4ecf3c0 100644
--- a/settings_menu.gd
+++ b/settings_menu.gd
@@ -26,6 +26,8 @@ var walk_right := false    # paidal joystick: false = baayen, true = FIRE ke baa
 var car_one := false       # gaari: ek haath wala joystick (FIRE ki jagah)
 var btn_walk: Button
 var btn_one: Button
+var btn_restart: Button
+var restart_pakka := false   # ghalti se na ho: do dafa dabana parta hai
 var btn_speed: Button
 var btn_fire: Button
 var btn_smoke: Button
@@ -210,6 +212,9 @@ func _build_ui() -> void:
     btn_smoke = _make_button("", bsize)
     btn_smoke.pressed.connect(_on_smoke)
     box.add_child(btn_smoke)
+    btn_restart = _make_button("Restart", bsize)
+    btn_restart.pressed.connect(_on_restart)
+    box.add_child(btn_restart)
     var btn_close := _make_button("Close", bsize)
     btn_close.pressed.connect(_close)
     box.add_child(btn_close)
@@ -293,6 +298,16 @@ func _on_smoke() -> void:
     _apply()
 
 
+# game shuru se load hoti hai; paise, gaariyan aur hathiyar save rehte hain
+func _on_restart() -> void:
+    if not restart_pakka:
+        restart_pakka = true
+        btn_restart.text = "Pakka? Dobara dabayein"
+        return
+    get_tree().paused = false
+    get_tree().reload_current_scene()
+
+
 func _on_walk() -> void:
     walk_right = not walk_right
     _apply()
@@ -378,6 +393,8 @@ func _reset_main_input() -> void:
 
 func _open() -> void:
     _reset_main_input()
+    restart_pakka = false
+    btn_restart.text = "Restart"
     get_tree().paused = true
     menu.visible = true
     gear.visible = false
PATCH_EOF
if git apply --reverse --check "$P" 2>/dev/null; then echo "Pehle hi lag chuka hai"
elif git apply --check "$P"; then git apply "$P" && echo "Restart button lag gaya"
else echo "Nahi laga, kuch nahi badla"; rm -f "$P"; exit 1
fi
rm -f "$P"
