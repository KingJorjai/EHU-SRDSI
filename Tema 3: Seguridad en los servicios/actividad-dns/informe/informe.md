---
title: "Actividad: seguridad en DNS con BIND (SRDSI)"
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
---

# 1. Introducción y objetivo

El **DNS** (*Domain Name System*) traduce nombres a direcciones IP y es infraestructura crítica: si se compromete, se compromete todo lo que depende de él (web, correo y TLS). Por eso no basta con que resuelva: debe hacerlo de forma **autenticada**, con transferencias de zona restringidas y con respuestas que el cliente pueda validar criptográficamente.

El objetivo de esta actividad es desplegar un servidor DNS autoritativo con **BIND9** sobre Debian y aplicar las principales medidas de seguridad vistas en teoría. Tareas realizadas:

1. Instalar y configurar un servidor caché con `rndc`.
2. Crear una zona autoritativa directa (`srdsi.lab`) y su zona inversa.
3. Montar un servidor secundario y comprobar la transferencia de zona.
4. Autenticar las transferencias con **TSIG**.
5. Firmar las zonas con **DNSSEC** (KSK/ZSK, `RRSIG`, `NSEC`).
6. Proteger las respuestas negativas con **NSEC3**.
7. Delegar una subzona (`sub.srdsi.lab`) y validar la cadena con `DS`.
8. Capturar y analizar el tráfico con Wireshark.

# 2. Fundamento: DNS y BIND

## 2.1. Resolución y tipos de registro

El espacio de nombres es una jerarquía: raíz, TLD (`.es`, `.com`), dominio y subdominios. Cada zona tiene servidores **autoritativos** que publican sus registros. Un **resolver** consulta de forma recursiva y cachea las respuestas; el cliente pregunta a su resolver configurado en `/etc/resolv.conf`.

| Tipo | Uso |
| --- | --- |
| `A` / `AAAA` | Dirección IPv4 / IPv6. |
| `CNAME` | Alias de otro nombre. |
| `MX` | Servidor de correo del dominio. |
| `NS` | Servidores autoritativos de la zona. |
| `SOA` | Autoridad y parámetros de la zona. |
| `TXT` | Texto libre (SPF, DKIM, DMARC, verificaciones). |
| `PTR` | Resolución inversa. |
| `SRV` | Servicio, puerto y destino. |
| `DS` / `DNSKEY` / `RRSIG` | Cadena de confianza DNSSEC. |
| `NSEC` / `NSEC3` | Prueba de inexistencia en DNSSEC. |

DNS usa el puerto **53** (UDP para consultas cortas, TCP para transferencias y respuestas grandes), **853** para DNS over TLS (DoT) y **443** para DNS over HTTPS (DoH).

## 2.2. BIND9

Ficheros principales de la instalación:

| Ruta | Contenido |
| --- | --- |
| `/etc/bind/named.conf` | Configuración principal e `include`. |
| `/etc/bind/named.conf.options` | Opciones globales (recursión, reenviadores, `allow-transfer`). |
| `/etc/bind/named.conf.local` | Declaración de zonas. |
| `/etc/bind/db.*` | Ficheros de zona. |
| `/var/cache/bind/` | Caché y copias de zonas secundarias. |

Una zona se declara así y se valida antes de recargar:

```bind
zone "srdsi.lab" {
    type primary;
    file "/etc/bind/db.srdsi.lab";
};
```

```bash
sudo named-checkconf /etc/bind/named.conf
sudo named-checkzone srdsi.lab /etc/bind/db.srdsi.lab
```

## 2.3. Amenazas y defensas

Amenazas habituales:

- **Cache poisoning**: inyectar respuestas falsas en la caché del resolver; el ataque de Kaminsky forzó el uso de puertos de origen aleatorios y DNSSEC.
- **Cache snooping**: consultar la caché de un resolver abierto para saber qué nombres visita una víctima.
- **Spoofing / pharming**: suplantar la respuesta o modificar el resolver del cliente.
- **Transferencias no autorizadas**: un `AXFR` abierto entrega toda la zona.
- **Amplificación y reflexión**: consultas con respuesta grande (`ANY`, DNSSEC) usadas para DDoS.
- **Túneles DNS**: exfiltración de datos o *command & control* camuflado en consultas.
- **Registros maliciosos y *subdomain takeover***: `MX`/`TXT` falsos o subdominios abandonados.

Defensas aplicadas en el laboratorio:

1. Restringir la recursión a la red local y separar resolutores de autoritativos.
2. Limitar las transferencias con `allow-transfer` y autenticarlas con **TSIG**.
3. **DNSSEC**: firmar la zona, publicar `DNSKEY`/`RRSIG` y encadenar con `DS` en el padre; `NSEC`/`NSEC3` protegen las respuestas negativas.
4. **Views / split horizon** para dar respuestas distintas a redes internas y externas.
5. **Rate limiting** (RRL) y **anycast** frente a amplificación.
6. Registro y monitorización de consultas anómalas y fallos de validación.
7. **DoT/DoH** para proteger la consulta en tránsito y **DANE/TLSA** para vincular certificados.

# 3. Entorno y topología

Se han usado dos VM Debian 13 (*trixie*) sobre VirtualBox, ambas con BIND 9.20.30:

| Máquina | Rol | IP host-only | IP lógica en la zona | Software |
| --- | --- | --- | --- | --- |
| `bocata-jamon` (`dns1`) | Primario autoritativo | `192.168.56.110` | `172.16.0.136` | BIND 9.20.30, Debian 13 |
| `bocata-jamon2` (`dns2`) | Secundario | `192.168.56.111` | — | BIND 9.20.30, Debian 13 |

La VM `dns1` tiene además la interfaz NAT `10.0.2.15`. La dirección `172.16.0.136` es la que publica la zona como dirección lógica del servidor; la administración y la transferencia entre las dos VM se hacen por la red host-only `192.168.56.0/24`.

![Topología del laboratorio DNS](img/topologia.png){ width=95% }

> **Red de la UPV/EHU.** La red de la UPV/EHU no permite consultas a servidores DNS externos. Por eso el laboratorio usa reenviadores y pruebas locales contra `127.0.0.1` y contra el secundario.

## 3.1. Contenido de `/etc/bind`

El directorio `/etc/bind` de `dns1` se entrega comprimido junto a este informe (`bind.zip`). Contiene las zonas originales y firmadas, las claves DNSSEC y TSIG, la configuración y el *trust anchor*:

| Fichero | Papel |
| --- | --- |
| `named.conf` | Incluye `options`, `local`, *root hints* y la clave TSIG. |
| `named.conf.local` | Declaración de las tres zonas (directa, inversa y `sub`). |
| `named.conf.options` | Directorio de trabajo `/var/cache/bind`. |
| `db.srdsi.lab`, `db.0.16.172` | Zonas originales. |
| `db.srdsi.lab.signed`, `db.0.16.172.signed`, `db.sub.srdsi.lab.signed` | Zonas firmadas con DNSSEC. |
| `db.sub.srdsi.lab` | Zona de la subzona delegada. |
| `K*.key`, `K*.private` | Claves KSK/ZSK de cada zona. |
| `dsset-*` | Registros `DS` generados al firmar. |
| `Kdns1-dns2_tsigkey` | Clave TSIG compartida con el secundario. |
| `trustanchor.key` | Ancla de confianza para `delv`. |
| `rndc.key` | Clave de control de `rndc`. |

# 4. Procedimiento

## 4.1. Servidor caché

Instalación, arranque y nombre del servidor:

```bash
sudo apt-get install bind9 bind9-utils bind9-dnsutils
sudo systemctl restart bind9
sudo hostnamectl set-hostname dns1
hostname --fqdn          # dns1.srdsi.lab
```

Se apunta el equipo a sí mismo y se protege `/etc/resolv.conf`:

```text
search srdsi.lab
nameserver 127.0.0.1
```

```bash
sudo chattr +i /etc/resolv.conf
```

Control y diagnóstico:

```bash
sudo rndc status
sudo rndc dumpdb -cache      # vuelca la caché en /var/cache/bind/named_dump.db
sudo rndc flush              # vacía la caché
sudo systemctl status named
dig @127.0.0.1 dns1.srdsi.lab A +short
dig @127.0.0.1 www.srdsi.lab CNAME +short
dig @127.0.0.1 -x 172.16.0.136 +short
```

## 4.2. Zona autorizada directa e inversa

Declaración en `/etc/bind/named.conf.local`:

```bind
zone "srdsi.lab" {
    type primary;
    file "/etc/bind/db.srdsi.lab";
};

zone "0.16.172.in-addr.arpa" {
    type primary;
    file "/etc/bind/db.0.16.172";
};
```

Zona directa `db.srdsi.lab` (versión inicial, antes de DNSSEC y de la delegación):

```bind
$ORIGIN srdsi.lab.
$TTL 2h
@       IN  SOA dns1.srdsi.lab. admin.srdsi.lab. (
            2026112301 ; Serial
            604800     ; Refresh
            86400      ; Retry
            2419200    ; Expire
            604800 )   ; Negative Cache TTL
;
srdsi.lab.  IN NS    dns1.srdsi.lab.
dns1    IN A     172.16.0.136
host1   IN A     172.16.0.138
www     IN CNAME host1
```

Zona inversa `db.0.16.172` (versión inicial, antes de NSEC3):

```bind
$TTL 604800
@       IN  SOA dns1.srdsi.lab. admin.srdsi.lab. (
            2026112301 ; Serial
            604800     ; Refresh
            86400      ; Retry
            2419200    ; Expire
            604800 )   ; Negative Cache TTL
;
@       IN NS  dns1.srdsi.lab.
136     IN PTR dns1.srdsi.lab.
138     IN PTR host1.srdsi.lab.
```

Validación y recarga:

```bash
cd /etc/bind
sudo named-checkconf /etc/bind/named.conf
sudo named-checkzone srdsi.lab db.srdsi.lab
sudo named-checkzone 0.16.172.in-addr.arpa db.0.16.172
sudo systemctl restart bind9
sudo rndc status
```

> **Rutas de los `$INCLUDE`.** `named-checkzone` resuelve los `$INCLUDE` relativos al directorio de trabajo. Hay que ejecutarlo desde `/etc/bind`; si se lanza desde otro directorio, falla con `file not found` aunque la zona sea correcta.

## 4.3. Servidor secundario

En `dns2` las zonas se declaran como secundarias:

```bind
zone "srdsi.lab" {
    type secondary;
    file "/var/cache/bind/db.srdsi.lab";
    masterfile-format text;
    primaries { 192.168.56.110; };
};

zone "0.16.172.in-addr.arpa" {
    type secondary;
    file "/var/cache/bind/db.0.16.172";
    masterfile-format text;
    primaries { 192.168.56.110; };
};
```

En el primario se autoriza y notifica al secundario dentro de cada zona:

```bind
allow-transfer { 192.168.56.111; };
also-notify { 192.168.56.111; };
```

Comprobación de la transferencia:

```bash
dig @192.168.56.110 srdsi.lab axfr
dig @192.168.56.111 srdsi.lab axfr
sudo rndc reload
sudo rndc notify srdsi.lab
```

## 4.4. Transferencias autenticadas con TSIG

Se genera la clave compartida en el primario:

```bash
sudo sh -c 'tsig-keygen dns1-dns2_tsigkey > /etc/bind/Kdns1-dns2_tsigkey'
sudo chmod 640 /etc/bind/Kdns1-dns2_tsigkey
```

```bind
key "dns1-dns2_tsigkey" {
    algorithm hmac-sha256;
    secret "...";
};
```

Se incluye en `/etc/bind/named.conf` y se usa en la zona del primario:

```bind
include "/etc/bind/Kdns1-dns2_tsigkey";
```

```bind
allow-transfer { key dns1-dns2_tsigkey; };
```

En el secundario se distribuye el mismo fichero y se declara el maestro con la clave:

```bind
server 192.168.56.110 {
    keys { dns1-dns2_tsigkey; };
};
```

```bind
masters { 192.168.56.110 key dns1-dns2_tsigkey; };
```

Las dos máquinas deben tener la hora sincronizada (NTP), porque TSIG firma con marca de tiempo. Prueba con y sin clave:

```bash
sudo dig @192.168.56.110 srdsi.lab axfr
sudo dig @192.168.56.110 srdsi.lab axfr -k Kdns1-dns2_tsigkey
```

## 4.5. DNSSEC

Generación de las claves KSK y ZSK:

```bash
cd /etc/bind
sudo dnssec-keygen -a RSASHA256 -b 1024 -f KSK -n ZONE srdsi.lab.
sudo dnssec-keygen -a RSASHA256 -b 1024 -n ZONE srdsi.lab.
```

Se incluyen los `.key` en la zona, se actualiza el serial y se firma:

```bash
for k in Ksrdsi.lab.*.key; do echo "\$INCLUDE $k" >> db.srdsi.lab; done
sudo dnssec-signzone -t -o srdsi.lab. db.srdsi.lab
```

`named.conf.local` apunta al fichero firmado:

```bind
zone "srdsi.lab" {
    type primary;
    file "/etc/bind/db.srdsi.lab.signed";
    allow-transfer { key dns1-dns2_tsigkey; };
    also-notify { 192.168.56.111; };
};
```

Verificación de los registros DNSSEC y de la cadena de confianza:

```bash
dig @localhost srdsi.lab. DNSKEY +dnssec +multi
dig @localhost srdsi.lab. RRSIG +dnssec
dig @localhost srdsi.lab. NSEC +dnssec
delv @localhost -a /etc/bind/trustanchor.key +root=srdsi.lab srdsi.lab NS
```

El *trust anchor* se construye con la KSK del padre:

```bind
trust-anchors {
    srdsi.lab. static-key 257 3 8 "AwEAAaTM...";
};
```

## 4.6. NSEC3 en la zona inversa

La zona inversa se firma con NSEC3 y un *salt* fijo:

```bash
cd /etc/bind
sudo dnssec-signzone -3 AABBCCDD -o 0.16.172.in-addr.arpa. db.0.16.172
```

Comprobación de las respuestas negativas:

```bash
dig @localhost 0.16.172.in-addr.arpa NSEC3PARAM +dnssec
dig @localhost noexiste.0.16.172.in-addr.arpa A +dnssec
```

## 4.7. Delegación segura de `sub.srdsi.lab`

Se crea y firma la subzona hija:

```bind
$ORIGIN sub.srdsi.lab.
$TTL 2h
@       IN  SOA dns1.srdsi.lab. admin.srdsi.lab. (
            2026112301 ; Serial
            604800     ; Refresh
            86400      ; Retry
            2419200    ; Expire
            604800 )   ; Negative Cache TTL
;
@       IN NS    dns1.srdsi.lab.
host1   IN A     172.16.145.45
host2   IN A     172.16.145.46
```

```bash
dnssec-keygen -a RSASHA256 -b 1024 -f KSK -n ZONE sub.srdsi.lab.
dnssec-keygen -a RSASHA256 -b 1024 -n ZONE sub.srdsi.lab.
dnssec-signzone -t -o sub.srdsi.lab. db.sub.srdsi.lab
```

En la zona padre se publican `NS`, el *glue* `A` y el `DS` de la hija, y se vuelve a firmar:

```bind
sub IN NS dns1.srdsi.lab.
sub IN A 172.16.0.136
sub.srdsi.lab. IN DS 61846 8 2 1371030387D89E065B1B00E0182714EDAF4818F15DAB10E419CB596E E1D818E4
```

La cadena se valida de extremo a extremo desde el padre:

```bash
dig @127.0.0.1 host1.sub.srdsi.lab A +short
dig @127.0.0.1 sub.srdsi.lab DS +dnssec +short
delv @127.0.0.1 -a /etc/bind/trustanchor.key \
  +root=srdsi.lab host1.sub.srdsi.lab A
```

# 5. Resultados

## 5.1. Verificación de la configuración

Salida real de `bocata-jamon` (BIND 9.20.30, Debian 13), ejecutando desde `/etc/bind`:

```text
$ named-checkconf /etc/bind/named.conf
OK

$ named-checkzone srdsi.lab db.srdsi.lab
zone srdsi.lab/IN: loaded serial 2026112302
OK

$ named-checkzone 0.16.172.in-addr.arpa db.0.16.172
zone 0.16.172.in-addr.arpa/IN: loaded serial 2026112301
OK

$ named-checkzone sub.srdsi.lab db.sub.srdsi.lab
zone sub.srdsi.lab/IN: loaded serial 2026112301
OK

$ named-checkzone srdsi.lab db.srdsi.lab.signed
zone srdsi.lab/IN: loaded serial 2026112302 (DNSSEC signed)
OK

$ named-checkzone sub.srdsi.lab db.sub.srdsi.lab.signed
zone sub.srdsi.lab/IN: loaded serial 2026112301 (DNSSEC signed)
OK
```

`rndc status` confirma el servicio en marcha:

```text
version: BIND 9.20.30-1~deb13u1-Debian (Stable Release) <id:>
running on bocata-jamon: Linux x86_64 6.12.113+deb13-amd64 ...
number of zones: 104 (100 automatic)
server is up and running
```

## 5.2. Resolución directa e inversa

```text
$ dig @127.0.0.1 dns1.srdsi.lab A +short
172.16.0.136

$ dig @127.0.0.1 www.srdsi.lab CNAME +short
host1.srdsi.lab.

$ dig @127.0.0.1 -x 172.16.0.136 +short
dns1.srdsi.lab.
```

La zona directa resuelve `dns1` y el alias `www` → `host1`; la zona inversa devuelve el `PTR` correcto para `172.16.0.136`.

## 5.3. Servidor secundario y AXFR con TSIG

`dns2` (`192.168.56.111`) resuelve la zona y transfiere desde el primario. Resultados registrados en la VM:

```text
### SOA resuelto por dns2
dns1.srdsi.lab. admin.srdsi.lab. 2026112301 604800 86400 2419200 604800

### A dns1 resuelto por dns2
172.16.0.136

### PTR resuelto por dns2
dns1.srdsi.lab.

### AXFR al primario SIN TSIG
; Transfer failed.

### AXFR al primario CON TSIG
srdsi.lab.  7200  IN  SOA  dns1.srdsi.lab. admin.srdsi.lab. ...
srdsi.lab.  7200  IN  NS   dns1.srdsi.lab.
...
```

| Prueba | Resultado |
| --- | --- |
| Resolución en `dns2` | Devuelve `A`, `PTR` y `SOA` correctos. |
| `AXFR` sin clave | `Transfer failed.` |
| `AXFR` con `-k` | Transferencia completa de la zona. |

Esto demuestra que `allow-transfer` con `key` no solo limita quién transfiere, sino que exige autenticación: una transferencia anónima se rechaza.

## 5.4. DNSSEC

La zona `srdsi.lab` publica la KSK (`257`) y la ZSK (`256`), y cada conjunto de registros va acompañado de su `RRSIG`:

```text
257 3 8 AwEAAaTMXgTnpiDzXPTACmqfR6RWbxxyxIsVQTetPM77GZa6swzJHfwj...
256 3 8 AwEAAdrtjAhKpgnCLExJPp/7lTVv8WYL6QnS+VEThnJLHB2KbaMbZNmw...

RRSIG  SOA  8 2 7200 20261223164751 20261123164751 53866 srdsi.lab. ...
RRSIG  NS   8 2 7200 20261223164751 20261123164751 53866 srdsi.lab. ...
RRSIG  NSEC 8 2 7200 20261223164751 20261123164751 53866 srdsi.lab. ...
```

La consulta negativa devuelve `NSEC`, que prueba la inexistencia del nombre y evita que un atacante invente una respuesta «no existe»:

```text
srdsi.lab.  7200  IN  NSEC  dns1.srdsi.lab. NS SOA RRSIG NSEC DNSKEY
```

## 5.5. NSEC3

La zona inversa usa NSEC3 con *salt* `AABBCCDD`:

```text
$ dig @127.0.0.1 0.16.172.in-addr.arpa NSEC3PARAM +dnssec +short
1 0 0 AABBCCDD

$ dig @127.0.0.1 noexiste.0.16.172.in-addr.arpa A +dnssec
5D05RHNJBBLF3PP654P9KHF3TV158KI0.0.16.172.in-addr.arpa. 604800 IN NSEC3
    1 0 0 AABBCCDD TTHMTOMP2CR7L8NCJSHDDICUIFCSSK2S NS SOA RRSIG DNSKEY NSEC3PARAM
```

NSEC3 no revela los nombres existentes en claro (a diferencia de NSEC), lo que reduce la enumeración de la zona.

## 5.6. Delegación segura

La subzona `sub.srdsi.lab` se publica en el padre con su `DS` (algoritmo 8, digest SHA-256, clave 61846) y `delv` valida la cadena completa:

```text
$ dig @127.0.0.1 host1.sub.srdsi.lab A +short
172.16.145.45

$ dig @127.0.0.1 sub.srdsi.lab DS +dnssec +short
61846 8 2 1371030387D89E065B1B00E0182714EDAF4818F15DAB10E419CB596E E1D818E4

$ delv @127.0.0.1 -a /etc/bind/trustanchor.key +root=srdsi.lab host1.sub.srdsi.lab A
; fully validated
host1.sub.srdsi.lab.  7200  IN  A  172.16.145.45
```

La validación `fully validated` confirma que el cliente puede encadenar la confianza desde el *trust anchor* del padre hasta la clave de la hija.

# 6. Análisis de capturas con Wireshark

Las capturas se realizaron en `bocata-jamon` con `dumpcap` y se analizaron con Wireshark. Los `.pcapng` se entregan junto al informe.

![Consultas y respuestas DNS en Wireshark](img/01-wireshark-dns.png){ width=95% }

En la primera captura se ven las consultas y respuestas DNS en claro: el cliente pregunta por el nombre y el servidor responde con los registros `A`, `CNAME` o `PTR`. Se aprecia que, sin DoT/DoH, el nombre consultado y la respuesta viajan visibles; DNSSEC añade los `RRSIG`/`NSEC`, pero no cifra.

![Transferencia AXFR con TSIG entre dns1 y dns2](img/02-wireshark-axfr-tsig.png){ width=95% }

En la segunda se observa la transferencia de zona por TCP entre el primario y el secundario. El `AXFR` viaja autenticado con **TSIG** (`hmac-sha256`): la firma cubre el mensaje y una marca de tiempo, de modo que una transferencia sin la clave compartida se rechaza aunque el puerto 53 esté accesible.

# 7. Problemas encontrados y decisiones

- **`$INCLUDE` relativo**: `named-checkzone` falla si no se ejecuta desde `/etc/bind`, porque las claves se incluyen con ruta relativa. Se documenta el `cd /etc/bind` antes de validar.
- **Red de la UPV/EHU**: no permite consultas a servidores DNS externos; todas las pruebas se hicieron contra `127.0.0.1` y contra el secundario.
- **Dos VM para el secundario**: la transferencia y TSIG necesitan una segunda máquina; se usó `bocata-jamon2` en la red host-only.
- **Sincronización de hora**: TSIG depende de la marca de tiempo; las dos VM deben tener la hora sincronizada.
- **Terminología de BIND 9.20**: se usa `primaries`/`masters` en lugar de la antigua `masters`/`allow-transfer` sin clave; la sintaxis antigua sigue funcionando pero conviene la actual.

# 8. Tiempo dedicado

| Tarea | Tiempo | Responsable |
| --- | ---: | --- |
| Preparación de las VM y de la red host-only | 30 min | Jon |
| Servidor caché y `rndc` | 20 min | Jon |
| Zonas directa e inversa | 25 min | Jon |
| Servidor secundario | 25 min | Jon |
| TSIG y pruebas de transferencia | 20 min | Jon |
| DNSSEC y NSEC3 | 40 min | Jorge y Jon |
| Delegación segura y `delv` | 30 min | Jorge y Jon |
| Capturas y análisis con Wireshark | 30 min | Jorge |
| Redacción del informe | 60 min | Jorge |
| **Total** | **4 h 40 min** | **Jorge 2 h 5 min · Jon 2 h 35 min** |

Las tareas conjuntas (DNSSEC/NSEC3 y delegación segura) se reparten a partes iguales, 35 min cada uno: son las que exigen tomar decisiones y resolver los problemas más delicados.
