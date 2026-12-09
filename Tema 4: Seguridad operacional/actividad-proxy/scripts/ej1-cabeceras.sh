#!/bin/sh
# Captura el trafico proxy -> backend y lo deja en /tmp/ej1-<modo>.pcap.
# Uso: ej1-cabeceras.sh [on|off]
set -eu
MODE=${1:-off}
DIR=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
NODO="$DIR/scripts/nodo.sh"
python3 "$DIR/scripts/capturar-gns3.py" proxy-web-apache proxyweb DMZ \
    "/tmp/ej1-$MODE.pcap" -- "$NODO" cliente1 curl -sS -k -L -o /dev/null \
    http://frontend.srdsi.lab/
echo "ProxyPreserveHost: $MODE"
