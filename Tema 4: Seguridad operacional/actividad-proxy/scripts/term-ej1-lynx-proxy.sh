#!/bin/sh
# Captura: lynx en proxyweb contra el frontend.
printf '\033]0;proxyweb: lynx http://frontend.srdsi.lab/\007'
clear
echo '### proxyweb: lynx -dump http://frontend.srdsi.lab/'
echo
/tmp/proxy-lab/scripts/nodo.sh proxyweb lynx -dump http://frontend.srdsi.lab/
sleep 60
