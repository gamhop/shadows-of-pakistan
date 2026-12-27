#!/bin/sh
# Run inside ~/shadows-of-pakistan after unzipping. Safe to run twice.
# 7 GLB files Downloads mein honi chahiye (egg-carton, chips-bag, cereal-box, bottle-return-machine, atm, lavender-bush, daisy-patch).
cd "$(dirname "$0")" || exit 1

echo "== models: assets/models/ =="
mkdir -p assets/models
MISSING=0
for N in egg-carton chips-bag cereal-box bottle-return-machine atm lavender-bush daisy-patch; do
    F=$(ls -t ~/storage/downloads/*"$N"*.glb /storage/emulated/0/Download/*"$N"*.glb 2>/dev/null | head -1)
    if [ -n "$F" ]; then
        cp "$F" "assets/models/$N.glb"
        echo "[ok]   $N.glb"
    elif [ -s "assets/models/$N.glb" ]; then
        echo "[skip] $N.glb (already there)"
    else
        echo "[MISS] $N.glb nahi mili (uski jagah simple shape lagegi)"
        MISSING=1
    fi
done

python3 - <<'PY'
import re, sys
s = open("main.gd", encoding="utf-8").read()
if "bakery" in s:
    print("  [skip] main.gd already patched")
    sys.exit(0)
uni = "\t" if re.search(r"^\t", s, re.M) else "    "
def ind(t):
    return re.sub(r"(?m)^((?:    )+)", lambda m: uni * (len(m.group(1)) // 4), t)
edits = [
    ("var showroom: CanvasLayer\n", "var showroom: CanvasLayer\nvar bakery: CanvasLayer\n"),
    ("    add_child(showroom)\n", "    add_child(showroom)\n    bakery = preload(\"res://bakery.gd\").new()\n    add_child(bakery)\n"),
    ('    showroom.call("respawn", city, lines)\n', '    showroom.call("respawn", city, lines)\n    bakery.call("respawn", city, lines)\n'),
]
for old, new in edits:
    old, new = ind(old), ind(new)
    if old not in s:
        print("  [FAIL] expected text not found in main.gd: " + old.strip())
        print("         pehle shadows-all-updates.zip apply karein")
        sys.exit(1)
    s = s.replace(old, new, 1)
open("main.gd", "w", encoding="utf-8").write(s)
print("  [ok]   main.gd: bakery added")
PY
[ $? -eq 0 ] || { echo "PATCH FAILED"; exit 1; }

echo "== CHECKS (expected in brackets) =="
echo "[1] bakery lines in main.gd (4):"; grep -c "bakery" main.gd
echo "[2] models in assets/models (purane + 7):"; ls assets/models | grep -c "glb"
ls -l bakery.gd
