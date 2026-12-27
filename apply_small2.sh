#!/bin/sh
# Pehle check: pichli baar ke baad kisi aur ne kuch badla to ruk jao.
ruko() { echo "RUKO: $1"; git checkout -q -- ci_shrink.sh; exit 1; }
c=$(git log -1 --grep='^APK halki karo' --format=%H)
[ -n "$c" ] || ruko "pichla step push nahi hua - screenshot bhejein"
git diff --quiet "$c" HEAD -- . ':!build_test.txt' || ruko "repo mein naya kaam aaya hai - pehle repo-check bhejein"
git add ci_shrink.sh && git commit -q -m "APK halki: shadow mesh band" && git push
