#!/bin/sh
# Captura: cabeceras X-Forwarded-* vistas en el backend.
NODO=/tmp/proxy-lab/scripts/nodo.sh
clear
echo '### s_backend-1: cabeceras de la peticion reenviada por el proxy'
echo
"$NODO" s_backend-1 tshark -r /tmp/ej1.pcap -Y http.request -T fields \
    -e http.host -e http.x_forwarded_for \
    -e http.x_forwarded_host -e http.x_forwarded_server \
    -E header=y -E separator=' | '
sleep 30
