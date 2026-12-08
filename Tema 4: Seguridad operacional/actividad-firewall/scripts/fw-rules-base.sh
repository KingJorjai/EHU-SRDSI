#!/bin/sh
# FW con tres patas (DMZ, LAN, INTERNET)
#
#
# Configuración
# Interfaces
LO_IFACE=lo
LAN_IFACE=eth1
DMZ_IFACE=eth2
INTERNET_IFACE=eth0
#
# @IP interfaces
LO_IFACE_IP=127.0.0.1
FW_IFACE_IP=127.0.1.1
LAN_IFACE_IP=192.168.1.1
DMZ_IFACE_IP=10.10.10.1
INTERNET_IFACE_IP=203.0.113.10
#
# @IP redes
LAN_IP=192.168.1.0/24
DMZ_IP=10.10.10.0/24
ANY_IP=0.0.0.0/0
#
# Servicios
LAN_WEB_IP=192.168.1.10
DMZ_WEB_IP=10.10.10.30
#
# Comando
IPTABLES="/sbin/iptables"
#
######  Reglas iptables 
#
### FILTER
# Vaciar reglas
$IPTABLES -F
$IPTABLES -X
$IPTABLES -Z
#
# INSERTAR AQUÍ fw-ejerc2.txt
#
#
## INSERTAR AQUÍ reglas ejercicio 6a
#
#
### NAT
# Vaciar reglas
$IPTABLES -t nat -F
$IPTABLES -t nat -X
$IPTABLES -t nat -Z
#
# INSERTAR AQUÍ reglas auxiliares ejercicio 7a
#
# Reglas
#
# INSERTAR AQUÍ regla ejercicio 6b
#
# INSERTAR AQUÍ regla ejercicio 5
#
# INSERTAR AQUÍ fw-ejerc7.txt
#










