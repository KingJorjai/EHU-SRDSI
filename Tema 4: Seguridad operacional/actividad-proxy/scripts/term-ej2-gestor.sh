#!/bin/sh
# Captura: gestor de balanceo visto con lynx.
printf "\033]0;cliente1: gestor de balanceo\007"
NODO=/tmp/proxy-lab/scripts/nodo.sh
clear
echo '### cliente1: lynx -dump http://balanceo.srdsi.lab/gestor-balanceo'
echo
"$NODO" cliente1 lynx -dump http://balanceo.srdsi.lab/gestor-balanceo 2>&1 | sed -n '1,40p'
sleep 30
