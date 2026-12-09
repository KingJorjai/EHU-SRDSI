#!/bin/sh
# Uso: capturar-wireshark.sh <png-local> <pcap-local> [filtro]
# Abre el pcap en Wireshark sobre el display :99 de la VM y captura la pantalla.
set -eu
PNG=$1; PCAP=$2; FILTER=${3:-http.request}
DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
TMP=/tmp/proxy-capturas
BASE=$(basename "$PNG")
PBASE=$(basename "$PCAP")
ssh -o BatchMode=yes SRDSI "mkdir -p $TMP && rm -f /tmp/$BASE"
scp -q "$DIR/screenshot-wireshark.sh" "$PCAP" "SRDSI:$TMP/"
ssh -o BatchMode=yes SRDSI \
    "nohup bash $TMP/screenshot-wireshark.sh /tmp/$BASE $TMP/$PBASE '$FILTER' >/tmp/captura-$BASE.log 2>&1 &"
rm -f "/tmp/$BASE.remote"
i=0
while [ "$i" -lt 45 ]; do
    if scp -q "SRDSI:/tmp/$BASE" "/tmp/$BASE.remote" 2>/dev/null; then
        break
    fi
    sleep 1
    i=$((i + 1))
done
cp "/tmp/$BASE.remote" "$PNG"
rm -f "/tmp/$BASE.remote"
