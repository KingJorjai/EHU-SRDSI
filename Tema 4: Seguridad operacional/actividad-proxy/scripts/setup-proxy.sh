#!/bin/sh
# Aplica la configuración de la actividad de proxy en los nodos de GNS3.
# Uso: setup-proxy.sh [ej1http|ej1tls|ej1|ej2|ej3|todo]
set -eu
DIR=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
NODO="$DIR/scripts/nodo.sh"
CFG="$DIR/configs"
MODE=${1:-todo}

add_lines() {
    node=$1; file=$2; frag=$3
    while IFS= read -r line; do
        [ -n "$line" ] || continue
        "$NODO" "$node" sh -c "grep -qxF '$line' '$file' || echo '$line' >> '$file'" < /dev/null
    done < "$frag"
}

install_site() {
    site=$1
    "$NODO" proxyweb sh -c "cat > /etc/apache2/sites-available/$site.conf" \
        < "$CFG/proxyweb/$site.conf"
}

install_frontend() {
    "$NODO" proxyweb sh -c "cat > /etc/apache2/sites-available/frontend.conf" \
        < "$CFG/proxyweb/$1"
}

case "$MODE" in
    ej1http) MODS="proxy proxy_http"; SITES="frontend"; FRONTEND="frontend-http.conf" ;;
    ej1tls|ej1)
             MODS="proxy proxy_http ssl socache_shmcb"; SITES="frontend"
             FRONTEND="frontend-tls.conf" ;;
    ej2)     MODS="proxy proxy_http proxy_balancer lbmethod_bybusyness lbmethod_bytraffic"
             SITES="balanceo" ;;
    ej3)     MODS="proxy proxy_http"; SITES="servicio sitio-8080" ;;
    todo)    MODS="proxy proxy_http proxy_balancer lbmethod_bybusyness lbmethod_bytraffic ssl socache_shmcb"
             SITES="frontend balanceo servicio sitio-8080"
             FRONTEND="frontend-tls.conf" ;;
    *)       echo "uso: $0 [ej1http|ej1tls|ej1|ej2|ej3|todo]" >&2; exit 2 ;;
esac

for site in $SITES; do
    [ "$site" = "frontend" ] && continue
    install_site "$site"
done
if [ -n "${FRONTEND:-}" ]; then
    install_frontend "$FRONTEND"
fi

if [ -n "$MODS" ]; then
    # shellcheck disable=SC2086
    "$NODO" proxyweb a2enmod -q $MODS
fi
for site in $SITES; do
    "$NODO" proxyweb a2ensite -q "$site"
done

# Los nombres propios del proxy (frontend, balanceo, www) se resuelven en su
# /etc/hosts; los clientes reciben los suyos al aplicar el ejercicio 3.
add_lines proxyweb /etc/hosts "$CFG/proxyweb/hosts.extra"

if [ "$MODE" = "ej3" ] || [ "$MODE" = "todo" ]; then
    add_lines proxyweb /etc/apache2/ports.conf "$CFG/proxyweb/ports.conf.extra"
    add_lines cliente1 /etc/hosts "$CFG/clientes/hosts.extra"
    add_lines cliente2 /etc/hosts "$CFG/clientes/hosts.extra"
    "$NODO" proxyweb sh -c 'mkdir -p /var/www/sitio-8080 && cat > /var/www/sitio-8080/index.html' <<'HTML'
<!DOCTYPE html>
<HTML>
<HEAD><TITLE>SERVICIO INTERNO 8080</TITLE></HEAD>
<BODY>
        <H1> ******** SITIO ORIGEN www.srdsi.lab:8080 ******** </H1>
</BODY>
</HTML>
HTML
fi

"$NODO" proxyweb apache2ctl configtest
"$NODO" proxyweb apache2ctl graceful
echo "OK: $MODE aplicado"
