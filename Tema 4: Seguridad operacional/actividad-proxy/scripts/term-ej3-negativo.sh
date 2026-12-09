#!/bin/sh
# Captura: el puerto 8080 no es accesible desde los clientes.
printf "\033]0;cliente1: 8080 bloqueado\007"
NODO=/tmp/proxy-lab/scripts/nodo.sh
clear
echo '### cliente1: acceso directo al 8080 (debe fallar)'
if "$NODO" cliente1 curl -sS -m 4 -o /dev/null -w '%{http_code}\n' \
        http://www.srdsi.lab:8080/ 2>/dev/null; then
    echo 'ALCANZABLE (revisar el firewall)'
else
    echo 'BLOQUEADO por el firewall'
fi
sleep 30
