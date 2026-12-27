#!/bin/sh
# Car aur supercar mein hero ko neeche bithao. Pehle check: koi naya kaam aaya to ruk jao.
ruko() { echo "RUKO: $1"; exit 1; }
[ -f drive.gd ] || ruko "ghalat folder"
git diff --quiet 42c6cd6 HEAD -- . ':!ci_shrink.sh' ':!ci_size.sh' ':!.github' ':!build_test.txt' || ruko "repo mein naya kaam aaya hai - pehle repo-check bhejein"
grep -Eq 'return Vector3\(0\.36, -0\.(52|78), -0\.05\)' drive.gd || ruko "supercar ki seat alag hai"
grep -Eq 'return Vector3\(0\.(45, -0\.35|40, -0\.65), -0\.15\)' drive.gd || ruko "car ki seat alag hai"
sed -i 's/return Vector3(0\.36, -0\.52, -0\.05)/return Vector3(0.36, -0.78, -0.05)/; s/return Vector3(0\.45, -0\.35, -0\.15)/return Vector3(0.40, -0.65, -0.15)/' drive.gd
git add drive.gd && git commit -q -m "Gaari mein hero neeche baithe" && git push
