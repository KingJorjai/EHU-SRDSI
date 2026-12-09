# Apache como proxy

Actividad de **proxy inverso, balanceo de carga y enmascarado de URL** con Apache sobre una red con DMZ, siguiendo el enunciado en su orden: primero el proxy en HTTP, después las cabeceras, TLS, el balanceo y el enmascarado.

[:material-file-pdf-box: Enunciado de la actividad (PDF)](../../assets/pdf/lab-proxy-actividad.pdf){ .md-button }
[:material-file-pdf-box: Informe completo (PDF)](../../assets/pdf/informe-proxy.pdf){ .md-button }

!!! success "Ejecutada en la VM y verificada"
    La actividad se ha resuelto en la VM `SRDSI-Debian11-GNS3` con GNS3 2.2.27, Docker 20.10.11 y Apache 2.4.10. Toda la puesta en marcha, la aplicación de la configuración y las comprobaciones requieren esa VM.

## Entorno de trabajo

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

El firewall publica 80 y 443 de `203.0.113.24` hacia `proxyweb` y permite a la DMZ alcanzar los backends solo por 80 y 443.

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

La configuración se aplica con `scripts/setup-proxy.sh`:

- `ej1http`: proxy inverso en HTTP (pasos 1–8).
- `ej1tls`: añade el vhost 443 y la redirección (paso 10).
- `ej2`: balanceo y gestor.
- `ej3`: sitio origen y enmascarado.
- `todo`: todo lo anterior.

!!! warning "Imagen de `cliente1`"
    El proyecto original usa `gns3/webterm:latest`, que no está en la VM. En la copia extraída dentro de la VM se sustituye por `iptermplus:latest`; el tar del repositorio queda intacto ([`01-imagenes.txt`](../../assets/resultados/proxy/01-imagenes.txt)).

## Ejercicio 1: reverse proxy

### Sitio virtual en HTTP

```apache
<VirtualHost *:80>
    ServerName frontend.srdsi.lab
    ProxyRequests Off
    ProxyPreserveHost Off
    ProxyPass / http://backend-1.srdsi.lab/
    ProxyPassReverse / http://backend-1.srdsi.lab/
</VirtualHost>
```

`lynx` en `proxyweb` y en `cliente1` obtiene la página de `s_backend-1`:

![lynx en proxyweb](../../assets/capturas/lab-proxy/pantallazos/02-lynx-proxyweb.png)

**Figura 2.** `proxyweb`: `lynx -dump http://frontend.srdsi.lab/`.

![lynx en cliente1](../../assets/capturas/lab-proxy/pantallazos/03-lynx-cliente1.png)

**Figura 3.** `cliente1`: acceso al frontend antes de TLS.

!!! question "¿Qué máquina responde a los clientes?"
    El cliente conecta con `203.0.113.24` (el firewall), el DNAT lo lleva a `proxyweb` (`10.0.0.100`) y es `proxyweb` quien responde y reenvía a `s_backend-1`. El backend no es accesible directamente desde los clientes; el intento a `10.1.1.101` queda bloqueado ([`13-quien-responde.txt`](../../assets/resultados/proxy/13-quien-responde.txt)).

### Cabeceras `X-Forwarded-*`

![Cabeceras con ProxyPreserveHost Off](../../assets/capturas/lab-proxy/pantallazos/04-wireshark-off.png)

**Figura 4.** Captura de las dos peticiones con `ProxyPreserveHost Off`.

| Petición | `Host` | `X-Forwarded-For` | `X-Forwarded-Host` | `X-Forwarded-Server` |
| --- | --- | --- | --- | --- |
| Cliente → proxy | `frontend.srdsi.lab` | — | — | — |
| Proxy → backend (`Off`) | `backend-1.srdsi.lab` | `192.0.1.125` | `frontend.srdsi.lab` | `frontend.srdsi.lab` |

### ¿Y con `ProxyPreserveHost On`?

![Cabeceras con ProxyPreserveHost On](../../assets/capturas/lab-proxy/pantallazos/05-wireshark-on.png)

**Figura 5.** Captura con `ProxyPreserveHost On`.

Con `On`, el backend recibe `Host: frontend.srdsi.lab`; con `Off`, su propio nombre. Aquí responde igual porque su vhost es el de por defecto, pero un backend que filtrara por nombre podría devolver 404. La directiva se deja en `Off`, como en la configuración del enunciado.

### TLS

Se habilita `ssl`, se añade el vhost 443 con `SSLProxyEngine On` y la redirección 80→443.

![TLS desde cliente1](../../assets/capturas/lab-proxy/pantallazos/06-tls-cliente1.png)

**Figura 6.** `lynx` falla por falta de CA; `curl --cacert` valida y devuelve 200.

!!! warning "Certificado sin SAN y sin almacén de CAs"
    `proxy.crt` es `CN=frontend.srdsi.lab`, emitido por `CA-SRDSI`, **sin SAN**. La imagen de los clientes no trae `update-ca-certificates`, así que `lynx` no puede validarlo. Con `curl --cacert` el acceso seguro funciona desde `cliente1` y `cliente2`.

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

Doce peticiones desde `cliente1` se reparten **6/3/3**:

![Reparto entre backends](../../assets/capturas/lab-proxy/pantallazos/07-reparto.png)

**Figura 7.** Reparto real de 12 peticiones.

![Gestor de balanceo](../../assets/capturas/lab-proxy/pantallazos/08-gestor.png)

**Figura 8.** `balancer-manager` con los tres miembros en `Ok`.

El gestor muestra por miembro: URL, `Route`, **Factor** (`loadfactor`), **Set**, **Status** (`Init Ok`/`Err`), **Elected**, **Busy** y contadores `Load`/`To`/`From`; arriba, `Method bybusyness`, `MaxMembers` y `DisableFailover`.

!!! question "¿Qué ocurre si un backend deja de estar activo?"
    Se detiene Apache en `s_backend-1`: el puerto 80 se cierra y las peticiones siguen devolviendo **200** desde `backend-2` y `backend-3`. **No hay 503 mientras quede algún miembro disponible**: hay *failover*.

![Backend caído](../../assets/capturas/lab-proxy/pantallazos/09-caido.png)

**Figura 9.** `s_backend-1` detenido; responden `TWO` y `THREE`.

![Gestor con un miembro caído](../../assets/capturas/lab-proxy/pantallazos/10-gestor-err.png)

**Figura 10.** `backend-1` en `Init Err`; los demás siguen `Ok`.

!!! question "¿Se incorpora al gestor una vez recuperado?"
    Sí, pero **no basta con arrancar el servicio**: el miembro sigue en `Err` hasta que pasa el `retry` (60 s por defecto) y entra una petición. En la prueba, tras reiniciar a las 15:44:07 siguió en `Err` hasta las 15:45:40; después volvió a `Ok` y recibió tráfico ([`24-recuperacion.txt`](../../assets/resultados/proxy/24-recuperacion.txt)).

!!! question "¿Existe configuración para controlarlo?"
    `retry=N` ajusta los segundos antes de reintentar; `status=+H` lo deja como *hot standby*; `timeout` y `failonstatus` deciden cuándo se considera caído; y desde el gestor se puede **Disable/Enable** y cambiar el factor (no persiste al reiniciar Apache).

!!! question "¿Cómo se restringe el acceso al gestor?"
    Con `Require ip 192.0.1.0/24`: `200` desde `cliente1` y `403` desde `cliente2`. Alternativas: autenticación básica, permitir solo `127.0.0.1` o servirlo en otro puerto no publicado.

## Ejercicio 3: enmascarar una URL

El sitio origen se crea en `proxyweb` (paso 2 del enunciado), con `Listen 8080`, y `servicio.srdsi.lab` hace de proxy hacia él.

![Origen en proxyweb:8080](../../assets/capturas/lab-proxy/pantallazos/11-origen-proxyweb.png)

**Figura 11.** `www.srdsi.lab:8080` en la propia `proxyweb`.

![Servicio desde cliente1](../../assets/capturas/lab-proxy/pantallazos/12-servicio-cliente1.png)

**Figura 12.** `servicio.srdsi.lab` desde el cliente.

![8080 bloqueado desde cliente1](../../assets/capturas/lab-proxy/pantallazos/13-8080-bloqueado.png)

**Figura 13.** `cliente1` no alcanza el 8080: el firewall solo publica 80/443.

![Wireshark del acceso enmascarado](../../assets/capturas/lab-proxy/pantallazos/14-wireshark-servicio.png)

**Figura 14.** Captura del acceso con `Host: servicio.srdsi.lab`.

## Resultados

| Prueba | Resultado |
| --- | --- |
| `lynx` a `frontend` en `proxyweb`, `cliente1` y `cliente2` | 200, `BACKEND ONE` |
| Cliente directo a `10.1.1.101` | bloqueado |
| `ProxyPreserveHost Off` / `On` | `Host: backend-1` / `Host: frontend` |
| `lynx https` / `curl --cacert` | falla / 200 y certificado válido |
| 12 peticiones a `balanceo` | 6/3/3 |
| Gestor `cliente1` / `cliente2` | 200 / 403 |
| Backend detenido / reiniciado | failover sin 503 / `Err` hasta `retry`, luego `Ok` |
| `www.srdsi.lab:8080` en `proxyweb` / desde `cliente1` | 200 / bloqueado |
| `servicio.srdsi.lab` desde `cliente1` | 200 |

## Problemas encontrados

- **Certificado sin SAN** y sin almacén de CAs en los clientes: `lynx` no valida HTTPS; se usa `curl --cacert`.
- **`ProxyPreserveHost On`** cambia el `Host` del backend; un vhost estricto podría devolver 404.
- **`bybusyness` no garantiza el reparto**: en la sesión se vieron tandas 5/0/5, 5/3/3 y 6/3/3.
- **Reincorporación tras caída**: hace falta esperar el `retry` y que entre una petición.
- **Sin `dumpcap`/`tcpdump` en los contenedores**: captura por la API de GNS3 y `tshark` en el anfitrión.
- **`gns3/webterm` ausente**: sustitución por `iptermplus` solo dentro de la VM.

## Scripts y evidencias

- [Configuraciones](../../assets/config/proxy/proxyweb/frontend-http.conf) (`frontend-http`, `frontend-tls`, `balanceo`, `servicio`, `sitio-8080`).
- [Script de aplicación](../../assets/scripts/proxy/setup-proxy.sh), [ejecución en nodos](../../assets/scripts/proxy/nodo.sh) y [captura GNS3](../../assets/scripts/proxy/capturar-gns3.py).
- [Resultados](../../assets/resultados/proxy/21-reparto.txt): cabeceras, reparto, gestor, caída, recuperación, pruebas del 8080 e idempotencia.
- [Capturas](../../assets/capturas/lab-proxy/pantallazos/01-topologia.png): figuras y pcaps.
- [Recuperación del backend](../../assets/resultados/proxy/24-recuperacion.txt).

## Entrega

- Soluciones documentadas de los tres ejercicios, con capturas y respuestas a las cuestiones.
- Configuración reproducible y proyecto GNS3 sin modificar.
- Tiempo dedicado: **1 h 9 min** (medido por fase, incluye la repetición ordenada).

## Teoría relacionada

- [Servidores proxy](../teoria/proxy.md): proxy directo e inverso, caché, tipos y jerarquías.
- [Firewalls](../teoria/firewalls.md): DMZ, publicación de servicios y filtrado.
