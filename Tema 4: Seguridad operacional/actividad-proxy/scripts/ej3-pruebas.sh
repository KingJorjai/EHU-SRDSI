#!/bin/sh
# Comprueba el sitio origen, el enmascarado y el acceso directo al 8080.
# Uso: ej3-pruebas.sh
set -eu
DIR=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
NODO="$DIR/scripts/nodo.sh"

echo "== Origen directo (proxyweb -> www.srdsi.lab:8080) =="
"$NODO" proxyweb curl -sS -D - http://www.srdsi.lab:8080/ | head -20

echo
echo "== Acceso enmascarado (cliente1 -> servicio.srdsi.lab) =="
"$NODO" cliente1 curl -sS -D - http://servicio.srdsi.lab/ | head -20

echo
echo "== Directo al 8080 desde cliente1 (debe fallar) =="
if "$NODO" cliente1 curl -sS -m 4 -o /dev/null -w '%{http_code}\n' \
        http://www.srdsi.lab:8080/ 2>/dev/null; then
    echo "ALCANZABLE (revisar el firewall)"
else
    echo "BLOQUEADO"
fi
