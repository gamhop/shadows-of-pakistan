#!/bin/sh
# Run inside ~/shadows-of-pakistan after unzipping. Safe to run twice.
cd "$(dirname "$0")" || exit 1
sh apply_economy.sh || exit 1
echo
sh apply_clean.sh || exit 1
echo
sh apply_enemy_face.sh || exit 1
echo
echo "ALL DONE"
