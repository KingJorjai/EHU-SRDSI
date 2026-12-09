#!/bin/sh
# Captura: cabeceras X-Forwarded-* vistas en el backend.
NODO=/tmp/proxy-lab/scripts/nodo.sh
clear
echo '### s_backend-1: cabeceras de la peticion reenviada por el proxy'
echo
"$NODO" s_backend-1 tshark -r /tmp/ej1-off.pcap -Y http.request -T fields \
    -e http.request.line 2>/dev/null | sed 's/\\r\\n/\n/g' | sed -n '1,16p'
sleep 30
