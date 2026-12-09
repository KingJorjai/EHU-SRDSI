#!/bin/sh
# Captura: acceso desde cliente1 al frontend.
NODO=/tmp/proxy-lab/scripts/nodo.sh
clear
echo '### cliente1: curl -sv http://frontend.srdsi.lab/'
echo
"$NODO" cliente1 curl -sv -k -L http://frontend.srdsi.lab/ 2>&1 | sed -n '1,40p'
sleep 30
