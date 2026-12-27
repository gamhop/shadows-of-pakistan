#!/bin/sh
# Supercar ka detail-level (LOD) wala code city.gd mein wapas lagata hai. Dobara chalana mehfooz.
cd "$(dirname "$0")" || exit 1
python3 - <<'PY'
import re, sys
s = open("city.gd", encoding="utf-8").read()
if "_setup_lods" in s:
    print("[ok] pehle se laga hua hai"); sys.exit(0)
s, n = re.subn(r'(?m)^([ \t]+)if key == "supercar":[ \t]*\n([ \t]+)', lambda m: m.group(0) + "_setup_lods(inst)\n" + m.group(2), s, count=1)
a = "func _limit_view("
if n != 1 or a not in s:
    print("[FAIL] city.gd mein jagah nahi mili, kuch nahi badla"); sys.exit(1)
ind = "\t" if re.search(r"(?m)^\t", s) else "    "
fn = '''# Model mein teen detail level hain: qareeb wala sirf qareeb dikhana
func _setup_lods(n: Node) -> void:
    var nm := str(n.name)
    if nm.begins_with("COL_"):
        n.queue_free()
        return
    var g := n as GeometryInstance3D
    if g:
        g.set_meta("lod", true)
        if nm.ends_with("LOD1"):
            g.visibility_range_begin = 15.0
            g.visibility_range_end = 40.0
        elif nm.ends_with("LOD2"):
            g.visibility_range_begin = 40.0
            g.visibility_range_end = 170.0
        else:
            g.visibility_range_end = 15.0
    for ch in n.get_children():
        _setup_lods(ch)


'''.replace("    ", ind)
s = s.replace(a, fn + a, 1)
open("city.gd", "w", encoding="utf-8").write(s)
print("[ok] supercar LOD code wapas lag gaya")
PY
