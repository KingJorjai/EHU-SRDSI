#!/bin/sh
# Captura: nombre enmascarado desde cliente1.
printf '\033]0;cliente1: servicio.srdsi.lab\007'
clear
echo '### cliente1: lynx -dump http://servicio.srdsi.lab/'
echo
/tmp/proxy-lab/scripts/nodo.sh cliente1 lynx -dump http://servicio.srdsi.lab/
sleep 60
