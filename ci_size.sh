#!/bin/sh
# APK ka size aur sab se bhaari files, build ke Summary page par.
OUT="${GITHUB_STEP_SUMMARY:-/dev/stdout}"
{
  echo "### APK size: $(($(stat -c %s "$1") / 1048576)) MB"
  echo "Chhoti ki gayi textures: $(cat /tmp/shrunk.txt 2>/dev/null || echo 0)"
  echo '```'
  echo "APK ke andar MB (kism ke hisaab se)"
  unzip -v "$1" | awk 'NF>=8 && $1+0>0 {n=$8; k=n; sub(/.*\./,"",k); s[k]+=$3} END {for (k in s) if (s[k]>1048576) printf "%7.1f  %s\n", s[k]/1048576, k}' | sort -rn
  echo
  echo "25 sab se bari files"
  unzip -v "$1" | awk 'NF>=8 && $1+0>0 {printf "%7.1f  %s\n", $3/1048576, $8}' | sort -rn | head -n 25
  echo '```'
} >> "$OUT"
