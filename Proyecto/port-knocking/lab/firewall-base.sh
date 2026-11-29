#!/usr/bin/env bash
# Reglas base del laboratorio Port Knocking (idempotente).
set -euo pipefail
IPT=/usr/sbin/iptables

$IPT -N PROTECTED 2>/dev/null || true
$IPT -F PROTECTED
$IPT -A PROTECTED -j DROP
$IPT -C INPUT -p tcp --dport 8080 -j PROTECTED 2>/dev/null || \
    $IPT -I INPUT 1 -p tcp --dport 8080 -j PROTECTED
