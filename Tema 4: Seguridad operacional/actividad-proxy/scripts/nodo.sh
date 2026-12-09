#!/bin/sh
# Ejecuta un comando en el nodo de GNS3 cuyo hostname se indica.
# Uso: ./nodo.sh PC_LAN ip addr
n=$1
shift
c=$(for x in $(docker ps -q); do
        [ "$(docker inspect -f '{{.Config.Hostname}}' "$x")" = "$n" ] && echo "$x"
    done)
[ -n "$c" ] || { echo "nodo $n no encontrado" >&2; exit 1; }
exec docker exec -i "$c" "$@"
