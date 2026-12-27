#!/bin/sh
# Vice City jaisa upar daayen wala HUD. Sirf hud.gd badalti hai.
ruko() { echo "RUKO: $1"; exit 1; }
[ -f main.gd ] && [ -f hud.gd ] || ruko "ghalat folder"
git pull -q --ff-only || ruko "GitHub se taaza code nahi aa saka - screenshot bhejein"
h=$(sha256sum hud.gd | cut -d' ' -f1)
[ "$h" = "f51c1f2a043b2ba499b3e1dfa208d99ab6b08598dd2b2d35096f5bff2166f386" ] || [ "$h" = "cc89be88acac88f050b9613a6619e9be97d39d63a0b96d0fa776694ab1f1e9cc" ] || [ "$h" = "de800020e8f157fbdd2f86d690b198ea875dd21f2859c0e10dbf97e5ce1af0a8" ] || ruko "hud.gd badal chuki hai - repo-check bhejein"
[ -f hud.new ] && mv hud.new hud.gd
git add hud.gd && { git diff --cached --quiet || git commit -q -m "HUD: bandook upar, settings naqshe ke upar"; } && git push
