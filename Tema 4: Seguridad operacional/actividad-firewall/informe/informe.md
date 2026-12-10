---
title: "Actividad: firewall con iptables (SRDSI)"
author:
  - Jorge Arévalo
  - Jon González
date: "Diciembre 2026"
lang: es
header-includes: |
  \name{Jorge Arévalo \\ Jon González}
  \mail{jarevalo004@ikasle.ehu.eus \\ jgonzalez363@ikasle.ehu.eus}
  \tel{}
  \usepackage{float}
  \floatplacement{figure}{H}
---

# 1. Introducción y objetivo

El objetivo de la actividad es comprender el funcionamiento de un **cortafuegos** en una red con una **DMZ**, estudiando las reglas de filtrado y de traducción de direcciones entre redes. Se trabaja con **Netfilter** mediante `iptables` sobre una máquina virtual Debian con **GNS3**, que ejecuta los nodos del escenario como contenedores Docker.

Tareas realizadas:

1. Poner en marcha el escenario sin reglas de filtrado.
2. Aplicar una política de denegación por defecto.
3. Permitir ICMP hacia el propio firewall y entre la LAN y la DMZ.
4. Permitir el acceso web de la LAN al servidor de la DMZ.
5. Ocultar las direcciones de la LAN mediante NAT.
6. Permitir la salida controlada de la LAN a Internet.
7. Publicar el servidor web de la DMZ mediante DNAT.
8. Impedir el acceso desde Internet a direcciones privadas.
9. Registrar los intentos de acceso no permitidos.
10. Añadir reglas opcionales de endurecimiento.

# 2. Entorno y topología

El escenario está formado por un **firewall de tres interfaces** (*triple-homed*) y tres redes:

| Nodo | Dirección | Función |
| --- | --- | --- |
| `FW` | `203.0.113.10` (eth0), `192.168.1.1` (eth1), `10.10.10.1` (eth2) | Cortafuegos y encaminador. |
| `PC_LAN` | `192.168.1.10/24` | Red local; servidor web de prueba. |
| `PC_DMZ` | `10.10.10.30/24` | Servidor web publicado en la DMZ. |
| `PC_EXT` | `172.16.0.20/16` | Host de Internet (simulado). |
| `ISP` | `172.16.0.1/16` y `89.54.0.12/24` | Encaminador del proveedor. |
| `INTERNET` | `89.54.0.1/24` y `203.0.113.1/24` | Encaminador de Internet. |

La red local se conecta al firewall por `eth1`; la DMZ, por `eth2`; e Internet, por `eth0`. La única dirección pública de la organización es la de `eth0` del firewall, `203.0.113.10`.

![Captura de la topología en GNS3](img/topologia-gns3.png){ width=100% }

## 2.1. Software

- VM `SRDSI-Debian11-GNS3` (Debian 11, kernel 5.10) importada en VirtualBox.
- GNS3 Server 2.2.27 y `ubridge`.
- Docker 20.10.11 con las imágenes `iptermlog:latest`, `iptermpluswebssh:latest` y `gns3/ipterm:latest`.
- `iptables` legacy y `tcpdump` en los nodos.

**Nota sobre el servicio web.** El enunciado menciona `lighttpd`, pero la imagen `iptermpluswebssh` arranca **Apache 2** (`apache2 -k start`) en los tres PC. Las pruebas se han hecho contra ese servidor. El nombre de grupo se añadió a `/var/www/html/index.html` en `PC_LAN`, `PC_DMZ` y `PC_EXT`.

## 2.2. Puesta en marcha

Dentro de la VM se cargó el proyecto y se arrancaron todos los nodos:

```bash
docker load < iptermlog.tar.gz
cd ~/GNS3/projects
tar xzf ~/Images-GNS3/srdsi-firewall.tar.gz
```

El servidor GNS3 se arrancó sin autenticación para automatizar las pruebas:

```bash
cp ~/.config/GNS3/2.2/gns3_server.conf /tmp/gns3.conf
sed -i 's/auth = True/auth = False/' /tmp/gns3.conf
~/.local/bin/gns3server --config /tmp/gns3.conf --daemon
```

El proyecto se abrió y se arrancaron los nodos con la API REST (`POST /v2/projects/{id}/open` y `POST .../nodes/{id}/start`). Los contenedores quedaron accesibles con `docker exec`. Para las capturas de pantalla se abrió el mismo proyecto en la **GUI de GNS3** dentro de la VM y se arrancaron los nodos con **Control -> Start all**.

# 3. Metodología

Las reglas se aplicaron de forma **acumulativa**, en diez etapas, volviendo a ejecutar el script completo en cada una. Para cada etapa se comprobó la misma matriz de conectividad:

- `ping` entre la LAN, la DMZ, el firewall y el host de Internet.
- Acceso web al servidor de la DMZ y al de Internet.
- Acceso a un puerto no permitido (SSH, puerto 22, y un listener temporal en el puerto 12345).
- Tablas `filter` y `nat`, contadores y tabla de conexiones (`/proc/net/nf_conntrack`).
- Capturas con `tcpdump` en los nodos y análisis con Wireshark/`tshark`.

La matriz se ejecutó desde la VM con `scripts/matrix.sh`; las capturas y salidas completas están en `resultados/` y `capturas/`.

# 4. Ejercicio 1: puesta en marcha sin control de accesos

El firewall tiene el encaminamiento IP activado (`ip_forward=1`) y no tiene reglas de filtrado ni de traducción. Las políticas de las cadenas son `ACCEPT`.

Resultados:

| Prueba | Resultado |
| --- | --- |
| LAN -> FW (`ping`) | OK |
| DMZ -> FW (`ping`) | OK |
| EXT -> FW (`ping`) | OK |
| LAN -> DMZ (`ping`) | OK |
| DMZ -> LAN (`ping`) | OK |
| LAN -> EXT (`ping`) | OK |
| EXT -> LAN (`ping`) | OK |
| LAN -> DMZ (web) | OK |
| LAN -> EXT (web) | OK |
| EXT -> DMZ por IP privada (web) | OK |
| EXT -> `203.0.113.10` (web) | FALLO |
| LAN -> DMZ:22 | FALLO |
| LAN -> EXT:22 | FALLO |

Todo el tráfico entre redes atraviesa el firewall sin restricciones. El acceso a `http://203.0.113.10` falla porque todavía **no hay DNAT** y el firewall no ejecuta un servidor web. Los puertos 22 fallan porque no hay servicio SSH, no por el filtrado.

Para comprobar el filtrado de puertos se levantó un listener temporal en `PC_DMZ`:

```bash
# En PC_DMZ
while true; do nc -l -p 12345 >/dev/null 2>&1; done &

# En PC_LAN
nc -z -w 2 10.10.10.30 12345     # OK sin reglas
```

# 5. Ejercicio 2: política de denegación por defecto

Se añadió `fw-ejerc2.txt` en la posición indicada. El bloque establece:

```bash
$IPTABLES -P INPUT DROP
$IPTABLES -P OUTPUT DROP
$IPTABLES -P FORWARD DROP
```

y permite únicamente el tráfico local del propio firewall (interfaz `lo` y direcciones propias).

## 5.1. Qué cambia

El firewall pasa de encaminar todo a **descartar todo** lo que no sea tráfico local. La matriz completa queda en `FALLO`:

- Los PC ya no pueden hacer `ping` al firewall ni entre ellos.
- La web de la LAN a la DMZ deja de funcionar.
- El firewall tampoco puede hacer `ping` a los PC: sus peticiones salen (la cadena `OUTPUT` permite las direcciones propias), pero las respuestas se descartan en `INPUT`.

Esta última observación es importante: una política `DROP` en `INPUT` no solo bloquea el acceso *hacia* el firewall, también rompe las respuestas de las conexiones que inicia él.

![Reglas de filtrado del firewall (cadena FORWARD)](../capturas/pantallazos/02-fw-filtrado-pdf.png){ width=100% }

# 6. Ejercicio 3: ICMP

Se añadió `fw-ejerc3.txt`. Contiene cuatro reglas:

1. `INPUT` desde `eth1` (LAN), `echo-request`, estados `NEW,ESTABLISHED,RELATED`.
2. `OUTPUT` hacia `eth1`, `echo-reply`, estados `RELATED,ESTABLISHED`.
3. `INPUT` desde `eth2` (DMZ), `echo-request`.
4. `OUTPUT` hacia `eth2`, `echo-reply`.

Las dos primeras permiten hacer `ping` al firewall desde la LAN; las otras dos, desde la DMZ. Las respuestas se permiten explícitamente porque la política de `OUTPUT` es `DROP`.

Resultados tras esta etapa:

| Prueba | Resultado |
| --- | --- |
| LAN -> FW (`ping`) | OK |
| DMZ -> FW (`ping`) | OK |
| EXT -> FW (`ping`) | FALLO |
| LAN -> DMZ (`ping`) | OK |
| DMZ -> LAN (`ping`) | FALLO |
| LAN -> EXT (`ping`) | FALLO |
| Resto de tráfico | FALLO |

## 6.1. Ping de la LAN a la DMZ

El tráfico LAN -> DMZ no pasa por `INPUT`/`OUTPUT`, sino por `FORWARD`. Por eso se añadieron dos reglas a esa cadena:

```bash
# 3c) ping LAN -> DMZ
$IPTABLES -A FORWARD -i $LAN_IFACE -s $LAN_IP -o $DMZ_IFACE -d $DMZ_IP \
          -p icmp --icmp-type echo-request -j ACCEPT
$IPTABLES -A FORWARD -i $DMZ_IFACE -s $DMZ_IP -o $LAN_IFACE -d $LAN_IP \
          -p icmp --icmp-type echo-reply -j ACCEPT
```

Con ellas el `ping` funciona. No hizo falta ninguna regla adicional para el `ping` básico: la petición y la respuesta están cubiertas. Otra cosa sería `traceroute`, que depende de mensajes ICMP de error (`time-exceeded`, `destination-unreachable`); si se quisiera permitir, habría que aceptar también esos tipos o usar `RELATED`.

# 7. Ejercicio 4: web de la LAN a la DMZ

Se añadió `fw-ejerc4.txt`, que permite el tráfico TCP 80 y 443 de la LAN al servidor web de la DMZ y las respuestas en sentido contrario:

```bash
$IPTABLES -A FORWARD -i $LAN_IFACE -s $LAN_IP -o $DMZ_IFACE -d $DMZ_WEB_IP \
          -p tcp -m multiport --dport 80,443 -j ACCEPT
$IPTABLES -A FORWARD -i $DMZ_IFACE -s $DMZ_WEB_IP -o $LAN_IFACE -d $LAN_IP \
          -p tcp -m multiport --sport 80,443 -j ACCEPT
```

Su finalidad es permitir únicamente el servicio web, no todo el tráfico entre la LAN y la DMZ. Resultado: `LAN -> DMZ (web)` pasa a `OK`; el resto de accesos sigue bloqueado.

# 8. Ejercicio 5: NAT entre la LAN y la DMZ

Antes de aplicar NAT, una captura en `PC_DMZ` muestra la dirección real de la LAN:

```text
IP 192.168.1.10.39178 > 10.10.10.30.80: Flags [S], ...
```

Se añadió la regla:

```bash
$IPTABLES -t nat -A POSTROUTING -s $LAN_IP -o $DMZ_IFACE \
          -j SNAT --to-source $DMZ_IFACE_IP
```

Tras aplicarla, la misma prueba muestra el origen `10.10.10.1`:

```text
IP 10.10.10.1.39200 > 10.10.10.30.80: Flags [S], ...
```

La tabla NAT confirma la regla y sus contadores:

```text
Chain POSTROUTING (policy ACCEPT)
 pkts bytes target     prot opt in     out     source               destination
    1    60 SNAT       all  --  *      eth2    192.168.1.0/24       0.0.0.0/0   to:10.10.10.1
```

La LAN sigue accediendo al servicio, pero el servidor de la DMZ ya no ve sus direcciones privadas.


# 9. Ejercicio 6: salida de la LAN a Internet

Se añadieron dos bloques:

- **Filtrado (6a)**: solo `ping` y TCP 80/443 desde la LAN hacia Internet, con sus respuestas.
- **NAT (6b)**: `SNAT` de la LAN hacia la interfaz de Internet.

```bash
# 6a
$IPTABLES -A FORWARD -i $LAN_IFACE -s $LAN_IP -o $INTERNET_IFACE \
          -p icmp --icmp-type echo-request -j ACCEPT
$IPTABLES -A FORWARD -i $INTERNET_IFACE -d $LAN_IP -o $LAN_IFACE \
          -p icmp --icmp-type echo-reply -j ACCEPT
$IPTABLES -A FORWARD -i $LAN_IFACE -s $LAN_IP -o $INTERNET_IFACE \
          -p tcp -m multiport --dport 80,443 -j ACCEPT
$IPTABLES -A FORWARD -i $INTERNET_IFACE -d $LAN_IP -o $LAN_IFACE \
          -p tcp -m multiport --sport 80,443 -j ACCEPT

# 6b
$IPTABLES -t nat -A POSTROUTING -s $LAN_IP -o $INTERNET_IFACE \
          -j SNAT --to-source $INTERNET_IFACE_IP
```

Resultados:

| Prueba | Resultado |
| --- | --- |
| LAN -> EXT (`ping`) | OK |
| LAN -> EXT (web) | OK |
| LAN -> EXT:22 | FALLO |
| EXT -> LAN (`ping`) | FALLO |
| EXT -> LAN (web) | FALLO |

La captura en `PC_EXT` muestra que el origen ya es la dirección pública del firewall:

```text
IP 203.0.113.10.55452 > 172.16.0.20.80: Flags [S], ...
```

La LAN tiene salida limitada a web y `ping`; no puede abrir SSH hacia Internet y desde Internet no se puede iniciar tráfico hacia la LAN. La tabla de conexiones muestra la traducción:

```text
src=192.168.1.10 dst=172.16.0.20 sport=55732 dport=80
src=172.16.0.20 dst=203.0.113.10 sport=80 dport=55732
```

# 10. Ejercicio 7: publicación del servidor web de la DMZ

Se añadieron las reglas de `fw-ejerc7.txt`: DNAT de `203.0.113.10:80` y `:443` hacia `10.10.10.30` y las reglas auxiliares de validación de NAT.

## 10.1. Solo DNAT no es suficiente

Con las reglas de traducción pero **sin** las reglas de filtrado, el acceso sigue fallando. El contador de la regla DNAT aumenta (los paquetes llegan y se traducen), pero la cadena `FORWARD` tiene política `DROP`:

```text
DNAT tcp -- eth0 * 0.0.0.0/0 203.0.113.10 tcp dpt:80 to:10.10.10.30:80
   10   600 DNAT ...
```

Resultado: `EXT -> 203.0.113.10` = `FALLO`.

## 10.2. Añadir el filtrado

Se añadieron las reglas 7c:

```bash
$IPTABLES -A FORWARD -i $INTERNET_IFACE -o $DMZ_IFACE -d $DMZ_WEB_IP \
          -p tcp -m multiport --dport 80,443 -j ACCEPT
$IPTABLES -A FORWARD -i $DMZ_IFACE -o $INTERNET_IFACE -s $DMZ_WEB_IP \
          -p tcp -m multiport --sport 80,443 -j ACCEPT
```

Ahora `EXT -> 203.0.113.10` = `OK`. La captura en `PC_DMZ` muestra la traducción:

```text
IP 172.16.0.20.35326 > 10.10.10.30.80: Flags [S], ...
IP 10.10.10.30.80 > 172.16.0.20.35326: Flags [S.], ...
```

El cliente de Internet se conecta a la dirección pública y el servidor recibe la conexión en su dirección privada. En esta etapa el acceso directo a `http://10.10.10.30` desde Internet **también funciona**, porque el filtrado 7c solo mira la dirección de destino y no distingue cómo se llegó a ella. Eso motiva el ejercicio 8.

![Flujo HTTP completo en Wireshark](../capturas/pantallazos/08-wireshark-http.png){ width=90% }

# 11. Ejercicio 8: bloquear el acceso directo a la IP privada

Se añadieron las reglas de `fw-ejerc8.txt`:

```bash
$IPTABLES -t nat -A PREROUTING -i $INTERNET_IFACE -d $DMZ_IP -j DNAT --to $LO_IFACE_IP
$IPTABLES -t nat -A PREROUTING -i $INTERNET_IFACE -d $LAN_IP -j DNAT --to $LO_IFACE_IP
```

Cualquier paquete que llegue por Internet con destino a una dirección privada de la DMZ o de la LAN se redirige a `127.0.0.1`, donde no hay servicio. Resultados:

| Prueba | Resultado |
| --- | --- |
| EXT -> `203.0.113.10` (web pública) | OK |
| EXT -> `10.10.10.30` (IP privada) | FALLO |
| LAN -> DMZ (web) | OK |

El acceso público sigue funcionando porque el DNAT de la regla 7 se aplica antes y es una regla terminante: el paquete deja de tener como destino `203.0.113.10`. El acceso directo a la IP privada sí coincide con la regla 8 y se desvía. La LAN no se ve afectada porque la regla solo se aplica a la interfaz `eth0` (Internet).

En la vista ASCII de Wireshark (Figura 3) las vocales acentuadas aparecen como puntos; el nombre completo se ve en `../capturas/pantallazos/04-pruebas-web.png`.


# 12. Ejercicio 9: registro de accesos no permitidos

Se sustituyeron los `LOG` simples por reglas con comentario y límite de tasa:

```bash
$IPTABLES -A INPUT -m limit --limit 10/min --limit-burst 20 \
          -m comment --comment "Registro INPUT no permitido" \
          -j LOG --log-prefix "INPUT DROPPED: "
$IPTABLES -A FORWARD -m limit --limit 10/min --limit-burst 20 \
          -m comment --comment "Registro FORWARD no permitido" \
          -j LOG --log-prefix "FORWARD DROPPED: "
```

En la VM se habilitó el registro entre *network namespaces*:

```bash
sudo sysctl -w net.netfilter.nf_log_all_netns=1
```

Se generaron accesos bloqueados: `LAN -> EXT:22` y `EXT -> FW` (`ping`). Los contadores de las reglas `LOG` aumentaron y tanto `/var/log/messages` como el anillo del kernel (`dmesg`) del firewall recogieron las entradas:

```text
FORWARD DROPPED: IN=eth1 OUT=eth0 SRC=192.168.1.10 DST=172.16.0.20
                 PROTO=TCP SPT=32980 DPT=22 ... SYN
INPUT DROPPED:   IN=eth0 OUT= SRC=172.16.0.20 DST=203.0.113.10
                 PROTO=ICMP TYPE=8 CODE=0 ...
```

El límite evita que un ataque de fuerza bruta o un escaneo llene el disco de registros.


# 13. Ejercicio 10 (opcional): endurecimiento

Se añadieron reglas para descartar paquetes inválidos y direcciones privadas que lleguen por la interfaz de Internet o que crucen zonas que no les corresponden:

```bash
$IPTABLES -A FORWARD -m conntrack --ctstate INVALID -j DROP
$IPTABLES -A FORWARD -i $INTERNET_IFACE -s $LAN_IP -j DROP
$IPTABLES -A FORWARD -i $INTERNET_IFACE -s $DMZ_IP -j DROP
$IPTABLES -A FORWARD -i $LAN_IFACE -s $DMZ_IP -j DROP
$IPTABLES -A FORWARD -i $DMZ_IFACE -s $LAN_IP -j DROP
```

Con ellas se bloquea el *spoofing* de direcciones internas desde Internet y el tráfico con origen de otra zona. Se colocan **después** de las reglas `LOG` para que sus descartes también queden registrados. La matriz final confirma que el tráfico legítimo sigue funcionando. Se comprobó con un alias de origen `192.168.1.10` en `PC_EXT` y un `ping` a `8.8.8.8`: los paquetes se descartan y quedan registrados como `FORWARD DROPPED`, con los contadores de la regla `LOG` y de la regla `DROP` incrementados. No se ha usado tráfico crudo, pero la prueba confirma el filtrado y el registro.

![Prueba de anti-spoofing con origen suplantado](../capturas/pantallazos/09-anti-spoofing-pdf.png){ width=100% }

# 14. Script final

El script completo está en `scripts/fw-rules.sh` y se incluye en el anexo. Su orden es importante:

1. variables de interfaces, redes y servicios;
2. vaciado de `filter` y políticas `DROP`;
3. tráfico local del firewall;
4. ICMP al firewall y entre LAN y DMZ;
5. web LAN -> DMZ;
6. web Internet -> DMZ (7c);
7. salida de la LAN a Internet (6a);
8. registro;
9. reglas anti-*spoofing*, detrás del registro para que sus descartes también se registren;
10. vaciado de `nat`, SNAT (5 y 6b), DNAT (7 y 8) y reglas auxiliares.

La matriz final del script es:

```text
OK    LAN -> FW (ping)
OK    DMZ -> FW (ping)
FALLO EXT -> FW (ping)
OK    LAN -> DMZ (ping)
FALLO DMZ -> LAN (ping)
OK    LAN -> EXT (ping)
FALLO EXT -> LAN (ping)
OK    LAN -> DMZ (web)
OK    LAN -> EXT (web)
FALLO EXT -> DMZ privada (web)
OK    EXT -> FW publica (web)
FALLO LAN -> DMZ:22
FALLO LAN -> EXT:22
```

# 15. Conclusiones

- Un cortafuegos no es solo una lista de reglas: la **política por defecto**, el orden de las cadenas y el estado de las conexiones determinan el comportamiento.
- El filtrado y la traducción son capas distintas. El DNAT de publicación no sirve sin una regla de `FORWARD` que permita el tráfico; el SNAT oculta la LAN pero no sustituye al filtrado.
- La DMZ debe estar aislada de la LAN y solo debe aceptar las conexiones que se publican. El acceso directo a direcciones privadas desde Internet se bloquea en `PREROUTING`.
- El registro es parte del control: sin `nf_log_all_netns` y sin `rsyslog`, los descartes pasan desapercibidos.
- La matriz de pruebas por etapas permite justificar cada regla con una observación, no solo con la teoría.

# 16. Tiempo dedicado

| Tarea | Tiempo | Responsable |
| --- | ---: | --- |
| Preparación de la VM, GNS3 y contenedores | 25 min | Jon |
| Ejercicios 1-4 (filtrado y ICMP) | 20 min | Jorge |
| Ejercicios 5-8 (NAT y DNAT) | 30 min | Jorge |
| Ejercicios 9-10 y capturas | 15 min | Jorge |
| Capturas de pantalla y Wireshark | 15 min | Jon |
| **Total** | **1 h 45 min** | **Jorge 1 h 5 min · Jon 40 min** |

# Anexo A: script completo

```bash
#!/bin/sh
# Cortafuegos de tres patas: LAN (eth1), DMZ (eth2) e INTERNET (eth0).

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

# FILTER
$IPTABLES -F
$IPTABLES -X
$IPTABLES -Z
$IPTABLES -P INPUT DROP
$IPTABLES -P OUTPUT DROP
$IPTABLES -P FORWARD DROP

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

# 3) ICMP al firewall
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

# 3c) ping LAN -> DMZ
$IPTABLES -A FORWARD -i $LAN_IFACE -s $LAN_IP -o $DMZ_IFACE -d $DMZ_IP \
          -p icmp --icmp-type echo-request -j ACCEPT
$IPTABLES -A FORWARD -i $DMZ_IFACE -s $DMZ_IP -o $LAN_IFACE -d $LAN_IP \
          -p icmp --icmp-type echo-reply -j ACCEPT

# 4) web LAN -> DMZ
$IPTABLES -A FORWARD -i $LAN_IFACE -s $LAN_IP -o $DMZ_IFACE -d $DMZ_WEB_IP \
          -p tcp -m multiport --dport 80,443 -j ACCEPT
$IPTABLES -A FORWARD -i $DMZ_IFACE -s $DMZ_WEB_IP -o $LAN_IFACE -d $LAN_IP \
          -p tcp -m multiport --sport 80,443 -j ACCEPT

# 7c) web Internet -> DMZ
$IPTABLES -A FORWARD -i $INTERNET_IFACE -o $DMZ_IFACE -d $DMZ_WEB_IP \
          -p tcp -m multiport --dport 80,443 -j ACCEPT
$IPTABLES -A FORWARD -i $DMZ_IFACE -o $INTERNET_IFACE -s $DMZ_WEB_IP \
          -p tcp -m multiport --sport 80,443 -j ACCEPT

# 6a) LAN -> Internet
$IPTABLES -A FORWARD -i $LAN_IFACE -s $LAN_IP -o $INTERNET_IFACE \
          -p icmp --icmp-type echo-request -j ACCEPT
$IPTABLES -A FORWARD -i $INTERNET_IFACE -d $LAN_IP -o $LAN_IFACE \
          -p icmp --icmp-type echo-reply -j ACCEPT
$IPTABLES -A FORWARD -i $LAN_IFACE -s $LAN_IP -o $INTERNET_IFACE \
          -p tcp -m multiport --dport 80,443 -j ACCEPT
$IPTABLES -A FORWARD -i $INTERNET_IFACE -d $LAN_IP -o $LAN_IFACE \
          -p tcp -m multiport --sport 80,443 -j ACCEPT

# 9) registro
$IPTABLES -A INPUT -m limit --limit 10/min --limit-burst 20 \
          -m comment --comment "Registro INPUT no permitido" \
          -j LOG --log-prefix "INPUT DROPPED: "
$IPTABLES -A OUTPUT -m limit --limit 10/min --limit-burst 20 \
          -m comment --comment "Registro OUTPUT no permitido" \
          -j LOG --log-prefix "OUTPUT DROPPED: "
$IPTABLES -A FORWARD -m limit --limit 10/min --limit-burst 20 \
          -m comment --comment "Registro FORWARD no permitido" \
          -j LOG --log-prefix "FORWARD DROPPED: "

# 10) anti-spoofing y paquetes invalidos (detras del LOG para registrarlos)
$IPTABLES -A FORWARD -m conntrack --ctstate INVALID -j DROP
$IPTABLES -A FORWARD -i $INTERNET_IFACE -s $LAN_IP  -j DROP
$IPTABLES -A FORWARD -i $INTERNET_IFACE -s $DMZ_IP  -j DROP
$IPTABLES -A FORWARD -i $LAN_IFACE -s $DMZ_IP       -j DROP
$IPTABLES -A FORWARD -i $DMZ_IFACE -s $LAN_IP       -j DROP

# NAT
$IPTABLES -t nat -F
$IPTABLES -t nat -X
$IPTABLES -t nat -Z

# 6b) SNAT hacia Internet
$IPTABLES -t nat -A POSTROUTING -s $LAN_IP -o $INTERNET_IFACE \
          -j SNAT --to-source $INTERNET_IFACE_IP

# 5) SNAT hacia la DMZ
$IPTABLES -t nat -A POSTROUTING -s $LAN_IP -o $DMZ_IFACE \
          -j SNAT --to-source $DMZ_IFACE_IP

# 7) DNAT del servidor web
$IPTABLES -t nat -A PREROUTING -i $INTERNET_IFACE \
          -d $INTERNET_IFACE_IP -p tcp --dport 80 --sport 1024:65535 \
          -j DNAT --to-destination $DMZ_WEB_IP:80
$IPTABLES -t nat -A PREROUTING -i $INTERNET_IFACE \
          -d $INTERNET_IFACE_IP -p tcp --dport 443 --sport 1024:65535 \
          -j DNAT --to-destination $DMZ_WEB_IP:443

# 8) bloquear acceso a direcciones privadas desde Internet
$IPTABLES -t nat -A PREROUTING -i $INTERNET_IFACE -d $DMZ_IP \
          -j DNAT --to $LO_IFACE_IP
$IPTABLES -t nat -A PREROUTING -i $INTERNET_IFACE -d $LAN_IP \
          -j DNAT --to $LO_IFACE_IP

# Auxiliares de validacion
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
```

# Anexo B: evidencias

- `../capturas/01-lan-dmz-sin-nat.pcap`: acceso LAN -> DMZ antes del SNAT.
- `../capturas/02-lan-dmz-con-snat.pcap`: acceso LAN -> DMZ después del SNAT.
- `../capturas/03-lan-internet-snat.pcap`: salida de la LAN a Internet con SNAT.
- `../capturas/04-dnat-publico.pcap`: acceso desde Internet a `203.0.113.10` con DNAT.
- `../capturas/logs-drops.txt`: descartes registrados en el kernel.
- `../capturas/pantallazos/`: capturas de pantalla de GNS3, terminales y Wireshark.
- `../resultados/`: matrices de conectividad, `iptables-save`, tabla de conexiones, direcciones de los nodos, prueba anti-spoofing (`13-anti-spoofing.txt`) y entradas de `/var/log/messages` (`14-var-log-messages.txt`).
