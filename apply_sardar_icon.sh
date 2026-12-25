#!/bin/sh
# Sardar gang + Udaan Beyond icon, ek saath. Dobara chalana mehfooz.
cd "$(dirname "$0")" || exit 1
sh apply_sardar.sh || exit 1
sh apply_icon.sh || exit 1
echo "== SAB LAG GAYA =="
