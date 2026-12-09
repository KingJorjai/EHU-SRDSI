#!/bin/sh
# Muestra las peticiones HTTP de un pcap con sus cabeceras completas.
# Uso: ver-cabeceras.sh <pcap>
set -eu
tshark -r "$1" -Y http.request -T fields -e http.request.line 2>/dev/null | python3 -c '
import sys
for i, line in enumerate(sys.stdin, 1):
    print(f"--- peticion {i} ---")
    for part in line.strip().split(","):
        p = part.replace("\\r\\n", "").strip()
        if p:
            print(p)
'
