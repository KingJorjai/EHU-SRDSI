#!/bin/sh
# Captura: validación TLS con la CA del laboratorio.
NODO=/tmp/proxy-lab/scripts/nodo.sh
printf '\033]0;cliente1: TLS con la CA del laboratorio\007'
clear
echo '### cliente1: curl -sv --cacert /tmp/ca.crt https://frontend.srdsi.lab/'
echo
"$NODO" cliente1 curl -sv --cacert /tmp/ca.crt https://frontend.srdsi.lab/ 2>&1 \
    | grep -E "SSL connection|subject:|issuer:|start date|expire date|HTTP/1.1|BACKEND|<H1>"
sleep 60
