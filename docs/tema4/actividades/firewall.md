# Actividad firewall con iptables

Práctica de cortafuegos sobre una red con **LAN, DMZ, Internet y sucursal remota**. Se estudian las reglas de filtrado y traducción de direcciones con **Netfilter/iptables** y se analiza el tráfico con `tcpdump`/Wireshark.

[:material-file-pdf-box: Enunciado de la actividad (PDF)](../../assets/pdf/lab-firewall-actividad.pdf){ .md-button }

!!! warning "Requiere la VM y GNS3"
    La actividad se ejecuta en la VM Debian con **GNS3**, el contenedor `iptermlog.tar.gz` y el proyecto `srdsi-firewall`. En este repositorio **no se han ejecutado** los ejercicios: no hay capturas ni resultados propios. Los pasos que dependen de ese entorno están marcados como **VM**.

## Entorno de trabajo

El escenario representa una entidad con una red local conectada a Internet mediante un **firewall de tres interfaces** (*triple-homed*) con una **DMZ**. También hay una red local en una sucursal remota. Para simplificar, cada red tiene una única máquina con el servicio web (**lighttpd**).

| Elemento | Detalle |
| --- | --- |
| Firewall `FW` | Tres interfaces. La única dirección pública de la LAN es la de `eth0`; `eth1` mira a la LAN. |
| DMZ | Servidor web en `10.10.10.30`, publicado como `http://203.0.113.10`. |
| Servidores web | Tres en total, uno por red; se personaliza su `index.html`. |
| Ficheros de trabajo | En `/root` de `FW`: `fw-rules.sh` y `fw-ejerc2.txt` … `fw-ejerc8.txt`. |

!!! note "Nombres e IP"
    El escenario incluye en `/etc/hosts` la resolución de los nombres de los PC y de las páginas web para no depender de DNS. En una red real, una máquina con IP privada no sería accesible directamente desde Internet.

## Puesta en marcha

**VM**. Carga el contenedor y abre el proyecto:

```bash
docker load < iptermlog.tar.gz
tar xvzf srdsi-firewall.tar.gz -C /ruta/destino
```

!!! note "Formato del contenedor"
    `iptermlog.tar.gz` es un **tar de imagen Docker** sin compresión adicional (imagen `iptermlog:latest`). `gzip -t` falla, pero `docker load` lo acepta igualmente.

Lanza GNS3 **sin actualizar**, abre el proyecto `srdsi-firewall`, arranca todos los dispositivos y abre las consolas de los PC y del cortafuegos `FW`.

Antes de empezar, personaliza `/var/www/html/index.html` en los tres servidores web para que incluya el nombre del grupo.

## Política general

1. Permitir accesos desde Internet y desde la red local a los servidores de la **DMZ**.
2. No permitir el acceso a los servidores de la **red local** salvo desde la propia red.
3. Permitir el acceso a Internet a los servidores de la red local.
4. No permitir que los servidores de la DMZ establezcan conexiones…

!!! note "Enunciado incompleto"
    El PDF corta la condición 4 después de «establecer conexiones». En la práctica se interpreta como restringir las conexiones salientes de la DMZ a lo imprescindible, pero conviene confirmarlo con el profesorado.

## Ejercicios

### 1. Puesta en marcha sin control de accesos

Todos los equipos tienen su configuración IP y `FW` tiene el encaminamiento activado, pero sin reglas de filtrado ni traducción.

```bash
# En FW
sh ./fw-rules.sh
```

**VM**. Comprueba:

- Interfaces y rutas en los PC y en `FW`: `ifconfig`, `route -n`.
- Conectividad entre PC: `ping` y `traceroute -I`.
- Acceso web desde la LAN: `wget http://servidor-web --connect-timeout=10` o `lynx http://servidor-web`.
- Otros puertos TCP/UDP con `nc` (por ejemplo, `netcat -zv servidor 20-25`).
- Tráfico con `tcpdump -i <interfaz>` o Wireshark.

### 2. Primer bloque de reglas

Añade el contenido de `fw-ejerc2.txt` a `fw-rules.sh` en la posición indicada, recarga y explica **qué cambia** en el comportamiento del firewall. Compruébalo.

### 3. Reglas de ping

Añade `fw-ejerc3.txt` y analiza:

- Las dos primeras reglas permiten hacer `ping` al propio firewall por `eth1` desde la LAN.
- ¿Qué hacen las otras dos?
- ¿Qué cadena hay que modificar para permitir `ping` de la LAN a la DMZ? Modifícala y pruébala.
- ¿Hace falta alguna regla más para el `ping`?

### 4. Nuevo bloque de reglas

Añade `fw-ejerc4.txt`, deduce su finalidad y verifica la respuesta.

### 5. NAT entre la LAN y la DMZ

**VM**. Comprueba primero que las direcciones de la LAN son visibles en la DMZ (captura con `tcpdump`/Wireshark), aplica la traducción y constata que ya no lo son. Consulta la tabla NAT:

```bash
iptables -t nat -L -n -v
```

### 6. Salida de la LAN a Internet

Añade reglas para que los equipos de la LAN solo puedan hacer `ping` y acceder a servidores web de Internet, aplica la traducción de la dirección de origen y verifica las conexiones:

```bash
conntrack -L
```

### 7. Publicación del servidor web de la DMZ

El servidor debe ser accesible como `http://203.0.113.10` mediante traducción de dirección y puerto. Añade las reglas de `fw-ejerc7.txt`, prueba desde el PC de la LAN externa y después añade el filtrado necesario.

Un DNAT equivalente, a modo de ejemplo, sería:

```bash
iptables -t nat -A PREROUTING -i eth0 -d 203.0.113.10 -p tcp --dport 80 \
  -j DNAT --to-destination 10.10.10.30:80
```

Sin una regla de `FORWARD` que permita el tráfico hacia la DMZ, el DNAT por sí solo no basta. Analiza con `tcpdump`/Wireshark las tramas de antes y después de añadir el filtrado.

### 8. Bloquear el acceso directo a la IP privada

El servidor de la DMZ debe ser público por `203.0.113.10`, pero **no** directamente por su dirección privada `10.10.10.30` desde Internet. Añade las reglas de `fw-ejerc8.txt` y vuelve a probar.

!!! tip "Detalle de Netfilter"
    En `FORWARD` el paquete ya ha pasado por el DNAT de `PREROUTING`, así que la dirección de destino es la privada tanto en el acceso legítimo como en el directo. Para distinguirlos se usa el estado de *conntrack*, por ejemplo `-m conntrack --ctstate DNAT`. El fichero del enunciado ya tiene en cuenta esta diferencia.

### 9. Registro de accesos no permitidos

Añade reglas `LOG` con un prefijo descriptivo y un comentario. Para recibir los registros en `/var/log/messages` desde GNS3:

```bash
sudo sysctl -w net.netfilter.nf_log_all_netns=1
```

Ejemplo de regla de registro:

```bash
iptables -A FORWARD -j LOG --log-prefix "FW-DROP: " --log-level 4
```

### 10. Opcional: bloquear patrones de ataque

Propón reglas para descartar paquetes asociados a intentos de ataque (por ejemplo, tráfico inválido, escaneos o floods) y justifica cada una.

## Entrega

- Soluciones documentadas de cada ejercicio, con pantallazos y capturas de Wireshark.
- Análisis de los resultados obtenidos.
- **Script completo** del firewall.
- Tiempo dedicado a la actividad.

!!! note "Estado en este repositorio"
    Pendiente de ejecución en la VM. Cuando se complete, las capturas y los resultados se publicarán aquí y en [PDFs originales](../../recursos/pdfs.md).

## Teoría relacionada

- [Firewalls](../teoria/firewalls.md): tipos de filtrado, topologías y recomendaciones.
- [Introducción a la seguridad operacional](../teoria/seguridad-operacional.md): mecanismos y defensa en profundidad.
