# Apache como proxy

Actividad de **proxy inverso, balanceo de carga y enmascarado de URL** con Apache sobre una red con DMZ. Se configura `proxyweb` como intermediario de los servidores web internos, se analizan las cabeceras que añade el proxy y se comprueba el comportamiento real del balanceador.

[:material-file-pdf-box: Enunciado de la actividad (PDF)](../../assets/pdf/lab-proxy-actividad.pdf){ .md-button }
[:material-file-pdf-box: Informe completo (PDF)](../../assets/pdf/informe-proxy.pdf){ .md-button }

!!! success "Ejecutada en la VM y verificada"
    La actividad se ha resuelto en la VM `SRDSI-Debian11-GNS3` con GNS3 2.2.27, Docker 20.10.11 y Apache 2.4.10. Las capturas y los resultados son reales; toda la puesta en marcha, la aplicación de la configuración y las comprobaciones requieren esa VM.

## Entorno de trabajo

El escenario tiene un firewall de tres patas, una DMZ con el proxy, una LAN con tres servidores web y dos clientes que llegan desde Internet simulado.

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

El firewall publica los puertos 80 y 443 de `203.0.113.24` hacia `proxyweb` con DNAT y permite a la DMZ alcanzar los backends solo por 80 y 443.

![Topología del escenario en GNS3](../../assets/capturas/lab-proxy/pantallazos/01-topologia.png)

**Figura 1.** Proyecto `proxy-web-apache` con todos los nodos en marcha.

## Puesta en marcha

**VM**. Carga el contenedor, abre el proyecto y arranca los nodos:

```bash
docker load < iptermlog.tar.gz
tar xzf proxy-web-apache.tar.gz -C ~/GNS3/projects
python3 -m gns3server --local --config /tmp/gns3_server_headless.conf --daemon
curl -X POST http://localhost:3080/v2/projects/load \
  -H "Content-Type: application/json" \
  -d '{"path":"/home/user1/GNS3/projects/proxy-web-apache/proxy-web-apache.gns3"}'
```

La configuración se aplica con `scripts/setup-proxy.sh`, que copia los vhosts a `proxyweb`, habilita módulos y sitios, añade las entradas de `/etc/hosts` que el proyecto no trae y recarga Apache. El proyecto GNS3 **no se modifica**.

!!! warning "Imagen de `cliente1`"
    El proyecto original usa `gns3/webterm:latest` para `cliente1`, que no está en la VM. En la copia extraída dentro de la VM se sustituye por `iptermplus:latest` (solo ahí; el tar del repositorio queda intacto). Queda anotado en [`01-imagenes.txt`](../../assets/resultados/proxy/01-imagenes.txt).

!!! note "Nombres e IP"
    `frontend.srdsi.lab` y `balanceo.srdsi.lab` vienen resueltos en los clientes; `servicio.srdsi.lab` y `www.srdsi.lab` se añaden desde `configs/clientes/hosts.extra`. `proxyweb` resuelve `frontend` y `balanceo` a `127.0.0.1` para las comprobaciones locales.

## Ejercicio 1: proxy inverso, cabeceras y TLS

Se habilitan `proxy`, `proxy_http`, `ssl` y `socache_shmcb`, y se publica `frontend.srdsi.lab`:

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

`cliente1` recibe el 301 hacia HTTPS y, al seguirlo, la página de `s_backend-1`:

![Acceso desde cliente1](../../assets/capturas/lab-proxy/pantallazos/02-acceso-cliente1.png)

**Figura 2.** `cliente1`: 301 del frontend y 200 con `BACKEND ONE`.

### Cabeceras `X-Forwarded-*`

La captura del enlace `proxyweb`–DMZ muestra la petición del cliente y la que el proxy reenvía al backend:

| Petición | `Host` | `X-Forwarded-For` | `X-Forwarded-Host` | `X-Forwarded-Server` |
| --- | --- | --- | --- | --- |
| Cliente → proxy | `frontend.srdsi.lab` | — | — | — |
| Proxy → backend (`ProxyPreserveHost Off`) | `backend-1.srdsi.lab` | `192.0.1.125` | `frontend.srdsi.lab` | `frontend.srdsi.lab` |
| Proxy → backend (`ProxyPreserveHost On`) | `frontend.srdsi.lab` | `192.0.1.125` | `frontend.srdsi.lab` | `frontend.srdsi.lab` |

Con `ProxyPreserveHost On` el backend recibe el nombre original; con `Off`, el suyo. Aquí responde igual porque su vhost es el de por defecto, pero un backend con `ServerName frontend...` devolvería 404 con `On`.

![Cabeceras en Wireshark](../../assets/capturas/lab-proxy/pantallazos/04-wireshark-cabeceras.png)

**Figura 3.** Salto cliente → proxy y proxy → backend en Wireshark.

### TLS

El certificado del laboratorio es `CN=frontend.srdsi.lab`, emitido por `CA-SRDSI`, **sin SAN**. Con la CA importada, la validación funciona:

```text
* SSL connection using TLSv1.2 / ECDHE-RSA-AES256-GCM-SHA384
* subject: ... CN=frontend.srdsi.lab
* issuer:  ... CN=CA-SRDSI
< HTTP/1.1 200 OK
```

![Validación TLS](../../assets/capturas/lab-proxy/pantallazos/03-tls.png)

**Figura 4.** `curl --cacert` valida el certificado del frontend.

## Ejercicio 2: balanceo de carga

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

En una tanda de 12 peticiones desde `cliente1`, 11 obtuvieron respuesta y se repartieron entre los tres backends (5/3/3); una conexión no obtuvo respuesta. En la tanda de 24 de `resultados/20-reparto.txt` respondieron 22 (2 sin respuesta). El balanceador no reintenta esas conexiones fallidas, y el reparto cambia entre tandas:

![Reparto entre backends](../../assets/capturas/lab-proxy/pantallazos/05-reparto.png)

**Figura 5.** Reparto real de 12 peticiones entre los tres servidores.

!!! warning "El reparto no es proporcional al `loadfactor`"
    Con `bybusyness`, Apache elige por carga instantánea y, con peticiones rápidas, tiende a agrupar. El módulo `lbmethod_byrequests` existe en esta versión pero **no está habilitado** (solo se habilita `bybusyness`, como pide el enunciado); además, un miembro puede quedarse con el contador `Busy` atascado y dejar de recibir peticiones aunque el gestor lo muestre `Ok`.

El gestor muestra los tres miembros, su factor, estado y contadores:

![Gestor de balanceo](../../assets/capturas/lab-proxy/pantallazos/06-gestor.png)

**Figura 6.** `balancer-manager` con los tres miembros en estado `Ok`.

El acceso está restringido a la red de `cliente1`: `200` desde `cliente1` y `403` desde `cliente2`.

### Caída y recuperación de un backend

Al detener Apache en `s_backend-1`, el puerto 80 se cierra y el balanceador **redirige las peticiones a los otros dos**. En la tanda registrada en `resultados/23-backend-caido.txt`, la primera petición no obtuvo respuesta y las demás fueron a `TWO` y `THREE`; no aparece un 503 mientras quede algún miembro disponible:

![Backend caído](../../assets/capturas/lab-proxy/pantallazos/07-caido.png)

**Figura 7.** `s_backend-1` detenido; las peticiones siguen en `TWO` y `THREE`.

El gestor marca el miembro como `Init Err` y, tras reiniciar el servicio, vuelve a `Ok` y recibe tráfico (`resultados/25-gestor-recuperado.txt`). No se ha medido el instante exacto de la recuperación; el `retry` por defecto es de 60 s:

![Gestor con un miembro caído](../../assets/capturas/lab-proxy/pantallazos/08-gestor-caido.png)

**Figura 8.** El gestor marca `Init Err` en `backend-1` mientras los demás están `Ok`.

## Ejercicio 3: enmascarar una URL

El sitio origen se publica en la propia `proxyweb` en el puerto 8080 y el proxy lo expone como `servicio.srdsi.lab`:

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

![Origen y nombre enmascarado](../../assets/capturas/lab-proxy/pantallazos/09-origen-enmascarado.png)

**Figura 9.** El mismo contenido por el origen (`:8080`) y por `servicio.srdsi.lab`.

El puerto 8080 **no** se publica: el firewall solo abre 80 y 443, así que desde `cliente1` el acceso directo falla:

![8080 bloqueado desde el cliente](../../assets/capturas/lab-proxy/pantallazos/10-8080-bloqueado.png)

**Figura 10.** `cliente1` no alcanza `www.srdsi.lab:8080`.

## Problemas encontrados

- **Certificado sin SAN**: algunos navegadores lo rechazan aunque el nombre coincida; `curl --cacert` con la CA del laboratorio valida.
- **`ProxyPreserveHost On`** cambia el `Host` que ve el backend; si filtra por nombre, puede devolver 404.
- **`bybusyness` no reparte proporcionalmente** y puede dejar un miembro fuera de rotación con `Busy` atascado.
- **`lbmethod_byrequests` no está habilitado** (solo `bybusyness`): activarlo requiere `a2enmod lbmethod_byrequests` y reiniciar Apache.
- **Sin `dumpcap`/`tcpdump` en los contenedores**: se usa la captura de enlace de GNS3 y `tshark` en el anfitrión.
- **Reinicio de nodos**: se pierden vhosts, módulos y `/etc/hosts`; `setup-proxy.sh` los restaura.

## Scripts y evidencias

- [Configuraciones](../../assets/config/proxy/proxyweb/frontend.conf): vhosts (`frontend`, `balanceo`, `servicio`, `sitio-8080`), `ports.conf.extra` y `hosts.extra`.
- [Script de aplicación](../../assets/scripts/proxy/setup-proxy.sh), [ejecución en nodos](../../assets/scripts/proxy/nodo.sh) y [captura GNS3](../../assets/scripts/proxy/capturar-gns3.py).
- [Resultados](../../assets/resultados/proxy/10-cabeceras-off.txt): cabeceras, reparto, gestor, backend caído, pruebas del 8080 e idempotencia (mismo directorio).
- [Capturas](../../assets/capturas/lab-proxy/pantallazos/01-topologia.png): figuras y pcaps de las cabeceras (mismo directorio).
- [Recuperación del backend](../../assets/resultados/proxy/25-gestor-recuperado.txt) y [tanda tras la recuperación](../../assets/resultados/proxy/26-recuperado.txt).

## Entrega

- Soluciones documentadas de los tres ejercicios, con capturas y análisis.
- Configuración reproducible y proyecto GNS3 sin modificar.
- Tiempo dedicado: **55 min** (medido por fase).

## Teoría relacionada

- [Servidores proxy](../teoria/proxy.md): proxy directo e inverso, caché, tipos y jerarquías.
- [Firewalls](../teoria/firewalls.md): DMZ, publicación de servicios y filtrado.
