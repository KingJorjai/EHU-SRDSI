#!/bin/sh
# Captura: backend caído y respuesta 503.
printf "\033]0;cliente1: backend caido\007"
NODO=/tmp/proxy-lab/scripts/nodo.sh
clear
echo '### s_backend-1: servicio web detenido'
"$NODO" s_backend-1 ss -ltn | grep :80 || echo 'puerto 80 cerrado'
echo
echo '### cliente1: peticiones mientras el backend esta caido'
/tmp/proxy-lab/scripts/ej2-reparto.sh 6
sleep 30
