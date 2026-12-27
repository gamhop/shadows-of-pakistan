#!/bin/sh
# RUN button khatam: joystick thoda = chalna, poora = bhaagna. Door wale dushman ruk jayen.
ruko() { echo "RUKO: $1"; exit 1; }
[ -f main.gd ] && [ -f hud.gd ] && [ -f enemy.gd ] || ruko "ghalat folder"
git pull -q --ff-only || ruko "GitHub se taaza code nahi aa saka - screenshot bhejein"
one() { [ "$(grep -c "$1" "$2")" = 1 ] || ruko "$2 alag hai - repo-check bhejein"; }
NEW='    run_on = not driving and stick.length() > 0.85'
if ! grep -q 'stick.length() > 0.85' main.gd; then
    one '^    if run_on and not driving and dir.length() <= 0.1:$' main.gd
    [ "$(grep -A1 'elif run_touch == -1 and not driving' main.gd | grep -c 'run_on = not run_on')" = 1 ] || ruko "main.gd alag hai - repo-check bhejein"
fi
if grep -q '_word(ui, r, "RUN"' hud.gd; then
    one '^    var r: Vector2 = main_node.call("_run_base")$' hud.gd
    one '^    var on := bool(main_node.get("run_on"))$' hud.gd
    one '^    _ring(ui, r, RUN_R, ' hud.gd
fi
grep -q 'dist > 150.0' enemy.gd || one '^    var dist := flat.length()$' enemy.gd

if ! grep -q 'stick.length() > 0.85' main.gd; then
    sed -i "s/^    if run_on and not driving and dir.length() <= 0.1:\$/$NEW\n&/" main.gd
    sed -i '/elif run_touch == -1 and not driving/{N;d;}' main.gd
fi
if grep -q '_word(ui, r, "RUN"' hud.gd; then
    sed -i '/^    var r: Vector2 = main_node.call("_run_base")$/d; /^    var on := bool(main_node.get("run_on"))$/d; /^    _ring(ui, r, RUN_R, /d; /^    _word(ui, r, "RUN"/d' hud.gd
fi
grep -q 'dist > 150.0' enemy.gd || sed -i '/^    var dist := flat.length()$/a\    if dist > 150.0:\n        return          # bohot door: na soche na gire' enemy.gd
git add main.gd hud.gd enemy.gd && { git diff --cached --quiet || git commit -q -m "Joystick se bhaagna, RUN button khatam, door ke dushman ruk jayen"; } && git push
