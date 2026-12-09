---
title: "Actividad: Apache como proxy (SRDSI)"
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

El objetivo de la actividad es configurar **Apache como proxy inverso** en una
red con DMZ, balancear la carga entre varias réplicas de un servidor web
interno y **enmascarar una URL** para que los usuarios no accedan directamente
al servicio real. Se trabaja sobre el proyecto GNS3 `proxy-web-apache`, cuyos
nodos se ejecutan como contenedores Docker dentro de la VM
`SRDSI-Debian11-GNS3`.

Tareas realizadas:

1. Publicar `frontend.srdsi.lab` como proxy inverso hacia `s_backend-1`.
2. Comprobar las cabeceras `X-Forwarded-*` y el efecto de `ProxyPreserveHost`.
3. Añadir TLS al frontend con el certificado del laboratorio.
4. Balancear la carga entre `s_backend-1`, `s_backend-2` y `s_backend-3`.
5. Analizar la caída y la recuperación de un backend y restringir el gestor.
6. Enmascarar `http://www.srdsi.lab:8080` como `http://servicio.srdsi.lab`.

# 2. Entorno y topología

El escenario tiene un firewall de tres patas, una DMZ con el proxy, una LAN con
tres servidores web y dos clientes que llegan desde Internet simulado.

| Nodo | Dirección | Función |
| --- | --- | --- |
| `FW` | `10.1.1.1` (eth0), `10.0.0.1` (eth1), `203.0.113.24` (eth2) | Cortafuegos y NAT. |
| `proxyweb` | `10.0.0.100/24` | Proxy inverso en la DMZ. |
| `s_backend-1` | `10.1.1.101/24` | Servidor web interno. |
| `s_backend-2` | `10.1.1.102/24` | Servidor web interno. |
| `s_backend-3` | `10.1.1.103/24` | Servidor web interno. |
| `cliente1` | `192.0.1.125/24` | Cliente de Internet simulado. |
| `cliente2` | `192.0.2.125/24` | Cliente de Internet simulado. |
| `INTERNET` | `203.0.113.23`, `192.0.1.1`, `192.0.2.1` | Encaminador de Internet. |

El firewall publica los puertos 80 y 443 de `203.0.113.24` hacia `proxyweb`
(DNAT) y permite a la DMZ alcanzar los backends solo por 80 y 443. Los nombres
`frontend`, `balanceo`, `servicio` y `www` se resuelven por `/etc/hosts`; el
proyecto GNS3 no se modifica.

![Topología del escenario en GNS3](../capturas/pantallazos/01-topologia.png)

**Figura 1.** Proyecto `proxy-web-apache` con todos los nodos en marcha.

## 2.1. Puesta en marcha

```bash
docker load < iptermlog.tar.gz
tar xzf proxy-web-apache.tar.gz -C ~/GNS3/projects
python3 -m gns3server --local --config /tmp/gns3_server_headless.conf --daemon
curl -X POST http://localhost:3080/v2/projects/load \
  -H "Content-Type: application/json" \
  -d '{"path":"/home/user1/GNS3/projects/proxy-web-apache/proxy-web-apache.gns3"}'
```

Después se arrancan todos los nodos desde GNS3. La configuración de Apache se
aplica con `scripts/setup-proxy.sh`.

# 3. Metodología

La configuración vive en `configs/` y se instala en los contenedores con
`docker exec`, de modo que se puede reaplicar tras reiniciar un nodo. Las
comprobaciones se ejecutan desde los propios nodos con `curl` y `lynx`, y las
capturas se toman en un servidor X virtual (`:99`) con `scrot`.

Para el análisis de tráfico se usa la captura de enlace de GNS3
(`start_capture`/`stop_capture`) y `tshark` en el equipo anfitrión, porque los
contenedores no incluyen `dumpcap` ni `tcpdump`.

# 4. Ejercicio 1: proxy inverso, cabeceras y TLS

## 4.1. Configuración

Se habilitan `proxy`, `proxy_http`, `ssl` y `socache_shmcb`, y se publica el
sitio `frontend`:

```apache
<VirtualHost *:80>
    ServerName frontend.srdsi.lab
    Redirect permanent / https://frontend.srdsi.lab/
</VirtualHost>

<VirtualHost *:443>
    ServerName frontend.srdsi.lab
    SSLEngine On
    SSLCertificateFile /etc/apache2/certificados/proxy.crt
    SSLCertificateKeyFile /etc/apache2/certificados/proxy.key
    SSLProxyEngine On
    ProxyRequests Off
    ProxyPreserveHost Off
    ProxyPass / http://backend-1.srdsi.lab/
    ProxyPassReverse / http://backend-1.srdsi.lab/
</VirtualHost>
```

## 4.2. Acceso desde los clientes

`cliente1` recibe el 301 hacia HTTPS y, tras seguirlo, obtiene la página de
`s_backend-1`. Lo mismo ocurre desde `cliente2`:

![Acceso desde cliente1](../capturas/pantallazos/02-acceso-cliente1.png)

**Figura 2.** `cliente1`: 301 del frontend y 200 con `BACKEND ONE`.

## 4.3. Cabeceras que añade el proxy

La captura del enlace `proxyweb`–DMZ muestra dos peticiones: la del cliente y
la que el proxy reenvía al backend.

| Petición | `Host` | `X-Forwarded-For` | `X-Forwarded-Host` | `X-Forwarded-Server` |
| --- | --- | --- | --- | --- |
| Cliente → proxy | `frontend.srdsi.lab` | — | — | — |
| Proxy → backend (`ProxyPreserveHost Off`) | `backend-1.srdsi.lab` | `192.0.1.125` | `frontend.srdsi.lab` | `frontend.srdsi.lab` |
| Proxy → backend (`ProxyPreserveHost On`) | `frontend.srdsi.lab` | `192.0.1.125` | `frontend.srdsi.lab` | `frontend.srdsi.lab` |

Con `ProxyPreserveHost On` el backend recibe el nombre original; con `Off`
recibe el suyo. En este escenario el backend responde igual porque su vhost es
el de por defecto, pero un backend con `ServerName frontend...` daría 404 con
`On`.

![Cabeceras en Wireshark](../capturas/pantallazos/04-wireshark-cabeceras.png)

**Figura 3.** Captura del salto cliente → proxy y proxy → backend.

## 4.4. TLS

El certificado del laboratorio es `CN=frontend.srdsi.lab`, emitido por
`CA-SRDSI`, **sin SAN**. Con la CA importada, la validación funciona:

```text
* SSL connection using TLSv1.2 / ECDHE-RSA-AES256-GCM-SHA384
* subject: ... CN=frontend.srdsi.lab
* issuer:  ... CN=CA-SRDSI
< HTTP/1.1 200 OK
```

![Validación TLS](../capturas/pantallazos/03-tls.png)

**Figura 4.** `curl --cacert` valida el certificado del frontend.

# 5. Ejercicio 2: balanceo de carga

## 5.1. Configuración

```apache
<Proxy balancer://mycluster>
    BalancerMember http://backend-1.srdsi.lab:80/ loadfactor=2
    BalancerMember http://backend-2.srdsi.lab:80/
    BalancerMember http://backend-3.srdsi.lab:80/
    ProxySet lbmethod=bybusyness
</Proxy>
<Location /gestor-balanceo>
    SetHandler balancer-manager
    Require ip 192.0.1.0/24
</Location>
```

## 5.2. Reparto observado

En una tanda de 12 peticiones desde `cliente1`, 11 obtuvieron respuesta y se
repartieron entre los tres backends (5/3/3); una conexión no obtuvo respuesta.
En la tanda de 24 de `../resultados/20-reparto.txt` respondieron 22 (2 sin
respuesta). El balanceador no reintenta esas conexiones fallidas, y el reparto
cambia entre tandas:

![Reparto entre backends](../capturas/pantallazos/05-reparto.png)

**Figura 5.** Reparto real de 12 peticiones entre los tres servidores.

El reparto **no es proporcional** al `loadfactor`: con `bybusyness` Apache
elige por carga instantánea y, con peticiones rápidas, tiende a agrupar. El
módulo `lbmethod_byrequests` existe en esta versión pero **no está habilitado**
(solo se habilita `bybusyness`, como pide el enunciado).

## 5.3. Gestor de balanceo

El gestor muestra los tres miembros, su factor, estado y contadores:

![Gestor de balanceo](../capturas/pantallazos/06-gestor.png)

**Figura 6.** `balancer-manager` con los tres miembros en estado `Ok`.

El acceso está restringido a la red de `cliente1`: `200` desde `cliente1` y
`403` desde `cliente2`.

## 5.4. Caída y recuperación de un backend

Al detener Apache en `s_backend-1`, el puerto 80 se cierra y el balanceador
**redirige las peticiones a los otros dos**. En la tanda registrada en
`../resultados/23-backend-caido.txt`, la primera petición no obtuvo respuesta y
las demás fueron a `TWO` y `THREE`; no se observa un 503 mientras quede algún
miembro disponible:

![Backend caído](../capturas/pantallazos/07-caido.png)

**Figura 7.** `s_backend-1` detenido; las peticiones siguen en `TWO` y `THREE`.

El gestor marca el miembro como `Init Err` y, tras reiniciar el servicio,
vuelve a `Ok` y recibe tráfico (`../resultados/25-gestor-recuperado.txt`). No se
ha medido el instante exacto de la recuperación; el `retry` por defecto es de
60 s:

![Gestor con un miembro caído](../capturas/pantallazos/08-gestor-caido.png)

**Figura 8.** El gestor marca `Init Err` en `backend-1` mientras los demás están `Ok`.

# 6. Ejercicio 3: enmascarar una URL

El sitio origen se publica en la propia `proxyweb` en el puerto 8080 y el
proxy lo expone como `servicio.srdsi.lab`:

```apache
Listen 8080

<VirtualHost *:8080>
    ServerName www.srdsi.lab
    DocumentRoot /var/www/sitio-8080
</VirtualHost>

<VirtualHost *:80>
    ServerName servicio.srdsi.lab
    ProxyRequests Off
    ProxyPreserveHost Off
    ProxyPass / http://www.srdsi.lab:8080/
    ProxyPassReverse / http://www.srdsi.lab:8080/
</VirtualHost>
```

![Origen y nombre enmascarado](../capturas/pantallazos/09-origen-enmascarado.png)

**Figura 9.** El mismo contenido por el origen (`:8080`) y por `servicio.srdsi.lab`.

El puerto 8080 **no** se publica: el firewall solo abre 80 y 443, de modo que
desde `cliente1` el acceso directo al origen falla:

![8080 bloqueado desde el cliente](../capturas/pantallazos/10-8080-bloqueado.png)

**Figura 10.** `cliente1` no alcanza `www.srdsi.lab:8080`.

# 7. Resultados y análisis

| Prueba | Resultado |
| --- | --- |
| `cliente1` → `frontend.srdsi.lab` | 301 → HTTPS 200 `BACKEND ONE` |
| `cliente2` → `frontend.srdsi.lab` | 301 → HTTPS 200 `BACKEND ONE` |
| `proxyweb` → `frontend.srdsi.lab` | 301 hacia HTTPS |
| `Host` en el backend con `ProxyPreserveHost Off` | `backend-1.srdsi.lab` |
| `Host` en el backend con `ProxyPreserveHost On` | `frontend.srdsi.lab` |
| `X-Forwarded-For` en el backend | `192.0.1.125` |
| `curl --cacert` al frontend | 200, certificado válido |
| 12 peticiones a `balanceo.srdsi.lab` | reparto entre los tres nodos |
| Gestor desde `cliente1` / `cliente2` | 200 / 403 |
| Backend detenido | failover a los otros dos; gestor `Init Err` |
| Backend recuperado | vuelve a `Ok` y recibe tráfico |
| Origen `www.srdsi.lab:8080` en `proxyweb` | 200 |
| `servicio.srdsi.lab` desde `cliente1` | 200, mismo contenido |
| `www.srdsi.lab:8080` desde `cliente1` | bloqueado por el firewall |

# 8. Problemas encontrados

- **Certificado sin SAN**: algunos navegadores rechazan el certificado aunque
  el nombre coincida; con `curl --cacert` y la CA del laboratorio se valida.
- **`ProxyPreserveHost On`**: cambia el `Host` que ve el backend; si el backend
  filtra por nombre, puede devolver 404.
- **`bybusyness` no reparte proporcionalmente** y puede dejar un miembro con
  `Busy` atascado fuera de rotación aunque el gestor lo muestre `Ok`.
- **`lbmethod_byrequests` no está habilitado** (solo `bybusyness`); activarlo
  exige `a2enmod lbmethod_byrequests` y reiniciar Apache.
- **Sin captura dentro de los contenedores**: no hay `dumpcap`/`tcpdump`; se usa
  la captura de enlace de GNS3 y `tshark` en el anfitrión.
- **Resolución de nombres**: los clientes solo conocen `frontend` y `balanceo`;
  `servicio` y `www` se añaden en `/etc/hosts` desde los scripts.
- **Reinicio de nodos**: se pierden vhosts, módulos y `/etc/hosts`;
  `setup-proxy.sh` los restaura.

# 9. Conclusiones

Apache cubre las tres funciones del proxy inverso que pide la actividad:
publicar un servicio interno con cabeceras de trazabilidad, repartir carga
entre réplicas y ocultar una URL y un puerto internos. La configuración se ha
hecho reproducible: el proyecto GNS3 queda intacto y todo lo aplicado vive en
`configs/` y `scripts/`, de modo que se puede reaplicar tras un reinicio.

La principal lección es que el balanceo no es magia: el algoritmo, la versión
de Apache y el estado de las conexiones cambian el reparto. Documentar el
comportamiento real —incluido el failover y el estado `Err` del gestor— es más
útil que asumir un 503 o un reparto perfecto.

# 10. Tiempo dedicado

Tiempo efectivo medido por fase (`horas.txt`, marcas `date -Iseconds`):

| Fase | Tiempo |
| --- | --- |
| Teoría 4.3 y publicación | 2,1 min |
| Infraestructura y puesta en marcha | 13,6 min |
| Ejercicio 1 (proxy, cabeceras, TLS) | 12,4 min |
| Ejercicio 2 (balanceo y gestor) | 24,4 min |
| Ejercicio 3 (enmascarado) | 2,5 min |
| **Total efectivo** | **55,0 min** |

# Anexo A: configuraciones

- `configs/proxyweb/frontend.conf`
- `configs/proxyweb/balanceo.conf`
- `configs/proxyweb/servicio.conf`
- `configs/proxyweb/sitio-8080.conf`
- `configs/proxyweb/ports.conf.extra`
- `configs/proxyweb/hosts.extra`
- `configs/clientes/hosts.extra`

# Anexo B: evidencias

- `../capturas/pantallazos/`: figuras 1–10.
- `../capturas/ej1-cabeceras-off.pcap` y `ej1-cabeceras-on.pcap`.
- `../resultados/10-cabeceras-off.txt` y `11-cabeceras-on.txt`.
- `../resultados/20-reparto.txt` y `21-gestor.txt`.
- `../resultados/23-backend-caido.txt` y `24-gestor-caido.txt`.
- `../resultados/25-gestor-recuperado.txt` y `26-recuperado.txt`.
- `../resultados/30-pruebas.txt` y `31-idempotencia.txt`.
- `../scripts/`: `setup-proxy.sh`, `nodo.sh`, `capturar-gns3.py` y el arnés de capturas.
