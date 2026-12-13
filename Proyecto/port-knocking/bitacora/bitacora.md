---
title: "Bitácora de reproducción: Port Knocking y SPA (fwknop)"
subtitle: "Proyecto SRDSI"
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
  \usepackage{fvextra}
  \DefineVerbatimEnvironment{Highlighting}{Verbatim}{breaklines,commandchars=\\\{\},breaksymbolleft={},breaksymbolright={},fontsize=\footnotesize}
---

# 1. Objetivo

Esta bitácora recoge, en orden, los comandos ejecutados para montar el
proyecto y las salidas obtenidas. Sirve para que otro grupo reproduzca el
mismo escenario: dos VM Debian 13, un servicio HTTP protegido en el puerto
8080, `knockd` para port knocking y `fwknop` para Single Packet Authorization.

Las salidas están copiadas de la ejecución registrada los días 26 y 29 de
noviembre de 2026. Se han eliminado las peticiones de contraseña de `sudo`
para que los bloques se lean mejor; el resto del texto es el original.

# 2. Entorno

| VM | Hostname | IP host-only | Papel |
| --- | --- | --- | --- |
| VM1 | `bocata-jamon` | `192.168.56.110` | Servidor: `knockd`, `fwknopd`, HTTP 8080 |
| VM2 | `bocata-jamon2` | `192.168.56.111` | Cliente: `knock`, `fwknop` |

- Debian 13 en las dos VM, red host-only `192.168.56.0/24`.
- `knockd 0.8`, `fwknop 2.6.11`, `iptables 1.8.11` (backend `nft`).
- El servicio protegido es HTTP en el puerto 8080. Se usa 8080 en lugar de
  22 para no perder la sesión SSH de administración; el procedimiento es el
  mismo para `tcp/22`.

Comprobación de red en las dos VM:

```bash
hostname
ip -brief addr show enp0s8
```

Salida en VM1 y VM2:

```text
bocata-jamon
enp0s8           UP             192.168.56.110/24 fe80::38df:19f2:3e5b:4c4c/64

bocata-jamon2
enp0s8           UP             192.168.56.111/24 fe80::a00:27ff:fe5d:f016/64
```

# 3. Ficheros que se crean

La configuración se reparte en estos ficheros. Los contenidos completos se
crean en los apartados siguientes; no hace falta copiar ningún directorio del
repositorio.

| VM | Fichero | Contenido |
| --- | --- | --- |
| VM1 | `/etc/fwknop/access.conf` | claves y puerto autorizado |
| VM1 | `/etc/knockd.conf` | secuencia y comandos |
| VM1 | `/usr/local/sbin/portknocking-firewall.sh` | reglas base |
| VM1 | `/etc/systemd/system/portknocking-*.service` | persistencia |
| VM2 | ninguno | cliente `knock` y `fwknop` |

# 4. Preparación de las VM

## 4.1. Paquetes

En VM1:

```bash
sudo apt-get update
sudo apt-get install -y iptables knockd fwknop-server
```

En VM2:

```bash
sudo apt-get update
sudo apt-get install -y knockd fwknop-client
```

`knock` viaja en el paquete `knockd`; en VM2 se instala para tener el cliente
de la secuencia.

## 4.2. Claves SPA

El proyecto usa estas claves, que se guardan en `/etc/fwknop/access.conf`:

```text
KEY_BASE64: azmRu/iYFPGFFU0zaJJWx+rPsV1qcH6sXblVwrHLgT8=
HMAC_KEY_BASE64: mnousYvDpEjPYKGbwgVOTUsW/cogxGf+021r9+0cbh2dP6KgG0AKpJ8FqeAEM8ddaQdfx/WwCUyUztIiaRQhxA==
```

Si se generan claves nuevas, se hace en VM2 y se copian a `access.conf`:

```bash
fwknop --key-gen
```

Salida esperada (los valores cambian en cada ejecución):

```text
KEY_BASE64: <clave>
HMAC_KEY_BASE64: <clave>
```

# 5. Configuración de VM1

## 5.1. `fwknopd`

Copia `access.conf` y ajusta la escucha. `fwknopd` queda en modo servidor UDP
en el puerto 62201.

```bash
sudo tee /etc/fwknop/access.conf >/dev/null <<'EOF'
SOURCE: 192.168.56.111
REQUIRE_SOURCE_ADDRESS: Y
OPEN_PORTS: tcp/8080
KEY_BASE64: azmRu/iYFPGFFU0zaJJWx+rPsV1qcH6sXblVwrHLgT8=
HMAC_KEY_BASE64: mnousYvDpEjPYKGbwgVOTUsW/cogxGf+021r9+0cbh2dP6KgG0AKpJ8FqeAEM8ddaQdfx/WwCUyUztIiaRQhxA==
FW_ACCESS_TIMEOUT: 10
EOF
sudo chmod 600 /etc/fwknop/access.conf

sudo sed -i 's/^ENABLE_NFQ_CAPTURE.*/ENABLE_NFQ_CAPTURE          N;/' /etc/fwknop/fwknopd.conf
sudo sed -i 's/^#*VERBOSE.*/VERBOSE                     2;/' /etc/fwknop/fwknopd.conf
grep -q '^PCAP_INTF' /etc/fwknop/fwknopd.conf || \
  echo 'PCAP_INTF                   enp0s8;' | sudo tee -a /etc/fwknop/fwknopd.conf
```

## 5.2. `knockd`

```bash
sudo tee /etc/knockd.conf >/dev/null <<'EOF'
[options]
    UseSyslog
    interface = enp0s8

[openHTTP]
    sequence = 7000,8000,9000
    seq_timeout = 10
    command = /usr/sbin/iptables -I PROTECTED 1 -s %IP% -p tcp --dport 8080 -j ACCEPT
    tcpflags = syn
    cmd_timeout = 10
    stop_command = /usr/sbin/iptables -D PROTECTED -s %IP% -p tcp --dport 8080 -j ACCEPT
EOF

sudo sed -i 's/^START_KNOCKD=.*/START_KNOCKD=1/' /etc/default/knockd
sudo sed -i 's|^#*KNOCKD_OPTS=.*|KNOCKD_OPTS="-i enp0s8"|' /etc/default/knockd
```

## 5.3. Cortafuegos

Cadena `PROTECTED` con `DROP` por defecto y salto desde `INPUT`:

```bash
sudo iptables -N PROTECTED 2>/dev/null || true
sudo iptables -F PROTECTED
sudo iptables -A PROTECTED -j DROP
sudo iptables -C INPUT -p tcp --dport 8080 -j PROTECTED 2>/dev/null || \
  sudo iptables -I INPUT 1 -p tcp --dport 8080 -j PROTECTED
```

## 5.4. Servicio HTTP

```bash
nohup python3 -m http.server 8080 --bind 0.0.0.0 >/tmp/http8080.log 2>&1 &
```

## 5.5. Arranque de servicios

```bash
sudo systemctl enable --now knockd fwknop-server
sudo systemctl restart knockd fwknop-server
```

## 5.6. Verificación

```bash
systemctl is-active knockd fwknop-server
sudo iptables -S INPUT
sudo iptables -S PROTECTED
sudo iptables -S FWKNOP_INPUT
ss -ltnp | grep :8080
ss -lunp | grep :62201
```

Salida de las reglas base:

```text
-P INPUT ACCEPT
-A INPUT -j FWKNOP_INPUT
-A INPUT -p tcp -m tcp --dport 8080 -j PROTECTED
---
-N PROTECTED
-A PROTECTED -j DROP
---
-N FWKNOP_INPUT
```

# 6. Preparación de VM2

```bash
command -v knock >/dev/null && echo "knock disponible"
fwknop --version
```

Salida esperada:

```text
knock disponible
fwknop 2.6.11
```

# 7. Pruebas

Todas las peticiones HTTP se lanzan desde VM2. Define una vez la función y
las claves para que los comandos siguientes sean cortos:

```bash
http() {
  python3 - <<'PY' 2>/dev/null || echo FAIL
import urllib.request
print(urllib.request.urlopen("http://192.168.56.110:8080/", timeout=4).status)
PY
}

KEY='azmRu/iYFPGFFU0zaJJWx+rPsV1qcH6sXblVwrHLgT8='
HMAC='mnousYvDpEjPYKGbwgVOTUsW/cogxGf+021r9+0cbh2dP6KgG0AKpJ8FqeAEM8ddaQdfx/WwCUyUztIiaRQhxA=='
BAD=$(printf 'A%.0s' {1..86})==
```

## 7.1. Sin knock ni SPA

```bash
http
```

Salida:

```text
FAIL
```

## 7.2. Secuencia de port knocking

En VM2:

```bash
knock 192.168.56.110 7000 8000 9000
```

En VM1, comprobar la regla temporal:

```bash
sudo iptables -S PROTECTED
```

En VM2, repetir la petición HTTP:

```bash
echo -n "HTTP: "; http
```

Salida:

```text
HTTP: 200
```

Reglas en VM1:

```text
-N PROTECTED
-A PROTECTED -s 192.168.56.111/32 -p tcp -m tcp --dport 8080 -j ACCEPT
-A PROTECTED -j DROP
```

## 7.3. Caducidad de la regla de `knockd`

Esperar 12 segundos (el `cmd_timeout` es 10) y repetir la petición:

```bash
sleep 12
echo -n "HTTP: "; http
```

Salida:

```text
HTTP: FAIL
```

Reglas en VM1:

```text
-N PROTECTED
-A PROTECTED -j DROP
```

## 7.4. SPA correcta con `fwknop`

En VM2:

```bash
fwknop -A tcp/8080 -a 192.168.56.111 -D 192.168.56.110 --use-hmac \
  --key-base64-rijndael "$KEY" --key-base64-hmac "$HMAC"
```

En VM1, comprobar la regla y la lista de `fwknopd`:

```bash
sudo iptables -S FWKNOP_INPUT
sudo fwknopd --fw-list
```

Salida:

```text
-N FWKNOP_INPUT
-A FWKNOP_INPUT -s 192.168.56.111/32 -p tcp -m tcp --dport 8080 -m comment --comment _exp_1795685785 -j ACCEPT
```

```text
Chain FWKNOP_INPUT (1 references)
num  target     prot opt source               destination
1    ACCEPT     tcp  --  192.168.56.111       0.0.0.0/0            tcp dpt:8080 /* _exp_1795685785 */
```

Petición HTTP desde VM2:

```bash
echo -n "HTTP: "; http
```

Salida:

```text
HTTP: 200
```

## 7.5. Caducidad de la regla SPA

```bash
sleep 12
echo -n "HTTP: "; http
```

Salida:

```text
HTTP: FAIL
```

Reglas en VM1:

```text
-N FWKNOP_INPUT
```

## 7.6. SPA con HMAC incorrecta

En VM2, se envía la misma petición con una HMAC distinta:

```bash
fwknop -A tcp/8080 -a 192.168.56.111 -D 192.168.56.110 --use-hmac \
  --key-base64-rijndael "$KEY" --key-base64-hmac "$BAD"
```

Petición HTTP:

```bash
echo -n "HTTP: "; http
```

Salida:

```text
HTTP: FAIL
```

En VM1, el journal registra el fallo:

```bash
sudo journalctl -u fwknop-server -n 20 --no-pager | grep -i hmac
```

Salida:

```text
nov 29 06:21:44 bocata-jamon fwknopd[3089]: [192.168.56.111] (stanza #1) Error creating fko context: Args contain invalid data: FKO_ERROR_INVALID_DATA_HMAC_COMPAREFAIL
nov 29 06:21:44 bocata-jamon fwknopd[3089]: (stanza #1) Non-corresponding HMAC for this stanza
```

## 7.7. Replay del paquete SPA

En VM2 se genera un paquete y se envía dos veces:

```bash
fwknop -A tcp/8080 -a 192.168.56.111 -D 192.168.56.110 --use-hmac \
  --key-base64-rijndael "$KEY" --key-base64-hmac "$HMAC" -B /tmp/spa.pkt

python3 - <<'PY'
import socket
d = open("/tmp/spa.pkt", "rb").read().strip()
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s.sendto(d, ("192.168.56.110", 62201))
PY
python3 - <<'PY'
import socket
d = open("/tmp/spa.pkt", "rb").read().strip()
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s.sendto(d, ("192.168.56.110", 62201))
PY
```

En VM1:

```bash
sudo journalctl -u fwknop-server -n 20 --no-pager | grep -i replay
```

Salida:

```text
nov 29 06:21:45 bocata-jamon fwknopd[3089]: Replay detected from source IP: 192.168.56.111, Destination proto/port: 17/62201, Original source IP: 192.168.56.111, Original dst proto/port: 17/62201, Entry created: 11/29/26 06:21:45
```

La primera SPA abre la regla; el reenvío no la duplica. El HTTP sigue
respondiendo por la primera autorización:

```text
HTTP (solo con la primera SPA): 200
```

## 7.8. `nmap` antes y después

Desde VM2:

```bash
nmap -sS -Pn -T4 --max-retries 1 -p 8080 192.168.56.110
```

Salidas de las cinco comprobaciones:

```text
### 1. Antes de knock/SPA
Host is up (0.00078s latency).
8080/tcp filtered http-proxy

### 2. Secuencia knockd 7000,8000,9000
Host is up (0.00062s latency).
8080/tcp open  http-proxy

### 3. Tras timeout de knockd (12 s)
Host is up (0.00084s latency).
8080/tcp filtered http-proxy

### 4. SPA fwknop
Host is up (0.00068s latency).
8080/tcp open  http-proxy

### 5. Tras timeout de fwknop (12 s)
Host is up (0.00034s latency).
8080/tcp filtered http-proxy
```

# 8. Persistencia tras reinicio

Las reglas base y el servicio HTTP se instalan como unidades systemd. Crea el
script y las dos unidades:

```bash
sudo tee /usr/local/sbin/portknocking-firewall.sh >/dev/null <<'EOF'
#!/bin/sh
set -eu
IPT=/usr/sbin/iptables
$IPT -N PROTECTED 2>/dev/null || true
$IPT -F PROTECTED
$IPT -A PROTECTED -j DROP
$IPT -C INPUT -p tcp --dport 8080 -j PROTECTED 2>/dev/null || \
  $IPT -I INPUT 1 -p tcp --dport 8080 -j PROTECTED
EOF
sudo chmod 755 /usr/local/sbin/portknocking-firewall.sh

sudo tee /etc/systemd/system/portknocking-firewall.service >/dev/null <<'EOF'
[Unit]
Description=Reglas base del proyecto Port Knocking
After=network.target

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/portknocking-firewall.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

sudo tee /etc/systemd/system/portknocking-http.service >/dev/null <<'EOF'
[Unit]
Description=HTTP de prueba para el proyecto Port Knocking
After=network.target

[Service]
Type=simple
User=user1
WorkingDirectory=/home/user1
ExecStart=/usr/bin/python3 -m http.server 8080 --bind 0.0.0.0
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now portknocking-firewall portknocking-http
sudo systemctl restart knockd fwknop-server
```

Tras reiniciar VM1:

```bash
sudo reboot
```

Al volver, comprobar el estado:

```bash
systemctl is-active portknocking-firewall portknocking-http knockd fwknop-server
sudo iptables -S INPUT
sudo iptables -S PROTECTED
ss -ltnp | grep :8080
```

Salida:

```text
active
active
active
active
```

```text
-P INPUT ACCEPT
-A INPUT -j FWKNOP_INPUT
-A INPUT -p tcp -m tcp --dport 8080 -j PROTECTED
-N PROTECTED
-A PROTECTED -j DROP
```

```text
LISTEN 0      5                                     0.0.0.0:8080       0.0.0.0:*    users:(("python3",pid=1623,fd=3))
```

Pruebas después del reinicio:

```text
### knockd tras el reinicio
HTTP 200
### SPA tras el reinicio
HTTP 200
```

# 9. Orden de ejecución

1. VM1: instalar `iptables`, `knockd` y `fwknop-server`.
2. VM2: instalar `knockd` y `fwknop-client`.
3. VM1: copiar `access.conf`, ajustar `fwknopd.conf`, copiar `knockd.conf` y `default/knockd`.
4. VM1: crear la cadena `PROTECTED` y el salto desde `INPUT`.
5. VM1: arrancar el HTTP en 8080 y los servicios `knockd` y `fwknop-server`.
6. VM2: comprobar `FAIL`, ejecutar `knock`, comprobar `200`, esperar y comprobar `FAIL`.
7. VM2: enviar la SPA, comprobar `200` y la regla en `FWKNOP_INPUT`; esperar y comprobar `FAIL`.
8. VM2: probar HMAC incorrecta y replay; revisar el journal en VM1.
9. VM2: ejecutar `nmap` en los cinco estados.
10. VM1: instalar `persistencia.sh`, reiniciar y repetir las pruebas.

# Anexo A: contenido de `/etc/fwknop/access.conf`

```text
SOURCE: 192.168.56.111
REQUIRE_SOURCE_ADDRESS: Y
OPEN_PORTS: tcp/8080
KEY_BASE64: azmRu/iYFPGFFU0zaJJWx+rPsV1qcH6sXblVwrHLgT8=
HMAC_KEY_BASE64: mnousYvDpEjPYKGbwgVOTUsW/cogxGf+021r9+0cbh2dP6KgG0AKpJ8FqeAEM8ddaQdfx/WwCUyUztIiaRQhxA==
FW_ACCESS_TIMEOUT: 10
```

# Anexo B: unidades systemd

`portknocking-firewall.service`:

```ini
[Unit]
Description=Reglas base del proyecto Port Knocking
After=network.target

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/portknocking-firewall.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
```

`portknocking-http.service`:

```ini
[Unit]
Description=HTTP de prueba para el proyecto Port Knocking
After=network.target

[Service]
Type=simple
User=user1
WorkingDirectory=/home/user1
ExecStart=/usr/bin/python3 -m http.server 8080 --bind 0.0.0.0
Restart=on-failure

[Install]
WantedBy=multi-user.target
```

# Anexo C: ficheros creados

- `/etc/fwknop/access.conf`
- `/etc/knockd.conf`
- `/etc/default/knockd`
- `/usr/local/sbin/portknocking-firewall.sh`
- `/etc/systemd/system/portknocking-firewall.service`
- `/etc/systemd/system/portknocking-http.service`
