#!/bin/sh
# Captura las cabeceras que el proxy envía al backend.
# Uso: ej1-cabeceras.sh [on|off]
set -eu
MODE=${1:-off}
DIR=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
NODO="$DIR/scripts/nodo.sh"

"$NODO" s_backend-1 dumpcap -i eth0 -f "tcp port 80" -a duration:8 -w - > /tmp/ej1.pcap &
CAP=$!
sleep 2
"$NODO" cliente1 curl -sS -k -L -o /dev/null http://frontend.srdsi.lab/
wait "$CAP" || true

echo "ProxyPreserveHost: $MODE"
echo "Host, X-Forwarded-For, X-Forwarded-Host, X-Forwarded-Server"
tshark -r /tmp/ej1.pcap -Y http.request -T fields \
    -e http.host -e http.x_forwarded_for \
    -e http.x_forwarded_host -e http.x_forwarded_server
