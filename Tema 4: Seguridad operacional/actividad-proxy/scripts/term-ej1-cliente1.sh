#!/bin/sh
# Captura: acceso desde cliente1 al frontend.
NODO=/tmp/proxy-lab/scripts/nodo.sh
printf '\033]0;cliente1: acceso a frontend.srdsi.lab\007'
clear
echo '### cliente1: curl -s -D - -L -k http://frontend.srdsi.lab/'
echo
"$NODO" cliente1 curl -sS -D - -L -k http://frontend.srdsi.lab/
sleep 60
