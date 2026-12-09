#!/usr/bin/env bash
# Captura Wireshark en un display virtual dentro de la VM.
# Uso: screenshot-wireshark.sh <png_salida> <pcap> [filtro]
set -u
OUT="$1"; PCAP="$2"; FILTER="${3:-http.request}"
export DISPLAY=:99

pkill -x wireshark 2>/dev/null
pkill -x openbox 2>/dev/null
sleep 1
rm -f /tmp/.X99-lock

if ! xset -display :99 q >/dev/null 2>&1; then
    echo "Falta un servidor X en :99" >&2
    exit 1
fi

cat > /tmp/openbox-proxy.xml <<'OBRC'
<openbox_config xmlns="http://openbox.org/3.4/rc">
  <applications>
    <application class="*"><maximized>yes</maximized></application>
  </applications>
</openbox_config>
OBRC

openbox --config-file /tmp/openbox-proxy.xml >/tmp/openbox-proxy.log 2>&1 &
sleep 1

wireshark -r "$PCAP" -Y "$FILTER" >/tmp/wireshark-proxy.log 2>&1 &
sleep 14
WID=$(xdotool search --name "$(basename "$PCAP")" 2>/dev/null | head -1)
if [ -n "$WID" ]; then
    xdotool key --window "$WID" --clearmodifiers ctrl+e 2>/dev/null || true
fi
sleep 3
scrot "$OUT"
rc=$?
sleep 1
pkill -x wireshark 2>/dev/null
pkill -x openbox 2>/dev/null
exit $rc
