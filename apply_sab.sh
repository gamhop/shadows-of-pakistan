#!/bin/sh
# ~/shadows-of-pakistan mein unzip karke chalayein. Dobara chalana mehfooz hai.
cd "$(dirname "$0")" || exit 1
[ -f project.godot ] || { echo "Zip ko project folder mein kholein"; exit 1; }
FAIL=0
for P in update_patches/*.patch; do
  if git apply --reverse --check "$P" 2>/dev/null; then echo "Pehle se laga hua: $P"
  elif git apply --check "$P"; then git apply "$P" && echo "Lag gaya: $P"
  else echo "NAHI LAGA: $P"; FAIL=1
  fi
done
[ $FAIL = 0 ] && echo "SAB UPDATES LAG GAYE" || { echo "Upar wala error mujhe bhejein"; exit 1; }
