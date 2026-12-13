---
title: "Port Knocking y Single Packet Authorization (fwknop)"
subtitle: "Proyecto SRDSI: protección de un sistema por oscuridad"
author:
  - Jorge Arévalo
  - Jon González
date: "Noviembre 2026"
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

# 1. Introducción

## 1.1. Concepto

El **port knocking** es una técnica de ocultación de servicios: el cortafuegos mantiene un servicio cerrado por defecto y solo lo abre cuando el cliente envía antes una **secuencia de paquetes** a una serie de puertos previamente acordados. La información de autenticación viaja, por tanto, en las **cabeceras** de varios paquetes.

La **Single Packet Authorization** (SPA) es la evolución: toda la información de autenticación y la petición de acceso viajan en el **payload de un único paquete**, cifrado y autenticado con HMAC. El servidor lo verifica y, si es correcto, abre el servicio durante un tiempo limitado.

El proyecto se enmarca en la idea de **seguridad por oscuridad**: el servicio no es visible para un escaneo normal, pero la oscuridad no sustituye a la autenticación ni al cifrado. Como capa de defensa en profundidad funciona; por sí sola da una falsa sensación de seguridad.

## 1.2. Características y objetivos

- **Ocultar** el servicio a escaneos y bots (no responde a `SYN`).
- **Reducir la superficie de ataque**: menor exposición a vulnerabilidades y fuerza bruta.
- **Conceder acceso temporal** a una IP concreta, con caducidad.
- **Registrar** los intentos y los accesos.
- **No sustituir** la autenticación del servicio (SSH, HTTPS, VPN): es una capa adicional.

## 1.3. Componentes

| Componente | Función |
| --- | --- |
| Cliente | Envía la secuencia (`knock`) o el paquete SPA (`fwknop`). |
| Demonio | Escucha la secuencia o el paquete y valida la petición. |
| Cortafuegos | Mantiene el servicio en `DROP` y abre la regla temporal. |
| Claves | Compartidas (Rijndael + HMAC) o GnuPG en SPA. |
| Registro | `syslog`/`journald` con accesos, errores y *replays*. |

## 1.4. Funcionamiento

### Port knocking clásico

El cliente envía paquetes a los puertos de la secuencia (por ejemplo, `7000, 8000, 9000`). El demonio los observa y, si llegan en orden y dentro de la ventana, ejecuta una orden que inserta una regla `ACCEPT` para la IP de origen. Pasado un tiempo, la regla se elimina.

### Single Packet Authorization

1. El cliente construye un paquete con datos aleatorios, usuario, marca de tiempo, versión, tipo de mensaje y la petición (`IP, tcp/8080`).
2. Añade un digest SHA-256 y un **HMAC**.
3. Cifra el conjunto con Rijndael en CBC y lo codifica en base64.
4. Lo envía en **un solo datagrama UDP** al puerto 62201.
5. `fwknopd` comprueba el HMAC, descifra, valida la marca de tiempo y el **digest de replay**, y añade una regla temporal a la cadena `FWKNOP_INPUT`.

![Formato del paquete SPA](diagramas/spa.png){ width=90% }

## 1.5. Ejemplos de uso

- Proteger **SSH** en servidores expuestos a Internet.
- Ocultar el panel de administración de una aplicación web.
- Dar acceso temporal a una **VPN** o a un servicio interno.
- Servicios industriales o IoT con recursos limitados.
- Reducir ruido de bots y fuerza bruta en infraestructuras cloud.

## 1.6. Vulnerabilidades y ataques

| Riesgo o ataque | Port knocking | SPA |
| --- | --- | --- |
| Descubrimiento de la secuencia | Sí: la secuencia viaja en claro | No hay secuencia |
| Replay | Sí, si se reenvía la secuencia | No: digest + marca de tiempo |
| Suplantación de IP | Posible según la red | El paquete va cifrado y autenticado |
| DoS | Fácil inundar la secuencia | Posible, pero no revela el servicio |
| Fuerza bruta | Contra la secuencia | Contra la clave HMAC |
| NAT | La IP origen puede cambiar | Igual: se cifra la IP a permitir |
| Falsa sensación de seguridad | Alta si se usa sola: la secuencia no autentica al usuario | Menor: cifra y autentica el paquete, pero no autentica al usuario del servicio |

Otras limitaciones: dependencia del cliente, gestión de claves, ventana de tiempo, accesibilidad desde redes con NAT, y que un compromiso de la clave compartida permite abrir el servicio.

## 1.7. Sustitutos y alternativas

| Alternativa | Ventaja | Inconveniente |
| --- | --- | --- |
| **VPN** (WireGuard, IPsec) | Cifra todo el tráfico y autentica | Más compleja; no es acceso puntual |
| **Bastion / jump host** | Punto único auditado | Un solo punto de fallo |
| **mTLS** | Autenticación fuerte de cliente | Requiere PKI y gestión de certificados |
| **fail2ban / rate limit** | Mitiga fuerza bruta | No oculta el servicio |
| **ACL de firewall** | Simple y robusto | Poco flexible para IPs cambiantes |
| **Zero Trust** | Política por identidad y contexto | Implantación costosa |

El port knocking y SPA complementan estas medidas; no las sustituyen.

## 1.8. NAT, IPv6 y gestión de claves

En SPA la IP que se autoriza viaja cifrada dentro del paquete (`-a`), así que el servidor no depende de la IP de origen del datagrama. Si el cliente está detrás de NAT, `-a` debe ser la IP pública de salida; `-R` permite resolverla y `-s` acepta la IP de origen (menos seguro). En port knocking, el servidor solo ve la IP NAT y abre la regla para esa IP; varios clientes tras el mismo NAT comparten acceso. `fwknop` también permite `--nat-access` para publicar un servicio interno.

`fwknop` soporta SPA sobre IPv6; el cortafuegos debe aplicar las reglas en `ip6tables`/`nftables`. `knockd` está pensado para IPv4; para IPv6 habría que adaptar la captura y las reglas.

La clave Rijndael y la HMAC se guardan en `access.conf` (modo 600, root). Buenas prácticas: una clave por usuario o *stanza*, rotación periódica, revocación y, si se necesita autenticación asimétrica, usar GnuPG en lugar de clave compartida.

## 1.9. Cuándo no usar port knocking/SPA

- Cuando el servicio debe ser público y no se puede ocultar.
- Cuando el cliente no puede enviar UDP (redes restrictivas) o cambia de IP constantemente.
- Cuando se necesita autenticación fuerte del usuario: SPA no la proporciona.
- Cuando hay requisitos de cumplimiento que exigen un control de acceso estándar (VPN, mTLS, 802.1X).
- Cuando la latencia de establecimiento es crítica: añade un paso previo.
- Como única medida frente a un *insider* o un atacante que ya está en la red.

## 1.10. Detección por IDS

- La secuencia de port knocking se parece a un **escaneo de puertos**; un IDS/IPS puede alertar o bloquearla.
- SPA es un único datagrama UDP a 62201; no llama tanto la atención, pero un IDS puede marcarlo como tráfico desconocido.
- Los intentos repetidos de secuencia o de HMAC fallidos son una señal útil para **fail2ban** y para el SIEM.
- La solución pasa por registrar y correlacionar el tráfico: `knockd` y `fwknopd` dejan trazas en `journald`.

# 2. Herramientas seleccionadas

## 2.1. knockd

`knockd` es el demonio clásico de port knocking. Escucha una secuencia de puertos y ejecuta órdenes al completarse. Es sencillo, pero la secuencia viaja en claro y no tiene protección criptográfica.

Configuración usada en el proyecto:

```ini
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
```

## 2.2. fwknop

`fwknop` implementa SPA. El cliente cifra y autentica la petición; el servidor `fwknopd` la valida y modifica el cortafuegos. Versión usada: **2.6.11**.

Configuración del servidor (`/etc/fwknop/access.conf`):

```text
SOURCE: 192.168.56.111
REQUIRE_SOURCE_ADDRESS: Y
OPEN_PORTS: tcp/8080
KEY_BASE64: azmRu/...T8=
HMAC_KEY_BASE64: mnous...hxA==
FW_ACCESS_TIMEOUT: 10
```

Las claves completas se incluyen en el anexo A.

`fwknopd` arranca en **modo servidor UDP** y escucha en el puerto 62201.

## 2.3. Comparativa

| Característica | knockd | fwknop (SPA) |
| --- | --- | --- |
| Información en | Cabeceras (secuencia) | Payload de un paquete |
| Cifrado | No | Rijndael/AES |
| Autenticación | Secuencia compartida | HMAC + clave |
| Replay | No protege | Digest + timestamp |
| Visibilidad en Wireshark | Secuencia completa | Un datagrama cifrado |
| Complejidad | Baja | Media |
| Uso recomendado | Docencia / defensa básica | Producción |

# 3. Demostración

## 3.1. Entorno de pruebas

| VM | Hostname | IP (host-only) | Rol |
| --- | --- | --- | --- |
| VM1 | `bocata-jamon` | `192.168.56.110` | Servidor: `knockd`, `fwknopd` y servicio HTTP |
| VM2 | `bocata-jamon2` | `192.168.56.111` | Cliente: `knock`, `fwknop` |

- Debian 13, `knockd 0.8`, `fwknop 2.6.11`, `iptables 1.8.11` (backend `nft`).
- Servicio protegido: **HTTP en el puerto 8080** (`python3 -m http.server`).
- Se protege el 8080 en lugar del 22 para no perder la sesión SSH de administración; el procedimiento es idéntico para SSH.

![Arquitectura del proyecto](diagramas/arquitectura.png){ width=90% }

## 3.2. Instalación

```bash
# VM1 (servidor)
sudo apt-get install iptables knockd fwknop-server

# VM2 (cliente)
sudo apt-get install knockd fwknop-client
```

## 3.3. Cortafuegos

Se crea una cadena `PROTECTED` con política por defecto `DROP` para el servicio y se salta a ella desde `INPUT`:

```bash
sudo iptables -N PROTECTED
sudo iptables -A PROTECTED -j DROP
sudo iptables -I INPUT 1 -p tcp --dport 8080 -j PROTECTED
```

`fwknopd` añade su propia cadena `FWKNOP_INPUT` al principio de `INPUT`; sus reglas `ACCEPT` se evalúan antes del `DROP` de `PROTECTED`.

## 3.4. knockd

```bash
sudo systemctl enable --now knockd
sudo systemctl restart knockd
```

El demonio escucha en `enp0s8` y espera la secuencia `7000,8000,9000` con `tcpflags = syn`.

## 3.5. fwknop

Generación de claves en el cliente:

```bash
fwknop --key-gen
# KEY_BASE64: ...
# HMAC_KEY_BASE64: ...
```

El servidor usa `KEY_BASE64` y `HMAC_KEY_BASE64` en `access.conf`. El cliente envía la petición con:

```bash
fwknop -A tcp/8080 -a 192.168.56.111 -D 192.168.56.110 --use-hmac \
  --key-base64-rijndael '...' --key-base64-hmac '...'
```

## 3.6. Puesta en marcha

```bash
sudo systemctl status knockd fwknop-server
sudo fwknopd --fw-list
sudo iptables -S INPUT
sudo iptables -S PROTECTED
sudo iptables -S FWKNOP_INPUT
```

## 3.7. Casos de uso y resultados

| Prueba | Resultado |
| --- | --- |
| Sin knock ni SPA | HTTP **falla** (timeout) |
| Secuencia `7000,8000,9000` | HTTP **200**; regla `ACCEPT` en `PROTECTED` |
| Tras 10 s | Regla eliminada; HTTP **falla** |
| SPA correcta | HTTP **200**; regla en `FWKNOP_INPUT` |
| Tras 10 s | Regla eliminada; HTTP **falla** |
| SPA con HMAC incorrecta | HTTP **falla**; `Non-corresponding HMAC` |
| Replay del mismo paquete | `Replay detected`; no se abre una segunda regla |

Salida real de las pruebas:

```text
### 1. Sin knock: HTTP debe fallar
FAIL

### 2. Secuencia knockd 7000,8000,9000
HTTP: 200
-A PROTECTED -s 192.168.56.111/32 -p tcp -m tcp --dport 8080 -j ACCEPT
-A PROTECTED -j DROP

### 3. Timeout de knockd (10 s)
HTTP: FAIL
-A PROTECTED -j DROP

### 4. SPA fwknop correcta
HTTP: 200
-A FWKNOP_INPUT -s 192.168.56.111/32 -p tcp -m tcp --dport 8080 \
  -m comment --comment _exp_1795685785 -j ACCEPT

### 5. Timeout de fwknop (10 s)
HTTP: FAIL

### 6. SPA con HMAC incorrecta
HTTP: FAIL
Non-corresponding HMAC for this stanza

### 7. Replay
Replay detected from source IP: 192.168.56.111 ...
```

### nmap antes y después

Comando desde VM2:

```bash
nmap -sS -Pn -T4 --max-retries 1 -p 8080 192.168.56.110
```

| Estado | `8080/tcp` |
| --- | --- |
| Antes de autorizar | `filtered` |
| Tras la secuencia knockd | `open` |
| Tras el timeout | `filtered` |
| Tras SPA | `open` |
| Tras el timeout | `filtered` |

Salida real:

```text
### 1. Antes de knock/SPA
8080/tcp filtered http-proxy
### 2. Secuencia knockd
8080/tcp open  http-proxy
### 3. Tras timeout
8080/tcp filtered http-proxy
### 4. SPA fwknop
8080/tcp open  http-proxy
### 5. Tras timeout
8080/tcp filtered http-proxy
```

nmap ve el puerto como `filtered` hasta que se autoriza; no lo distingue de un servicio inexistente.

## 3.8. Capturas y análisis

### knockd

![Secuencia de port knocking y acceso posterior a HTTP](img/01-wireshark-knockd.png){ width=95% }

En la captura se ven los tres `SYN` a `7000`, `8000` y `9000`, respondidos con `RST/ACK`, y después la conexión a `8080` con `GET / HTTP/1.1` y `200 OK`. La secuencia es **completamente visible**: cualquiera que capture el tráfico puede reproducirla.

### fwknop

![SPA: un único datagrama UDP cifrado y acceso posterior](img/02-wireshark-fwknop.png){ width=95% }

En la captura aparece **un solo datagrama UDP** de 225 bytes al puerto `62201`, seguido de la conexión a `8080` y el `200 OK`. No se ve la secuencia ni la IP solicitada: el contenido va cifrado y autenticado.

### Comparación

- **knockd**: tres paquetes en claro, fáciles de identificar y replicar.
- **fwknop**: un paquete cifrado, con HMAC y protección de replay; mucho menos visible y más robusto.

## 3.9. Evidencias de administración

Reglas base del cortafuegos:

```text
-P INPUT ACCEPT
-A INPUT -j FWKNOP_INPUT
-A INPUT -p tcp -m tcp --dport 8080 -j PROTECTED
-N PROTECTED
-A PROTECTED -j DROP
```

Tras una SPA válida, `fwknopd` añade una regla temporal a `FWKNOP_INPUT`:

```text
-A FWKNOP_INPUT -s 192.168.56.111/32 -p tcp -m tcp --dport 8080 \
  -m comment --comment _exp_... -j ACCEPT
```

`fwknopd --fw-list` muestra la regla y su expiración. El journal registra los fallos de HMAC y los *replays*:

```text
fwknopd: (stanza #1) Non-corresponding HMAC for this stanza
fwknopd: Replay detected from source IP: 192.168.56.111 ...
```

Las salidas completas se incluyen en el anexo A.

## 3.10. Persistencia tras reinicio

El proyecto sobrevive a un reinicio con dos unidades systemd:

- `portknocking-firewall.service`: aplica las reglas base (cadena `PROTECTED` y salto desde `INPUT`).
- `portknocking-http.service`: arranca el servicio HTTP de prueba en 8080.
- `knockd` y `fwknop-server` ya están habilitados.

Tras reiniciar la VM1:

| Unidad | Estado |
| --- | --- |
| `portknocking-firewall` | `active` |
| `portknocking-http` | `active` |
| `knockd` | `active` |
| `fwknop-server` | `active` |

```text
--- iptables ---
-P INPUT ACCEPT
-A INPUT -j FWKNOP_INPUT
-A INPUT -p tcp -m tcp --dport 8080 -j PROTECTED
-N PROTECTED
-A PROTECTED -j DROP
```

Las pruebas siguen funcionando: knockd y SPA devuelven HTTP 200. Resultados en el anexo A.

Los comandos y las unidades systemd se incluyen en el anexo A.

# 4. Conclusiones

- El **port knocking** reduce la exposición, pero es **seguridad por oscuridad**: la secuencia es visible y reutilizable.
- **SPA** mejora el modelo con cifrado, HMAC, marca de tiempo y protección de replay; es la opción recomendable.
- Ninguna de las dos técnicas **autentica al usuario** del servicio: deben combinarse con SSH con claves, mTLS, VPN o MFA.
- La protección debe aplicarse con una **política por defecto `DROP`** y reglas temporales; el `conntrack` mantiene las conexiones ya establecidas.
- En producción conviene usar **fwknop + nftables**, rotación de claves, registro centralizado y monitorización de *replays* y fallos de HMAC.
- Las pruebas demuestran que la diferencia entre ambos enfoques no es teórica: se ve en Wireshark y en el comportamiento del cortafuegos.

# 5. Bibliografía

1. M. Rash, *Single Packet Authorization: A Comprehensive Guide to Strong Service Concealment with fwknop*, cipherdyne.org, 2016. <https://www.cipherdyne.org/fwknop/docs/fwknop-tutorial.html>
2. Proyecto fwknop, <https://www.cipherdyne.org/fwknop/>.
3. `knockd(1)` y documentación de ZeroFlux, <https://www.zeroflux.org/projects/knock>.
4. Páginas de manual `fwknop(8)` y `fwknopd(8)`, paquete Debian `fwknop-server` 2.6.11.
5. NIST SP 800-41 Rev. 1, *Guidelines on Firewalls and Firewall Policy*, 2009.
6. M. Rash, *Linux Firewalls: Attack Detection and Response*, No Starch Press, 2007.
7. Paquetes Debian `fwknop-server`, `fwknop-client` y `knockd` (Debian 13).

# 6. Tiempos dedicados

| Tarea | Tiempo | Responsable |
| --- | ---: | --- |
| Documentación: conceptos y comparativa | 3 h | Jon |
| Documentación: redacción e integración | 4 h | Jorge |
| Implementación: VM, cortafuegos, knockd y fwknop | 3 h | Jon |
| Pruebas, capturas y persistencia | 1 h | Jorge |
| Presentación: guion y diapositivas | 2 h | Jorge y Jon (1 h cada uno) |
| **Total** | **13 h** | **Jorge 6 h · Jon 7 h** |

# Anexo A: reproducción paso a paso

Este anexo recoge la secuencia completa de comandos y salidas para replicar el
proyecto con solo este informe. No depende de ficheros externos: las
configuraciones se crean con los bloques que aparecen a continuación.

## A.1. Objetivo

Esta bitácora recoge, en orden, los comandos ejecutados para montar el
proyecto y las salidas obtenidas. Sirve para que otro grupo reproduzca el
mismo escenario: dos VM Debian 13, un servicio HTTP protegido en el puerto
8080, `knockd` para port knocking y `fwknop` para Single Packet Authorization.

Las salidas están copiadas de la ejecución registrada los días 26 y 29 de
noviembre de 2026. Se han eliminado las peticiones de contraseña de `sudo`
para que los bloques se lean mejor; el resto del texto es el original.

## A.2. Entorno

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

## A.3. Ficheros que se crean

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

## A.4. Preparación de las VM

### A.4.1. Paquetes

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

### A.4.2. Claves SPA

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

## A.5. Configuración de VM1

### A.5.1. `fwknopd`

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

### A.5.2. `knockd`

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

### A.5.3. Cortafuegos

Cadena `PROTECTED` con `DROP` por defecto y salto desde `INPUT`:

```bash
sudo iptables -N PROTECTED 2>/dev/null || true
sudo iptables -F PROTECTED
sudo iptables -A PROTECTED -j DROP
sudo iptables -C INPUT -p tcp --dport 8080 -j PROTECTED 2>/dev/null || \
  sudo iptables -I INPUT 1 -p tcp --dport 8080 -j PROTECTED
```

### A.5.4. Servicio HTTP

```bash
nohup python3 -m http.server 8080 --bind 0.0.0.0 >/tmp/http8080.log 2>&1 &
```

### A.5.5. Arranque de servicios

```bash
sudo systemctl enable --now knockd fwknop-server
sudo systemctl restart knockd fwknop-server
```

### A.5.6. Verificación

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

## A.6. Preparación de VM2

```bash
command -v knock >/dev/null && echo "knock disponible"
fwknop --version
```

Salida esperada:

```text
knock disponible
fwknop 2.6.11
```

## A.7. Pruebas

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

### A.7.1. Sin knock ni SPA

```bash
http
```

Salida:

```text
FAIL
```

### A.7.2. Secuencia de port knocking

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

### A.7.3. Caducidad de la regla de `knockd`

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

### A.7.4. SPA correcta con `fwknop`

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

### A.7.5. Caducidad de la regla SPA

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

### A.7.6. SPA con HMAC incorrecta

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

### A.7.7. Replay del paquete SPA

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

### A.7.8. `nmap` antes y después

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

## A.8. Persistencia tras reinicio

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

## A.9. Orden de ejecución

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

## A.10. Contenido de `/etc/fwknop/access.conf`

```text
SOURCE: 192.168.56.111
REQUIRE_SOURCE_ADDRESS: Y
OPEN_PORTS: tcp/8080
KEY_BASE64: azmRu/iYFPGFFU0zaJJWx+rPsV1qcH6sXblVwrHLgT8=
HMAC_KEY_BASE64: mnousYvDpEjPYKGbwgVOTUsW/cogxGf+021r9+0cbh2dP6KgG0AKpJ8FqeAEM8ddaQdfx/WwCUyUztIiaRQhxA==
FW_ACCESS_TIMEOUT: 10
```

## A.11. Unidades systemd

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

## A.12. Ficheros creados

- `/etc/fwknop/access.conf`
- `/etc/knockd.conf`
- `/etc/default/knockd`
- `/usr/local/sbin/portknocking-firewall.sh`
- `/etc/systemd/system/portknocking-firewall.service`
- `/etc/systemd/system/portknocking-http.service`
