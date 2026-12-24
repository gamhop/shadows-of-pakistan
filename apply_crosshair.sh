#!/bin/sh
# ~/shadows-of-pakistan mein chalayein. Dobara chalana mehfooz.
# 1) crosshair: ooper dekhte hue pehle jaisa, neeche dekhte hue hero ke sar ke thora ooper tak
# 2) Godot 4.2.1 -> 4.2.2 (Android par hero ghaib hone wala bug)
cd "$(dirname "$0")" || exit 1
python3 - <<'PY'
import re, sys
s = open("combat.gd", encoding="utf-8").read()
if "# crosshair sar tak" in s:
    print("  [skip] combat.gd")
else:
    u = "\t" if re.search(r"^\t", s, re.M) else "    "
    a = s.find("func _aim_point() -> Vector2:")
    b = s.find("func _shoot() -> void:")
    if a < 0 or b < a:
        print("  [FAIL] combat.gd mein _aim_point nahi mila"); sys.exit(1)
    new = [
        "func _aim_point() -> Vector2:",
        "    # crosshair sar tak: neeche dekhte hue hero ke sar ke thora ooper aa jata hai",
        "    var vp := get_viewport().get_visible_rect().size",
        "    var y := vp.y * AIM_Y",
        "    var cam := get_viewport().get_camera_3d()",
        "    var player := main_node.get(\"player\") as Node3D",
        "    if cam and player:",
        "        var head := cam.unproject_position(player.global_position + Vector3(0, 1.85, 0))",
        "        var low := clampf(head.y - vp.y * HEAD_GAP, vp.y * AIM_Y, vp.y * 0.47)",
        "        var pitch: float = main_node.get(\"cam_pitch\")",
        "        y = lerpf(y, low, clampf((0.1 - pitch) / 0.22, 0.0, 1.0))",
        "    return Vector2(vp.x / 2.0, y)",
    ]
    s = s[:a] + "\n".join(new).replace("    ", u) + "\n\n\n" + s[b:]
    s, n = re.subn(r"^const AIM_Y := .*$", "const AIM_Y := 0.2  # ooper dekhte hue crosshair ki jagah\nconst HEAD_GAP := 0.06  # sar aur crosshair ka fasla (chhota = sar ke qareeb)", s, count=1, flags=re.M)
    if n != 1:
        print("  [FAIL] AIM_Y nahi mila"); sys.exit(1)
    open("combat.gd", "w", encoding="utf-8").write(s)
    print("  [ok]   combat.gd")
p = ".github/workflows/android.yml"
w = open(p).read()
open(p, "w").write(w.replace("4.2.1", "4.2.2"))
print("  [ok]   workflow 4.2.2")
PY
[ $? -eq 0 ] || { echo "PATCH FAILED"; exit 1; }
echo "== CHECKS (expected) =="
echo "[1] crosshair (1):"; grep -c "# crosshair sar tak" combat.gd
echo "[2] 4.2.2 (2):"; grep -c "4\.2\.2" .github/workflows/android.yml
