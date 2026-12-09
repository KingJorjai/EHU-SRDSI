#!/bin/sh
# Captura: acceso seguro desde cliente1 con la CA del laboratorio.
printf '\033]0;cliente1: HTTPS con la CA del laboratorio\007'
clear
echo '### cliente1: lynx https (sin CA del sistema)'
/tmp/proxy-lab/scripts/nodo.sh cliente1 lynx -dump https://frontend.srdsi.lab/ 2>&1 | tail -3
echo
echo '### cliente1: curl -sv --cacert /tmp/ca.crt https://frontend.srdsi.lab/'
/tmp/proxy-lab/scripts/nodo.sh cliente1 curl -sv --cacert /tmp/ca.crt https://frontend.srdsi.lab/ 2>&1 \
  | grep -E "SSL connection|subject:|issuer:|HTTP/1.1|BACKEND"
sleep 60
