#!/bin/sh
# ~/shadows-of-pakistan mein chalayein. Dobara chalana mehfooz.
# Godot 4.2.2 ko build ke waqt Java SDK ka rasta batata hai.
cd "$(dirname "$0")" || exit 1
python3 - <<'PY'
import sys
p = ".github/workflows/android.yml"
s = open(p).read()
if "java_sdk_path" in s:
    print("  [skip] pehle se laga hua hai"); sys.exit(0)
a = "          godot --headless --verbose --editor --quit || true\n"
if s.count(a) != 1:
    print("  [FAIL] workflow mein line nahi mili"); sys.exit(1)
add = r'''          JAVA_DIR=$(dirname "$(dirname "$(readlink -f "$(command -v java || command -v jarsigner)")")")
          test -x "$JAVA_DIR/bin/java" || { echo "Java nahi mila: $JAVA_DIR"; exit 1; }
          SETTINGS=$(ls ~/.config/godot/editor_settings-4*.tres | head -n 1)
          sed -i '/^export\/android\/java_sdk_path/d' "$SETTINGS"
          sed -i "/^\[resource\]/a export/android/java_sdk_path = \"$JAVA_DIR\"" "$SETTINGS"
          grep -n "export/android/" "$SETTINGS"
'''
open(p, "w").write(s.replace(a, a + add))
print("  [ok]   workflow")
PY
echo "== CHECK (expected 2) =="; grep -c "java_sdk_path" .github/workflows/android.yml
