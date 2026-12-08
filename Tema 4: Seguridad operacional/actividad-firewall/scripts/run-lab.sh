#!/bin/sh
# Aplica fw-rules.sh al nodo FW y recoge evidencias de la actividad.
# Debe ejecutarse en la VM, con el proyecto GNS3 srdsi-firewall abierto y
# todos los nodos arrancados. Uso: ./run-lab.sh [directorio-salida]
set -eu
DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
OUT=${1:-"$DIR/../resultados-nuevos"}
mkdir -p "$OUT"

echo "Aplicando $DIR/fw-rules.sh en FW..."
"$DIR/nodo.sh" FW sh -c 'cat > /tmp/fw-rules.sh' < "$DIR/fw-rules.sh"
"$DIR/nodo.sh" FW sh /tmp/fw-rules.sh

echo "Matriz de conectividad..."
"$DIR/matrix.sh" "script final" | tee "$OUT/matriz-final.txt"

echo "Guardando tablas y estado..."
"$DIR/nodo.sh" FW iptables-save > "$OUT/iptables-save.txt"
"$DIR/nodo.sh" FW cat /proc/net/nf_conntrack > "$OUT/conntrack.txt" 2>/dev/null || true

echo "Prueba de puerto no permitido (12345)..."
"$DIR/nodo.sh" PC_DMZ sh -c '(while true; do nc -l -p 12345 >/dev/null 2>&1; done) &'
sleep 1
if timeout 6 "$DIR/nodo.sh" PC_LAN nc -z -w 2 10.10.10.30 12345; then
    echo "FALLO: el puerto 12345 deberia estar bloqueado"
else
    echo "OK: puerto 12345 bloqueado en FORWARD"
fi
"$DIR/nodo.sh" PC_DMZ sh -c 'pkill nc 2>/dev/null || true'

if command -v tcpdump >/dev/null 2>&1; then
    echo "Capturas de ejemplo..."
    "$DIR/nodo.sh" PC_LAN wget -q -O /dev/null -T 4 http://10.10.10.30/
    "$DIR/nodo.sh" PC_LAN wget -q -O /dev/null -T 4 http://172.16.0.20/
    "$DIR/nodo.sh" PC_EXT wget -q -O /dev/null -T 4 http://203.0.113.10/
fi

echo "Evidencias en $OUT"
