#!/bin/sh
# ~/shadows-of-pakistan mein chalayein. Dobara chalana mehfooz.
cd "$(dirname "$0")" || exit 1
python3 - <<'PY'
import re, sys

def read(f): return open(f, encoding="utf-8").read()
def write(f, s): open(f, "w", encoding="utf-8").write(s)

s = read("project.godot")
if "boot_splash/image" not in s:
    a = "[application]\n"
    if a not in s:
        print("  [FAIL] project.godot"); sys.exit(1)
    s = s.replace(a, a + '\nconfig/icon="res://assets/ui/icon.png"\nboot_splash/image="res://assets/ui/splash.png"\nboot_splash/fullsize=true\nboot_splash/bg_color=Color(0.06, 0.04, 0.03, 1)\n', 1)
    write("project.godot", s)
print("  [ok]   project.godot")

s = read("export_presets.cfg")
if "launcher_icons/main_192x192" not in s:
    add = ('launcher_icons/main_192x192="res://assets/ui/icon_192.png"\n'
           'launcher_icons/adaptive_foreground_432x432="res://assets/ui/icon_fg.png"\n'
           'launcher_icons/adaptive_background_432x432="res://assets/ui/icon_bg.png"\n')
    s, n = re.subn(r"(?m)^(package/unique_name=.*\n)", lambda m: add + m.group(1), s)
    if not n:
        print("  [FAIL] export_presets.cfg"); sys.exit(1)
    write("export_presets.cfg", s)
print("  [ok]   export_presets.cfg")

s = read("main.gd")
if "intro.gd" not in s:
    s, n = re.subn(r"(?m)^([ \t]+)load_city\(0\)[ \t]*\n",
                   lambda m: m.group(0) + m.group(1) + 'add_child(preload("res://intro.gd").new())\n', s, count=1)
    if not n:
        print("  [FAIL] main.gd"); sys.exit(1)
    write("main.gd", s)
print("  [ok]   main.gd")
PY
[ $? -eq 0 ] || { echo "PATCH FAILED"; exit 1; }
echo "== CHECKS (expected 1, 6, 1) =="
grep -c "boot_splash/image" project.godot
grep -c "launcher_icons" export_presets.cfg
grep -c "intro.gd" main.gd
