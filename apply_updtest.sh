#!/bin/sh
# Update button: browser khulne se pehle wajah dikhaye. Sirf updater.gd badalti hai.
ruko() { echo "RUKO: $1 - is ka screenshot bhejein, kuch nahi badla."; rm -f updater.new; exit 1; }
[ -f updater.gd ] && [ -f updater.new ] || ruko "ghalat folder"
H=$(git hash-object updater.gd)
[ "$H" = "214c855f548312bbf469b8da19de1cd985b89ab9" ] || [ "$H" = "c9400a3b5cce92677e6958bf5fc4cf7e82262ab5" ] || ruko "updater.gd kisi ne badli hai"
mv updater.new updater.gd
echo "LAG GAYA"
