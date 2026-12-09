#!/bin/sh
# Reparte peticiones entre los backends y muestra quién responde.
# Uso: ej2-reparto.sh [n]
set -eu
N=${1:-6}
DIR=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
NODO="$DIR/scripts/nodo.sh"

i=1
while [ "$i" -le "$N" ]; do
    name=$("$NODO" cliente1 curl -sS -m 5 http://balanceo.srdsi.lab/ 2>/dev/null \
        | grep -o 'BACKEND [A-Z]*' | head -1 || true)
    printf '%s\t%s\n' "$i" "${name:-SIN-RESPUESTA}"
    i=$((i + 1))
done
