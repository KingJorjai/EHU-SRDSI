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

Actividad de **Apache como proxy**: publicar un servidor web interno mediante un
proxy inverso, comprobar las cabeceras que añade, habilitar TLS, balancear la
carga entre tres réplicas y enmascarar una URL. Se ejecuta sobre el proyecto
GNS3 `proxy-web-apache`, con los nodos como contenedores Docker en la VM
`SRDSI-Debian11-GNS3`.

La práctica se ha realizado **en el orden del enunciado**: primero el proxy
inverso en HTTP, después el experimento con `ProxyPreserveHost`, luego TLS, el
balanceo y, por último, el enmascarado. Cuando un paso no funciona, se muestra
el resultado tal cual.

# 2. Entorno y topología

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

El firewall publica 80 y 443 de `203.0.113.24` hacia `proxyweb` (DNAT) y
permite a la DMZ alcanzar los backends solo por 80 y 443. `proxyweb` resuelve
los backends por `/etc/hosts`; los clientes resuelven `frontend` y `balanceo`
por `extra_hosts`, y `servicio`/`www` por `/etc/hosts`.

![Topología del escenario en GNS3](../capturas/pantallazos/01-topologia.png)

**Figura 1.** Proyecto `proxy-web-apache` con todos los nodos en marcha.

# 3. Ejercicio 1: reverse proxy

## 3.1. Sitio virtual en HTTP

Se habilitan `proxy` y `proxy_http` y se publica `frontend.srdsi.lab` en el
puerto 80:

```apache
<VirtualHost *:80>
    ServerName frontend.srdsi.lab
    ProxyRequests Off
    ProxyPreserveHost Off
    ProxyPass / http://backend-1.srdsi.lab/
    ProxyPassReverse / http://backend-1.srdsi.lab/
</VirtualHost>
```

Con `lynx` desde `proxyweb` se obtiene la página de `s_backend-1`:

![lynx en proxyweb](../capturas/pantallazos/02-lynx-proxyweb.png)

**Figura 2.** `proxyweb`: `lynx -dump http://frontend.srdsi.lab/`.

Lo mismo ocurre desde `cliente1`:

![lynx en cliente1](../capturas/pantallazos/03-lynx-cliente1.png)

**Figura 3.** `cliente1`: acceso al frontend antes de TLS.

### ¿Qué máquina responde a los clientes?

El cliente conecta con **`203.0.113.24`**, que es el firewall; el DNAT lo lleva
a **`proxyweb` (`10.0.0.100`)**, y es `proxyweb` quien responde y reenvía la
petición a `s_backend-1`. El backend **no es accesible directamente** desde los
clientes: el firewall solo permite el 80/443 publicado. La evidencia
(`13-quien-responde.txt`) muestra `Connected to frontend.srdsi.lab
(203.0.113.24)`, el `Server: Apache` de la respuesta y el intento directo a
`10.1.1.101` bloqueado.

## 3.2. Cabeceras `X-Forwarded-*`

La captura del enlace `proxyweb`–DMZ muestra la petición del cliente y la que
el proxy reenvía al backend:

![Cabeceras con ProxyPreserveHost Off](../capturas/pantallazos/04-wireshark-off.png)

**Figura 4.** Captura de las dos peticiones con `ProxyPreserveHost Off`.

| Petición | `Host` | `X-Forwarded-For` | `X-Forwarded-Host` | `X-Forwarded-Server` |
| --- | --- | --- | --- | --- |
| Cliente → proxy | `frontend.srdsi.lab` | — | — | — |
| Proxy → backend (`Off`) | `backend-1.srdsi.lab` | `192.0.1.125` | `frontend.srdsi.lab` | `frontend.srdsi.lab` |

## 3.3. ¿Y con `ProxyPreserveHost On`?

Se cambia la directiva, se recarga Apache y se repite la captura:

![Cabeceras con ProxyPreserveHost On](../capturas/pantallazos/05-wireshark-on.png)

**Figura 5.** Captura con `ProxyPreserveHost On`.

| Petición | `Host` | `X-Forwarded-*` |
| --- | --- | --- |
| Proxy → backend (`On`) | `frontend.srdsi.lab` | Iguales (`For: 192.0.1.125`, `Host` y `Server`: `frontend.srdsi.lab`) |

**Cambia el `Host`**: con `On`, el backend recibe el nombre original del
cliente; con `Off`, recibe el suyo. En este escenario el backend responde igual
porque su vhost es el de por defecto; si tuviera un `ServerName` distinto y
filtrara por nombre, `On` podría devolver 404. Al terminar la prueba se deja
`Off`, como en la configuración del enunciado.

## 3.4. TLS

Se habilita `ssl` y se añade el vhost 443 con `SSLProxyEngine On`:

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
    ProxyPreserveHost Off
    ProxyPass / http://backend-1.srdsi.lab/
    ProxyPassReverse / http://backend-1.srdsi.lab/
</VirtualHost>
```

`lynx` en el cliente **no puede validar** el certificado: la imagen no tiene
almacén de CAs ni `update-ca-certificates`. Con `curl` y la CA del laboratorio
la conexión es correcta:

![TLS desde cliente1](../capturas/pantallazos/06-tls-cliente1.png)

**Figura 6.** `lynx` falla por falta de CA; `curl --cacert` valida y devuelve 200.

El certificado es `CN=frontend.srdsi.lab`, emitido por `CA-SRDSI`, **sin SAN**
y válido hasta 2029. El acceso seguro funciona desde `cliente1` y `cliente2`
con `--cacert /tmp/ca.crt` (`18-https-cliente1.txt` y `18-https-cliente2.txt`).

# 4. Ejercicio 2: balanceo de carga

## 4.1. Configuración

Se habilitan `proxy_balancer`, `lbmethod_bybusyness` y `lbmethod_bytraffic` y se
publica `balanceo.srdsi.lab`:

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

La resolución de los tres nombres es correcta y cada backend responde 200
(`20-resolucion.txt`).

## 4.2. Reparto

Doce peticiones desde `cliente1` se reparten **6/3/3**: el `loadfactor=2` del
primer backend se refleja en esta tanda.

![Reparto entre backends](../capturas/pantallazos/07-reparto.png)

**Figura 7.** Reparto real de 12 peticiones.

## 4.3. Gestor de balanceo

![Gestor de balanceo](../capturas/pantallazos/08-gestor.png)

**Figura 8.** `balancer-manager` con los tres miembros en `Ok`.

El gestor muestra, por miembro: URL, `Route`/`RouteRedir`, **Factor**
(`loadfactor`), **Set** (estado forzado), **Status** (`Init`, `Ok`/`Err`),
**Elected** (veces elegido), **Busy** (peticiones en curso) y contadores
`Load`/`To`/`From`. La cabecera indica `Method bybusyness`, `MaxMembers 3` y
`DisableFailover Off`.

### ¿Qué ocurre si un backend deja de estar activo?

Se detiene Apache en `s_backend-1`: el puerto 80 se cierra y las seis
peticiones siguientes devuelven **200** servidas por `backend-2` y
`backend-3`. **No hay 503 mientras quede algún miembro disponible**: el
balanceador hace *failover*.

![Backend caído](../capturas/pantallazos/09-caido.png)

**Figura 9.** `s_backend-1` detenido; responden `TWO` y `THREE`.

El gestor marca el miembro como **`Init Err`**:

![Gestor con un miembro caído](../capturas/pantallazos/10-gestor-err.png)

**Figura 10.** `backend-1` en `Init Err`; los demás siguen `Ok`.

### ¿Se incorpora al gestor una vez recuperado?

Sí. Se reinicia Apache a las 15:44:07; el gestor sigue mostrando `Err` durante
al menos 90 s (hasta 15:45:40), porque el miembro no se reintenta hasta que
pasa el `retry` y llega una petición. Tras esa petición vuelve a `Ok` y recibe
tráfico (`24-recuperacion.txt`). Es decir: **no basta con arrancar el
servicio**, hay que esperar el `retry` (60 s por defecto) y que entre una
petición.

### ¿Existe configuración para controlar esa situación?

- `retry=N` en el `BalancerMember` (o `ProxySet`) ajusta los segundos antes de
  reintentar un miembro caído.
- `status=+H` lo marca como *hot standby*: solo recibe tráfico si los activos
  fallan.
- `timeout=N` y `failonstatus` controlan cuándo se considera caído.
- Desde el propio gestor se puede **Disable/Enable** un miembro y cambiar su
  factor; los cambios no persisten al reiniciar Apache.

### ¿Cómo se restringe el acceso al gestor?

Con `Require ip 192.0.1.0/24` en `<Location /gestor-balanceo>`: `cliente1`
(192.0.1.125) obtiene **200** y `cliente2` (192.0.2.125) **403**. Alternativas:
autenticación básica, permitir solo `127.0.0.1`, o publicar el gestor en otro
puerto no accesible desde fuera.

# 5. Ejercicio 3: enmascarar una URL

El sitio origen se crea en `proxyweb` (paso 2 del enunciado), con `Listen 8080`
y `DocumentRoot /var/www/sitio-8080`; `servicio.srdsi.lab` hace de proxy hacia
él:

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

Desde `proxyweb`, el origen responde:

![Origen en proxyweb:8080](../capturas/pantallazos/11-origen-proxyweb.png)

**Figura 11.** `www.srdsi.lab:8080` en la propia `proxyweb`.

Desde `cliente1`, el nombre enmascarado devuelve el mismo contenido:

![Servicio desde cliente1](../capturas/pantallazos/12-servicio-cliente1.png)

**Figura 12.** `servicio.srdsi.lab` desde el cliente.

Y el puerto real **no es accesible desde el exterior**, porque el firewall solo
publica 80 y 443:

![8080 bloqueado desde cliente1](../capturas/pantallazos/13-8080-bloqueado.png)

**Figura 13.** `cliente1` no alcanza `www.srdsi.lab:8080`.

La captura de Wireshark del acceso a `servicio.srdsi.lab` muestra la petición
con `Host: servicio.srdsi.lab`:

![Wireshark del acceso enmascarado](../capturas/pantallazos/14-wireshark-servicio.png)

**Figura 14.** Captura del acceso enmascarado.

# 6. Resultados

| Prueba | Resultado |
| --- | --- |
| `lynx` en `proxyweb` a `frontend` (HTTP) | 200, `BACKEND ONE` |
| `lynx` en `cliente1` y `cliente2` a `frontend` | 200, `BACKEND ONE` |
| Cliente directo a `10.1.1.101` | bloqueado por el firewall |
| Cabeceras con `ProxyPreserveHost Off` | `Host: backend-1`, `X-Forwarded-*` presentes |
| Cabeceras con `ProxyPreserveHost On` | `Host: frontend.srdsi.lab` |
| `lynx https` en el cliente | falla: no hay almacén de CAs |
| `curl --cacert` al frontend | 200 y certificado válido |
| Resolución de los backends en `proxyweb` | correcta (101, 102, 103) |
| 12 peticiones a `balanceo` | 6/3/3 |
| Gestor desde `cliente1` / `cliente2` | 200 / 403 |
| Backend detenido | failover a los otros dos, sin 503 |
| Backend reiniciado | `Err` hasta pasar `retry`; luego `Ok` y recibe tráfico |
| `www.srdsi.lab:8080` en `proxyweb` | 200 |
| `servicio.srdsi.lab` desde `cliente1` | 200, mismo contenido |
| `www.srdsi.lab:8080` desde `cliente1` | bloqueado (timeout) |

# 7. Problemas encontrados

- **Certificado sin SAN**: válido por CN, pero sin `subjectAltName`; además la
  imagen de los clientes no trae almacén de CAs, así que `lynx` no puede
  validarlo. Se usa `curl --cacert`.
- **`ProxyPreserveHost On`** cambia el `Host` del backend; un vhost estricto
  podría devolver 404.
- **`bybusyness`** no garantiza el reparto proporcional: la primera tanda de la
  sesión dio 5/0/5 y otra 5/3/3; la tanda final dio 6/3/3.
- **Reincorporación tras caída**: el miembro no vuelve hasta que pasa `retry` y
  entra una petición; el gestor lo muestra `Err` mientras tanto.
- **`lynx` no sirve para HTTPS** en estas imágenes; sí para HTTP.
- Los contenedores no traen `dumpcap`/`tcpdump`; la captura se hace con la API
  de GNS3 y `tshark` en el anfitrión.
- `gns3/webterm:latest` no existe en la VM: `cliente1` usa `iptermplus:latest`
  solo en la copia extraída dentro de la VM.

# 8. Conclusiones

Los tres ejercicios funcionan como plantea el enunciado: el proxy inverso
oculta al backend y añade trazabilidad, TLS protege el acceso, el balanceador
reparte y hace failover, y el enmascarado oculta la URL y el puerto reales.
También quedan a la vista las limitaciones: el reparto depende del algoritmo y
del estado de las conexiones, el certificado sin SAN obliga a importar la CA, y
el balanceador no reintenta un miembro hasta que pasa el `retry`.

# 9. Tiempo dedicado

Tiempo efectivo medido con `date -Iseconds` (`horas.txt`). La práctica se
realizó primero y se repitió en el orden exacto del enunciado; se suman ambos
pasos:

| Tarea | Tiempo | Responsable |
| --- | ---: | --- |
| Teoría 4.3 y publicación | 2 min | Jorge |
| Infraestructura y puesta en marcha | 14 min | Jon |
| Ejercicio 1: HTTP, cabeceras y TLS | 12 min | Jorge |
| Ejercicio 2: balanceo y gestor | 24 min | Jon |
| Ejercicio 3: enmascarado | 3 min | Jorge |
| Repetición ordenada del ejercicio 1 | 7 min | Jorge |
| Repetición ordenada del ejercicio 2 | 4 min | Jon |
| Repetición ordenada del ejercicio 3 | 3 min | Jorge |
| **Total** | **1 h 9 min** | **Jorge 27 min · Jon 42 min** |

# Anexo A: configuraciones

- `configs/proxyweb/frontend-http.conf` (HTTP, con `ProxyPreserveHost Off`)
- `configs/proxyweb/frontend-tls.conf` (HTTP→HTTPS y 443)
- `configs/proxyweb/balanceo.conf`
- `configs/proxyweb/servicio.conf`
- `configs/proxyweb/sitio-8080.conf`
- `configs/proxyweb/ports.conf.extra`
- `configs/proxyweb/hosts.extra`
- `configs/clientes/hosts.extra`

# Anexo B: evidencias

- `../capturas/pantallazos/`: figuras 1–14.
- `../capturas/ej1-cabeceras-off.pcap` y `ej1-cabeceras-on.pcap`.
- `../capturas/ej3-servicio.pcap`.
- `../resultados/10-lynx-proxyweb.txt` … `13-quien-responde.txt`.
- `../resultados/14-cabeceras-off.txt` y `15-cabeceras-on.txt`.
- `../resultados/16-lynx-https-c1.txt`, `17-lynx-https-c2.txt` y `18-https-*.txt`.
- `../resultados/20-resolucion.txt`, `21-reparto.txt` y `22-gestor.txt`.
- `../resultados/23-caida.txt` y `24-recuperacion.txt`.
- `../resultados/30-ej3.txt`, `31-idempotencia.txt` y `32-todo.txt`.
