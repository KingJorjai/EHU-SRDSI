#!/bin/sh
# Captura: lynx en cliente1 contra el frontend.
printf '\033]0;cliente1: lynx http://frontend.srdsi.lab/\007'
clear
echo '### cliente1: lynx -dump http://frontend.srdsi.lab/'
echo
/tmp/proxy-lab/scripts/nodo.sh cliente1 lynx -dump http://frontend.srdsi.lab/
sleep 60
