#!/bin/sh
# Uso: capturar.sh <png-local> <script-de-terminal-local>
# Copia el arnés y el guion a la VM, captura con scrot y trae el PNG.
set -eu
PNG=$1; TERM=$2
DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
TMP=/tmp/proxy-capturas
ssh -o BatchMode=yes SRDSI "mkdir -p $TMP"
scp -q "$DIR/screenshot-terminal.sh" "$TERM" "SRDSI:$TMP/"
ssh -o BatchMode=yes SRDSI "bash $TMP/screenshot-terminal.sh /tmp/$(basename "$PNG") $TMP/$(basename "$TERM")"
scp -q "SRDSI:/tmp/$(basename "$PNG")" "$PNG"
