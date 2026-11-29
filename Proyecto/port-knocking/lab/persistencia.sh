#!/usr/bin/env bash
# Instala las reglas base y el servicio HTTP como unidades systemd para
# que el laboratorio sobreviva a un reinicio. Ejecutar con sudo.
set -euo pipefail

LAB_DIR="$(cd "$(dirname "$0")" && pwd)"

install -m 755 "$LAB_DIR/firewall-base.sh" /usr/local/sbin/portknocking-firewall.sh
install -m 644 "$LAB_DIR/portknocking-firewall.service" /etc/systemd/system/
install -m 644 "$LAB_DIR/portknocking-http.service" /etc/systemd/system/

pkill -f "http.server 8080" 2>/dev/null || true
systemctl daemon-reload
systemctl enable --now portknocking-firewall.service
systemctl enable --now portknocking-http.service
systemctl restart knockd fwknop-server
sleep 1

echo "=== unidades ==="
systemctl is-enabled portknocking-firewall portknocking-http knockd fwknop-server
systemctl is-active portknocking-firewall portknocking-http knockd fwknop-server
echo "=== iptables ==="
iptables -S INPUT
iptables -S PROTECTED
echo "=== http ==="
ss -ltnp | grep ":8080 " || true
