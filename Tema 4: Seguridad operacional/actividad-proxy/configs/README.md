# Configuraciones de la actividad de proxy

El proyecto GNS3 se publica **sin modificar** en `../infra/proxy-web-apache.tar.gz`.
Todo lo que se aplica en los nodos vive aquí y se instala con
`../scripts/setup-proxy.sh`.

| Nodo | Fichero | Destino en el nodo |
| --- | --- | --- |
| `proxyweb` | `proxyweb/frontend-http.conf` | `frontend.conf` (fase HTTP) |
| `proxyweb` | `proxyweb/frontend-tls.conf` | `frontend.conf` (fase TLS) |
| `proxyweb` | `proxyweb/balanceo.conf` | `/etc/apache2/sites-available/balanceo.conf` |
| `proxyweb` | `proxyweb/servicio.conf` | `/etc/apache2/sites-available/servicio.conf` |
| `proxyweb` | `proxyweb/sitio-8080.conf` | `/etc/apache2/sites-available/sitio-8080.conf` |
| `proxyweb` | `proxyweb/ports.conf.extra` | se añade a `/etc/apache2/ports.conf` |
| `proxyweb` | `proxyweb/hosts.extra` | se añade a `/etc/hosts` |
| `cliente1`, `cliente2` | `clientes/hosts.extra` | se añade a `/etc/hosts` |

Los ficheros `.extra` son **fragmentos**: `setup-proxy.sh` añade cada línea solo
si no existe ya, de modo que reaplicar la configuración no duplica entradas y
restaura lo perdido al reiniciar un nodo.

## Por qué se inyectan nombres

El proyecto original resuelve en los clientes `frontend.srdsi.lab` y
`balanceo.srdsi.lab` (por `extra_hosts` de GNS3), pero **no** `servicio.srdsi.lab`
ni `www.srdsi.lab`. En lugar de editar el proyecto, los scripts los añaden en
`/etc/hosts`:

- `www.srdsi.lab` → `127.0.0.1` en `proxyweb` (el sitio origen del ejercicio 3).
- `servicio.srdsi.lab` y `www.srdsi.lab` → `203.0.113.24` en los clientes
  (`servicio` para el acceso enmascarado; `www` solo para la prueba negativa del
  puerto 8080).

## Certificado

`proxyweb` ya trae `/etc/apache2/certificados/{proxy.crt,proxy.key,ca-root.crt}`.
`proxy.crt` es `CN=frontend.srdsi.lab`, **sin SAN**, emitido por `CA-SRDSI`; se
usa tal cual y se valida con `curl --cacert`. No se reemite.
