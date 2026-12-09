#!/bin/sh
# Captura: reparto de carga entre los tres backends.
clear
echo '### cliente1: reparto de 10 peticiones a balanceo.srdsi.lab'
echo
/tmp/proxy-lab/scripts/ej2-reparto.sh 10
echo
echo '### recuento'
/tmp/proxy-lab/scripts/ej2-reparto.sh 10 | awk -F'\t' '{print $2}' | sort | uniq -c
sleep 30
