#!/bin/sh
# Arranca un servidor X en :99 si no hay ninguno (la VM no trae Xvfb).
# Ejecutar en la VM: los guiones de captura usan DISPLAY=:99.
set -eu
if xset -display :99 q >/dev/null 2>&1; then
    echo "X :99 ya disponible"
    exit 0
fi
if command -v Xvfb >/dev/null 2>&1; then
    Xvfb :99 -screen 0 1280x800x24 -nolisten tcp >/tmp/xvfb-proxy.log 2>&1 &
else
    sudo sh -c 'nohup Xorg :99 -noreset >/tmp/xorg99.log 2>&1 &'
fi
for i in $(seq 1 20); do
    xset -display :99 q >/dev/null 2>&1 && { echo "X :99 listo"; exit 0; }
    sleep 0.5
done
echo "No se pudo arrancar X en :99" >&2
exit 1
