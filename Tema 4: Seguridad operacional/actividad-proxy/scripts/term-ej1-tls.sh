#!/bin/sh
# Captura: validación TLS con la CA del laboratorio.
NODO=/tmp/proxy-lab/scripts/nodo.sh
clear
echo '### cliente1: curl -sv --cacert /tmp/ca.crt https://frontend.srdsi.lab/'
echo
"$NODO" cliente1 curl -sv --cacert /tmp/ca.crt https://frontend.srdsi.lab/ 2>&1 | sed -n '1,35p'
sleep 30
