#!/bin/sh
# Captura: reparto de carga entre los tres backends.
printf '\033]0;cliente1: reparto de carga\007'
clear
echo '### cliente1: 12 peticiones a balanceo.srdsi.lab'
/tmp/proxy-lab/scripts/ej2-reparto.sh 12 > /tmp/reparto.txt
echo
echo '### primeras respuestas'
head -6 /tmp/reparto.txt
echo
echo '### recuento'
awk -F'\t' '{print $2}' /tmp/reparto.txt | sort | uniq -c
sleep 60
