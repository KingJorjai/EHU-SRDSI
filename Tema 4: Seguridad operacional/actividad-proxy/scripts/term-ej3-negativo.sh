#!/bin/sh
# Captura: el 8080 no es accesible desde cliente1.
printf '\033]0;cliente1: 8080 no accesible\007'
clear
echo '### cliente1: curl -m 5 http://www.srdsi.lab:8080/'
echo
/tmp/proxy-lab/scripts/nodo.sh cliente1 curl -sS -m 5 -o /dev/null -w 'HTTP %{http_code}\n' http://www.srdsi.lab:8080/ 2>&1 || true
echo
echo 'El firewall solo publica 80 y 443; el 8080 queda interno.'
sleep 60
