#!/usr/bin/env bash
# Cierra (SIGTERM) los procesos cuyas ventanas matchean el token en class/initialClass.
# Uso: dock-close.sh <token>   (p.ej. google-chrome, whatsapp, dolphin)
# Match por substring case-insensitive: robusto para clases feas de modo --app
# (WhatsApp = "chrome-web.whatsapp.com__-Default" matchea con token "whatsapp").
tok="${1,,}"
[ -z "$tok" ] && exit 0
pids=$(hyprctl clients -j | python3 -c "
import json, sys
t = sys.argv[1]
pids = {w['pid'] for w in json.load(sys.stdin)
        if w.get('pid', 0) > 0
        and t in (str(w.get('class','')) + str(w.get('initialClass',''))).lower()}
print(*pids)
" "$tok")
[ -n "$pids" ] && kill $pids
