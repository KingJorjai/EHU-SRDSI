#!/bin/sh
# Uso: capturar.sh <png-local> <script-de-terminal-local>
# Copia el arnés y el guion a la VM, ejecuta la captura en segundo plano
# (lxterminal necesita desacoplarse de la sesión SSH) y trae el PNG.
set -eu
PNG=$1; TERM=$2
DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
TMP=/tmp/proxy-capturas
BASE=$(basename "$PNG")
ssh -o BatchMode=yes SRDSI "mkdir -p $TMP && rm -f /tmp/$BASE"
scp -q "$DIR/screenshot-terminal.sh" "$TERM" "SRDSI:$TMP/"
ssh -o BatchMode=yes SRDSI \
    "nohup bash $TMP/screenshot-terminal.sh /tmp/$BASE $TMP/$(basename "$TERM") >/tmp/captura-$BASE.log 2>&1 &"
rm -f "/tmp/$BASE.remote"
i=0
while [ "$i" -lt 40 ]; do
    if scp -q "SRDSI:/tmp/$BASE" "/tmp/$BASE.remote" 2>/dev/null; then
        break
    fi
    sleep 1
    i=$((i + 1))
done
cp "/tmp/$BASE.remote" "$PNG"
rm -f "/tmp/$BASE.remote"
