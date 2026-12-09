#!/bin/sh
# Captura: sitio origen en proxyweb:8080.
printf '\033]0;proxyweb: www.srdsi.lab:8080\007'
clear
echo '### proxyweb: lynx -dump http://www.srdsi.lab:8080/'
echo
/tmp/proxy-lab/scripts/nodo.sh proxyweb lynx -dump http://www.srdsi.lab:8080/
sleep 60
