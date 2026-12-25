#!/bin/sh
# ~/shadows-of-pakistan mein chalayein. Dobara chalana mehfooz.
cd "$(dirname "$0")" || exit 1
python3 - <<'PY'
import sys
s = open("main.gd", encoding="utf-8").read()
if "sardar_camp.gd" in s:
    print("  [skip] main.gd"); sys.exit(0)
a = 'add_child(preload("res://updater.gd").new())\n'
i = s.find(a)
if i < 0:
    print("  [FAIL] main.gd mein updater line nahi mili"); sys.exit(1)
start = s.rfind("\n", 0, i) + 1
ind = s[start:i]
open("main.gd", "w", encoding="utf-8").write(s.replace(a, a + ind + 'add_child(preload("res://sardar_camp.gd").new())\n', 1))
print("  [ok]   main.gd")
PY
[ $? -eq 0 ] || { echo "PATCH FAILED"; exit 1; }
echo "== CHECKS (expected) =="
echo "[1] main.gd line (1):"; grep -c "sardar_camp.gd" main.gd
echo "[2] files:"; ls daku.gd daku_rig.gd daku.gdshader sardar_camp.gd assets/models/sardar.glb assets/models/daku_mask.png
