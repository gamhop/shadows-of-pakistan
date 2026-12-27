#!/bin/sh
# Run inside ~/shadows-of-pakistan. Dushman ka munh aap ki taraf karta hai. Safe to run twice.
# Agar kabhi ulta ho jaye to soldier_rig.gd mein "const FLIP := true" ko false kar dein.
cd "$(dirname "$0")" || exit 1
python3 - <<'PY'
import re, sys
s = open("soldier_rig.gd", encoding="utf-8").read()
if "const FLIP" in s:
    print("  [skip] already applied")
    sys.exit(0)
uni = "\t" if re.search(r"^\t", s, re.M) else "    "
a = 'const MODEL_PATH := "res://assets/models/enemy_soldier.glb"\n'
b = uni + "add_child(inst)\n" + uni + "return true\n"
if a not in s or b not in s:
    print("  [FAIL] expected text not found in soldier_rig.gd")
    sys.exit(1)
s = s.replace(a, a + "const FLIP := true   # model ka munh ulta tha, true = 180 degree ghuma do\n", 1)
s = s.replace(b, uni + "if FLIP:\n" + uni + uni + "inst.rotation.y = PI\n" + b, 1)
open("soldier_rig.gd", "w", encoding="utf-8").write(s)
print("  [ok]   enemy model turned 180 degrees")
PY
echo "== CHECK (expected 2) =="; grep -c "FLIP" soldier_rig.gd
