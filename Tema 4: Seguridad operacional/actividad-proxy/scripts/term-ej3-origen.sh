#!/bin/sh
# Captura: sitio origen frente al nombre enmascarado.
printf "\033]0;origen y nombre enmascarado\007"
NODO=/tmp/proxy-lab/scripts/nodo.sh
clear
echo '### proxyweb: origen directo http://www.srdsi.lab:8080/'
"$NODO" proxyweb curl -sS http://www.srdsi.lab:8080/
echo
echo '### cliente1: nombre enmascarado http://servicio.srdsi.lab/'
"$NODO" cliente1 curl -sS http://servicio.srdsi.lab/
sleep 30
