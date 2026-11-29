#!/usr/bin/env bash
# Recoge evidencias de administración: reglas, fw-list y journal.
set -euo pipefail
cd "$(dirname "$0")"

VM1=SRDSI
VM2=user1@192.168.56.111
KEY='azmRu/iYFPGFFU0zaJJWx+rPsV1qcH6sXblVwrHLgT8='
HMAC='mnousYvDpEjPYKGbwgVOTUsW/cogxGf+021r9+0cbh2dP6KgG0AKpJ8FqeAEM8ddaQdfx/WwCUyUztIiaRQhxA=='

ssh1() { ssh -o BatchMode=yes "$VM1" "$@" 2>/dev/null; }
ssh2() { ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$VM2" "$@" 2>/dev/null; }

{
    echo "### Reglas base"
    ssh1 'echo user1 | sudo -S iptables -S INPUT; echo "---"; echo user1 | sudo -S iptables -S PROTECTED; echo "---"; echo user1 | sudo -S iptables -S FWKNOP_INPUT'

    echo
    echo "### SPA correcta: regla temporal"
    ssh2 "fwknop -A tcp/8080 -a 192.168.56.111 -D 192.168.56.110 --use-hmac --key-base64-rijndael '$KEY' --key-base64-hmac '$HMAC'"
    sleep 1
    ssh1 'echo user1 | sudo -S iptables -S FWKNOP_INPUT; echo "--- fw-list ---"; echo user1 | sudo -S fwknopd --fw-list | grep -E "Chain FWKNOP_INPUT|ACCEPT"'

    echo
    echo "### Timeout: regla eliminada"
    sleep 12
    ssh1 'echo user1 | sudo -S iptables -S FWKNOP_INPUT'

    echo
    echo "### HMAC incorrecta"
    ssh2 "fwknop -A tcp/8080 -a 192.168.56.111 -D 192.168.56.110 --use-hmac --key-base64-rijndael '$KEY' --key-base64-hmac 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=='"
    sleep 1
    ssh1 'echo user1 | sudo -S journalctl -u fwknop-server -n 20 --no-pager | grep -i "hmac" | tail -2'

    echo
    echo "### Replay"
    ssh2 "fwknop -A tcp/8080 -a 192.168.56.111 -D 192.168.56.110 --use-hmac --key-base64-rijndael '$KEY' --key-base64-hmac '$HMAC' -B /tmp/spa_ev.pkt"
    ssh2 'python3 -c "import socket; d=open(\"/tmp/spa_ev.pkt\",\"rb\").read().strip(); s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM); s.sendto(d,(\"192.168.56.110\",62201))"'
    sleep 1
    ssh1 'echo user1 | sudo -S journalctl -u fwknop-server -n 20 --no-pager | grep -i "replay" | tail -2'
} > resultados/evidencias.txt

echo "Evidencias en resultados/evidencias.txt"
