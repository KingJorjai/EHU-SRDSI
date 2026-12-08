#!/bin/sh
# Matriz de conectividad de la actividad de firewall.
# Uso: ./matrix.sh "etiqueta de la etapa"
# Requiere el proyecto GNS3 srdsi-firewall arrancado.
DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)

T() { d=$1; n=$2; shift 2; if timeout 8 "$DIR/nodo.sh" "$n" "$@" >/dev/null 2>&1; then echo "OK    $d"; else echo "FALLO $d"; fi; }
W() { d=$1; n=$2; u=$3; if timeout 8 "$DIR/nodo.sh" "$n" wget -q -O /dev/null -T 3 "$u" >/dev/null 2>&1; then echo "OK    $d"; else echo "FALLO $d"; fi; }
P() { d=$1; n=$2; ip=$3; if timeout 8 "$DIR/nodo.sh" "$n" ping -c 1 -W 1 "$ip" >/dev/null 2>&1; then echo "OK    $d"; else echo "FALLO $d"; fi; }
N() { d=$1; n=$2; ip=$3; port=$4; if timeout 8 "$DIR/nodo.sh" "$n" nc -z -w 2 "$ip" "$port" >/dev/null 2>&1; then echo "OK    $d"; else echo "FALLO $d"; fi; }

echo "== $1"
P "LAN -> FW (ping)" PC_LAN 192.168.1.1
P "DMZ -> FW (ping)" PC_DMZ 10.10.10.1
P "EXT -> FW (ping)" PC_EXT 203.0.113.10
P "LAN -> DMZ (ping)" PC_LAN 10.10.10.30
P "DMZ -> LAN (ping)" PC_DMZ 192.168.1.10
P "LAN -> EXT (ping)" PC_LAN 172.16.0.20
P "EXT -> LAN (ping)" PC_EXT 192.168.1.10
W "LAN -> DMZ (web)" PC_LAN http://10.10.10.30/
W "LAN -> EXT (web)" PC_LAN http://172.16.0.20/
W "EXT -> DMZ privada (web)" PC_EXT http://10.10.10.30/
W "EXT -> FW publica (web)" PC_EXT http://203.0.113.10/
N "LAN -> DMZ:22" PC_LAN 10.10.10.30 22
N "LAN -> EXT:22" PC_LAN 172.16.0.20 22
