#!/bin/sh
# Run inside ~/shadows-of-pakistan after unzipping. Safe to run twice.
cd "$(dirname "$0")" || exit 1
python3 - <<'PY'
import re, sys
s = open("combat.gd", encoding="utf-8").read()
pat = re.compile(r'^[ \t]*ui\.draw_string\([^\n]*"Kills: %d   Enemies: %d"[^\n]*\n', re.M)
if pat.search(s):
    s = pat.sub("", s, 1)
    open("combat.gd", "w", encoding="utf-8").write(s)
    print("  [ok]   Kills/Enemies line removed")
else:
    print("  [skip] Kills/Enemies line already removed")
PY
echo "== CHECKS =="
echo "[1] 'Enemies:' in combat.gd (0):"; grep -c "Enemies: %d" combat.gd
echo "[2] files:"; ls -l mission.gd economy.gd
