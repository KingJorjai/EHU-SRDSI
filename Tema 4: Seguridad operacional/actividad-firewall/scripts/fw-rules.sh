#!/bin/sh
# Cortafuegos de tres patas: LAN (eth1), DMZ (eth2) e INTERNET (eth0).
# Actividad de firewall con iptables. Probado en la VM SRDSI-Debian11-GNS3.
#
# Política: denegar por defecto; solo se permite lo indicado en cada ejercicio.

# ------------------------------------------------------------------ variables
LO_IFACE=lo
LAN_IFACE=eth1
DMZ_IFACE=eth2
INTERNET_IFACE=eth0

LO_IFACE_IP=127.0.0.1
FW_IFACE_IP=127.0.1.1
LAN_IFACE_IP=192.168.1.1
DMZ_IFACE_IP=10.10.10.1
INTERNET_IFACE_IP=203.0.113.10

LAN_IP=192.168.1.0/24
DMZ_IP=10.10.10.0/24
ANY_IP=0.0.0.0/0

LAN_WEB_IP=192.168.1.10
DMZ_WEB_IP=10.10.10.30

IPTABLES=/sbin/iptables

# ------------------------------------------------------------------ FILTER
# Vaciar reglas y contadores
$IPTABLES -F
$IPTABLES -X
$IPTABLES -Z

# 2) Política por defecto: denegar
$IPTABLES -P INPUT DROP
$IPTABLES -P OUTPUT DROP
$IPTABLES -P FORWARD DROP

# Tráfico local del propio firewall
$IPTABLES -A INPUT  -p ALL -i $LO_IFACE -s $LO_IFACE_IP        -j ACCEPT
$IPTABLES -A INPUT  -p ALL -i $LO_IFACE -s $FW_IFACE_IP        -j ACCEPT
$IPTABLES -A INPUT  -p ALL -i $LO_IFACE -s $LAN_IFACE_IP       -j ACCEPT
$IPTABLES -A INPUT  -p ALL -i $LO_IFACE -s $DMZ_IFACE_IP       -j ACCEPT
$IPTABLES -A INPUT  -p ALL -i $LO_IFACE -s $INTERNET_IFACE_IP  -j ACCEPT
$IPTABLES -A OUTPUT -p ALL -s $LO_IFACE_IP        -j ACCEPT
$IPTABLES -A OUTPUT -p ALL -s $FW_IFACE_IP        -j ACCEPT
$IPTABLES -A OUTPUT -p ALL -s $LAN_IFACE_IP       -j ACCEPT
$IPTABLES -A OUTPUT -p ALL -s $DMZ_IFACE_IP       -j ACCEPT
$IPTABLES -A OUTPUT -p ALL -s $INTERNET_IFACE_IP  -j ACCEPT

# 3) Ping al propio firewall desde la LAN y desde la DMZ
$IPTABLES -A INPUT -i $LAN_IFACE -s $LAN_IP \
          -p icmp -m icmp --icmp-type echo-request \
          -m state --state NEW,ESTABLISHED,RELATED -j ACCEPT
$IPTABLES -A OUTPUT -o $LAN_IFACE -d $LAN_IP \
          -p icmp -m icmp --icmp-type echo-reply \
          -m state --state RELATED,ESTABLISHED -j ACCEPT
$IPTABLES -A INPUT -i $DMZ_IFACE -s $DMZ_IP \
          -p icmp -m icmp --icmp-type echo-request \
          -m state --state NEW,ESTABLISHED,RELATED -j ACCEPT
$IPTABLES -A OUTPUT -o $DMZ_IFACE -d $DMZ_IP \
          -p icmp -m icmp --icmp-type echo-reply \
          -m state --state RELATED,ESTABLISHED -j ACCEPT

# 3c) Ping de la LAN a la DMZ (cadena FORWARD)
$IPTABLES -A FORWARD -i $LAN_IFACE -s $LAN_IP -o $DMZ_IFACE -d $DMZ_IP \
          -p icmp --icmp-type echo-request -j ACCEPT
$IPTABLES -A FORWARD -i $DMZ_IFACE -s $DMZ_IP -o $LAN_IFACE -d $LAN_IP \
          -p icmp --icmp-type echo-reply -j ACCEPT

# 4) Web de la LAN al servidor de la DMZ
$IPTABLES -A FORWARD -i $LAN_IFACE -s $LAN_IP -o $DMZ_IFACE -d $DMZ_WEB_IP \
          -p tcp -m multiport --dport 80,443 -j ACCEPT
$IPTABLES -A FORWARD -i $DMZ_IFACE -s $DMZ_WEB_IP -o $LAN_IFACE -d $LAN_IP \
          -p tcp -m multiport --sport 80,443 -j ACCEPT

# 7c) Filtrado del servicio web publicado en la DMZ
$IPTABLES -A FORWARD -i $INTERNET_IFACE -o $DMZ_IFACE -d $DMZ_WEB_IP \
          -p tcp -m multiport --dport 80,443 -j ACCEPT
$IPTABLES -A FORWARD -i $DMZ_IFACE -o $INTERNET_IFACE -s $DMZ_WEB_IP \
          -p tcp -m multiport --sport 80,443 -j ACCEPT

# 6a) LAN -> Internet: solo ping y web
$IPTABLES -A FORWARD -i $LAN_IFACE -s $LAN_IP -o $INTERNET_IFACE \
          -p icmp --icmp-type echo-request -j ACCEPT
$IPTABLES -A FORWARD -i $INTERNET_IFACE -d $LAN_IP -o $LAN_IFACE \
          -p icmp --icmp-type echo-reply -j ACCEPT
$IPTABLES -A FORWARD -i $LAN_IFACE -s $LAN_IP -o $INTERNET_IFACE \
          -p tcp -m multiport --dport 80,443 -j ACCEPT
$IPTABLES -A FORWARD -i $INTERNET_IFACE -d $LAN_IP -o $LAN_IFACE \
          -p tcp -m multiport --sport 80,443 -j ACCEPT

# 9) Registro de accesos no permitidos
$IPTABLES -A INPUT -m limit --limit 10/min --limit-burst 20 \
          -m comment --comment "Registro INPUT no permitido" \
          -j LOG --log-prefix "INPUT DROPPED: "
$IPTABLES -A OUTPUT -m limit --limit 10/min --limit-burst 20 \
          -m comment --comment "Registro OUTPUT no permitido" \
          -j LOG --log-prefix "OUTPUT DROPPED: "
$IPTABLES -A FORWARD -m limit --limit 10/min --limit-burst 20 \
          -m comment --comment "Registro FORWARD no permitido" \
          -j LOG --log-prefix "FORWARD DROPPED: "

# 10) Paquetes inválidos y direcciones privadas por la interfaz de Internet.
# Van detrás del LOG para que sus descartes también queden registrados.
$IPTABLES -A FORWARD -m conntrack --ctstate INVALID -j DROP
$IPTABLES -A FORWARD -i $INTERNET_IFACE -s $LAN_IP  -j DROP
$IPTABLES -A FORWARD -i $INTERNET_IFACE -s $DMZ_IP  -j DROP
$IPTABLES -A FORWARD -i $LAN_IFACE -s $DMZ_IP       -j DROP
$IPTABLES -A FORWARD -i $DMZ_IFACE -s $LAN_IP       -j DROP

# ------------------------------------------------------------------ NAT
$IPTABLES -t nat -F
$IPTABLES -t nat -X
$IPTABLES -t nat -Z

# 6b) Ocultar la LAN en Internet
$IPTABLES -t nat -A POSTROUTING -s $LAN_IP -o $INTERNET_IFACE \
          -j SNAT --to-source $INTERNET_IFACE_IP

# 5) Ocultar la LAN en la DMZ
$IPTABLES -t nat -A POSTROUTING -s $LAN_IP -o $DMZ_IFACE \
          -j SNAT --to-source $DMZ_IFACE_IP

# 7) Publicar el servidor web de la DMZ en 203.0.113.10:80/443
$IPTABLES -t nat -A PREROUTING -i $INTERNET_IFACE \
          -d $INTERNET_IFACE_IP -p tcp --dport 80 --sport 1024:65535 \
          -j DNAT --to-destination $DMZ_WEB_IP:80
$IPTABLES -t nat -A PREROUTING -i $INTERNET_IFACE \
          -d $INTERNET_IFACE_IP -p tcp --dport 443 --sport 1024:65535 \
          -j DNAT --to-destination $DMZ_WEB_IP:443

# 8) Impedir el acceso desde Internet a direcciones privadas
$IPTABLES -t nat -A PREROUTING -i $INTERNET_IFACE -d $DMZ_IP \
          -j DNAT --to $LO_IFACE_IP
$IPTABLES -t nat -A PREROUTING -i $INTERNET_IFACE -d $LAN_IP \
          -j DNAT --to $LO_IFACE_IP

# Reglas auxiliares de validación (fichero fw-ejerc7.txt)
$IPTABLES -t nat -A PREROUTING -i $LO_IFACE -s $LO_IFACE_IP        -j ACCEPT
$IPTABLES -t nat -A PREROUTING -i $LO_IFACE -s $FW_IFACE_IP        -j ACCEPT
$IPTABLES -t nat -A PREROUTING -i $LO_IFACE -s $LAN_IFACE_IP       -j ACCEPT
$IPTABLES -t nat -A PREROUTING -i $LO_IFACE -s $DMZ_IFACE_IP       -j ACCEPT
$IPTABLES -t nat -A PREROUTING -i $LO_IFACE -s $INTERNET_IFACE_IP  -j ACCEPT
$IPTABLES -t nat -A POSTROUTING -s $LO_IFACE_IP        -j ACCEPT
$IPTABLES -t nat -A POSTROUTING -s $FW_IFACE_IP        -j ACCEPT
$IPTABLES -t nat -A POSTROUTING -s $LAN_IFACE_IP       -j ACCEPT
$IPTABLES -t nat -A POSTROUTING -s $DMZ_IFACE_IP       -j ACCEPT
$IPTABLES -t nat -A POSTROUTING -s $INTERNET_IFACE_IP  -j ACCEPT
$IPTABLES -t nat -A PREROUTING -i $LAN_IFACE -s $LAN_IP  -j ACCEPT
$IPTABLES -t nat -A PREROUTING -i $DMZ_IFACE -s $DMZ_IP  -j ACCEPT
$IPTABLES -t nat -A POSTROUTING -o $LAN_IFACE -d $LAN_IP -j ACCEPT
$IPTABLES -t nat -A POSTROUTING -o $DMZ_IFACE -d $DMZ_IP -j ACCEPT
