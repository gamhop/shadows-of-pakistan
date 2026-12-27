#!/bin/sh
# Run inside ~/shadows-of-pakistan after unzipping the pack. Safe to run twice.
cd "$(dirname "$0")" || exit 1

python3 - <<'PY'
import re, sys

def patch(path, edits):
    s = open(path, encoding="utf-8").read()
    uni = "\t" if re.search(r"^\t", s, re.M) else "    "
    def ind(t):
        return re.sub(r"(?m)^((?:    )+)", lambda m: uni * (len(m.group(1)) // 4), t)
    changed = False
    for name, old, new, marker in edits:
        old, new = ind(old), ind(new)
        if marker in s:
            print("  [skip] " + name + " (already applied)")
            continue
        if old not in s:
            print("  [FAIL] " + name + " (expected text not found)")
            sys.exit(1)
        s = s.replace(old, new, 1)
        changed = True
        print("  [ok]   " + name)
    if changed:
        open(path, "w", encoding="utf-8").write(s)

print("== main.gd: economy + showroom hooks ==")
patch("main.gd", [
    ("vars", "var mission: CanvasLayer\n",
     "var mission: CanvasLayer\nvar economy: CanvasLayer\nvar showroom: CanvasLayer\n",
     "var economy: CanvasLayer"),
    ("create nodes", '    mission = preload("res://mission.gd").new()\n',
     '    economy = preload("res://economy.gd").new()\n    add_child(economy)\n'
     '    showroom = preload("res://showroom.gd").new()\n    add_child(showroom)\n'
     '    mission = preload("res://mission.gd").new()\n',
     'res://economy.gd'),
    ("load_city hook", '    mission.call("respawn", lines, int(t["seed"]) + 3)\n',
     '    mission.call("respawn", lines, int(t["seed"]) + 3)\n    showroom.call("respawn", city, lines)\n',
     'showroom.call("respawn"'),
])

print("== combat.gd: weapon upgrades ==")
patch("combat.gd", [
    ("weapon vars", "var ammo := MAG_SIZE\n",
     "var ammo := MAG_SIZE\nvar w_damage := DAMAGE\nvar w_rate := FIRE_RATE\nvar w_mag := MAG_SIZE\n",
     "var w_damage"),
    ("damage", "var dmg := DAMAGE * (HEAD_MULT if head else 1.0)",
     "var dmg := w_damage * (HEAD_MULT if head else 1.0)", "w_damage * (HEAD_MULT"),
    ("fire rate", "        cooldown = FIRE_RATE\n", "        cooldown = w_rate\n", "cooldown = w_rate"),
    ("reload", "            ammo = MAG_SIZE\n", "            ammo = w_mag\n", "ammo = w_mag"),
    ("set_weapon", "func flash() -> void:\n",
     "func set_weapon(dmg: float, rate: float, mag: int) -> void:\n    w_damage = dmg\n    w_rate = rate\n    w_mag = mag\n    ammo = mag\n    reload_left = 0.0\n\n\nfunc flash() -> void:\n",
     "func set_weapon"),
])
PY
[ $? -eq 0 ] || { echo "PATCH FAILED - nothing more done"; exit 1; }

echo
echo "== CHECKS (expected in brackets) =="
echo "[1] economy/showroom lines in main.gd (7):"; grep -c "economy\|showroom" main.gd
echo "[2] weapon lines in combat.gd (9):"; grep -c "w_damage\|w_rate\|w_mag" combat.gd
echo "[3] files:"; ls -l economy.gd showroom.gd guard.gd mission.gd
