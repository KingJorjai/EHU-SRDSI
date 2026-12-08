# Actividad firewall con iptables

Práctica de cortafuegos sobre una red con **LAN, DMZ, Internet y sucursal remota**. Se estudian las reglas de filtrado y traducción de direcciones con **Netfilter/iptables** y se analiza el tráfico con `tcpdump`/Wireshark.

[:material-file-pdf-box: Enunciado de la actividad (PDF)](../../assets/pdf/lab-firewall-actividad.pdf){ .md-button }
[:material-file-pdf-box: Informe completo (PDF)](../../assets/pdf/informe-firewall.pdf){ .md-button }

!!! success "Ejecutada en la VM y verificada"
    La actividad se ha ejecutado en la VM `SRDSI-Debian11-GNS3` con GNS3 2.2.27, Docker 20.10.11 y `iptables` legacy. Las matrices de conectividad, capturas y logs están enlazados al final de la página.

## Entorno de trabajo

El escenario representa una entidad con una red local conectada a Internet mediante un **firewall de tres interfaces** (*triple-homed*) con una **DMZ**. También hay una red local en una sucursal remota. Para simplificar, cada red tiene una única máquina con servicio web.

| Elemento | Detalle |
| --- | --- |
| Firewall `FW` | `eth0` 203.0.113.10 (Internet), `eth1` 192.168.1.1 (LAN), `eth2` 10.10.10.1 (DMZ). |
| `PC_LAN` | `192.168.1.10/24`, puerta de enlace `192.168.1.1`. |
| `PC_DMZ` | `10.10.10.30/24`, puerta de enlace `10.10.10.1`; se publica como `http://203.0.113.10`. |
| `PC_EXT` | `172.16.0.20/16`, host de Internet simulado. |
| `ISP` | `172.16.0.1/16` y `89.54.0.12/24`. |
| `INTERNET` | `89.54.0.1/24` y `203.0.113.1/24`. |
| Ficheros de trabajo | En `/root` de `FW`: `fw-rules.sh` y `fw-ejerc2.txt` … `fw-ejerc8.txt`. |

![Topología del laboratorio](../../assets/img/lab-firewall/topologia.png)

!!! note "Nombres e IP"
    El escenario incluye en `/etc/hosts` la resolución de los nombres de los PC y de las páginas web para no depender de DNS. En una red real, una máquina con IP privada no sería accesible directamente desde Internet.

!!! note "lighttpd y Apache"
    El enunciado menciona `lighttpd`, pero la imagen `iptermpluswebssh` arranca **Apache 2** en los tres PC. Las pruebas se han hecho contra ese servidor.

## Puesta en marcha

**VM**. Carga el contenedor y abre el proyecto:

```bash
docker load < iptermlog.tar.gz
cd ~/GNS3/projects
tar xzf ~/Images-GNS3/srdsi-firewall.tar.gz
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

## Resultado final

Matriz de conectividad con el script completo:

| Prueba | Resultado |
| --- | --- |
| LAN -> FW (`ping`) | OK |
| DMZ -> FW (`ping`) | OK |
| EXT -> FW (`ping`) | Bloqueado |
| LAN -> DMZ (`ping`) | OK |
| DMZ -> LAN (`ping`) | Bloqueado |
| LAN -> EXT (`ping`) | OK |
| EXT -> LAN (`ping`) | Bloqueado |
| LAN -> DMZ (web) | OK |
| LAN -> EXT (web) | OK |
| EXT -> `10.10.10.30` (web) | Bloqueado |
| EXT -> `203.0.113.10` (web) | OK |
| LAN -> DMZ:22 | Bloqueado |
| LAN -> EXT:22 | Bloqueado |
| LAN -> DMZ:12345 (listener temporal) | Bloqueado |

## Desarrollo gráfico

Capturas tomadas de la pantalla de la VM (`SRDSI-Debian11-GNS3`) durante la ejecución. Haz clic en cualquiera para ampliarla.

![Topología del escenario en GNS3](../../assets/capturas/lab-firewall/pantallazos/01-topologia-gns3-crop.png)

**Figura 1.** Topología del escenario en GNS3 con todos los nodos arrancados: firewall, PC, encaminadores y switches en verde.

![Reglas de filtrado del firewall](../../assets/capturas/lab-firewall/pantallazos/02-fw-filtrado.png)

**Figura 2.** Cadenas `FORWARD`, `INPUT` y `OUTPUT` del firewall con la política `DROP` y los contadores de las reglas.

![Reglas NAT del firewall](../../assets/capturas/lab-firewall/pantallazos/03-fw-nat.png)

**Figura 3.** Tablas `nat`: DNAT del servidor web, bloqueo de direcciones privadas y SNAT de la LAN.

![Pruebas web desde la LAN y desde Internet](../../assets/capturas/lab-firewall/pantallazos/04-pruebas-web.png)

**Figura 4.** `ping` y acceso web de la LAN a la DMZ, acceso público desde Internet y bloqueo del acceso directo a `10.10.10.30`.

![Captura de tráfico con SNAT](../../assets/capturas/lab-firewall/pantallazos/05-captura-snat.png)

**Figura 5.** `tcpdump` en `PC_DMZ`: la conexión de la LAN llega con origen `10.10.10.1` por el SNAT.

![Vista de Wireshark del DNAT](../../assets/capturas/lab-firewall/pantallazos/07-wireshark-dnat.png)

**Figura 6.** Wireshark sobre la captura del acceso público: `172.16.0.20` se conecta a `10.10.10.30:80` tras el DNAT.

![Flujo HTTP completo en Wireshark](../../assets/capturas/lab-firewall/pantallazos/08-wireshark-http.png)

**Figura 7.** *Seguir flujo TCP*: petición a `Host: 203.0.113.10`, respuesta `200 OK` de Apache y HTML con el nombre del grupo. La vista ASCII de Wireshark muestra las vocales acentuadas como puntos; el nombre completo se ve en la Figura 4.

![Registro de descartes](../../assets/capturas/lab-firewall/pantallazos/06-registro-descartes.png)

**Figura 8.** `dmesg` del firewall con los descartes `INPUT DROPPED` y `FORWARD DROPPED`. Las mismas entradas se escriben en `/var/log/messages`.

![Prueba de anti-spoofing con origen suplantado](../../assets/capturas/lab-firewall/pantallazos/09-anti-spoofing.png)

**Figura 9.** Prueba con origen suplantado `192.168.1.10` hacia `8.8.8.8`: el firewall descarta los paquetes y los registra como `FORWARD DROPPED`.

## Ejercicios

### 1. Puesta en marcha sin control de accesos

Sin reglas, el firewall encamina todo: la LAN, la DMZ y el host de Internet se comunican entre sí y la web funciona en las tres redes. El acceso a `http://203.0.113.10` falla porque todavía no hay DNAT y el firewall no ejecuta un servidor web. Los puertos 22 fallan porque no hay servicio SSH, no por el filtrado.

Para comprobar el filtrado de puertos se levantó un listener temporal en `PC_DMZ`:

```bash
# En PC_DMZ
while true; do nc -l -p 12345 >/dev/null 2>&1; done &

# En PC_LAN: funciona sin reglas
nc -z -w 2 10.10.10.30 12345
```

### 2. Primer bloque de reglas

`fw-ejerc2.txt` establece las políticas `INPUT`, `OUTPUT` y `FORWARD` a `DROP` y permite solo el tráfico local del firewall. El efecto es que **todo** deja de funcionar: los PC no se ven entre sí ni pueden hacer `ping` al firewall. El firewall tampoco puede iniciar un `ping` a los PC, porque las respuestas se descartan en `INPUT`.

### 3. Reglas de ping

Las dos primeras reglas de `fw-ejerc3.txt` permiten el `ping` de la LAN al firewall (`echo-request` en `INPUT` y `echo-reply` en `OUTPUT`); las otras dos hacen lo mismo para la DMZ. Para el `ping` **LAN -> DMZ** hay que modificar la cadena `FORWARD`:

```bash
$IPTABLES -A FORWARD -i $LAN_IFACE -s $LAN_IP -o $DMZ_IFACE -d $DMZ_IP \
          -p icmp --icmp-type echo-request -j ACCEPT
$IPTABLES -A FORWARD -i $DMZ_IFACE -s $DMZ_IP -o $LAN_IFACE -d $LAN_IP \
          -p icmp --icmp-type echo-reply -j ACCEPT
```

No hacen falta más reglas para el `ping` básico. `traceroute` sí necesitaría permitir los ICMP de error (`time-exceeded`, `destination-unreachable`).

### 4. Nuevo bloque de reglas

`fw-ejerc4.txt` permite el TCP 80/443 de la LAN al servidor de la DMZ y las respuestas. Su finalidad es habilitar **solo el servicio web**, no todo el tráfico entre redes. Tras aplicarlo, `LAN -> DMZ (web)` funciona y el resto sigue bloqueado.

### 5. NAT entre la LAN y la DMZ

Antes del NAT, la captura en `PC_DMZ` muestra el origen real `192.168.1.10`. Tras aplicar:

```bash
$IPTABLES -t nat -A POSTROUTING -s $LAN_IP -o $DMZ_IFACE \
          -j SNAT --to-source $DMZ_IFACE_IP
```

la misma conexión llega con origen `10.10.10.1`.

| Captura | Origen visto en la DMZ |
| --- | --- |
| [Sin NAT](../../assets/capturas/lab-firewall/01-lan-dmz-sin-nat.pcap) | `192.168.1.10` |
| [Con SNAT](../../assets/capturas/lab-firewall/02-lan-dmz-con-snat.pcap) | `10.10.10.1` |

### 6. Salida de la LAN a Internet

Se añaden dos bloques: filtrado para permitir solo `ping` y TCP 80/443 desde la LAN, y `SNAT` hacia la interfaz de Internet. Resultado: la LAN navega y hace `ping`, pero no puede abrir SSH; desde Internet no se puede iniciar tráfico hacia la LAN. La captura en `PC_EXT` muestra el origen `203.0.113.10`.

### 7. Publicación del servidor web de la DMZ

El DNAT de `fw-ejerc7.txt` traduce `203.0.113.10:80/443` a `10.10.10.30`. **Solo con DNAT no funciona**: los paquetes se traducen, pero la cadena `FORWARD` los descarta. Hay que añadir el filtrado:

```bash
$IPTABLES -A FORWARD -i $INTERNET_IFACE -o $DMZ_IFACE -d $DMZ_WEB_IP \
          -p tcp -m multiport --dport 80,443 -j ACCEPT
$IPTABLES -A FORWARD -i $DMZ_IFACE -o $INTERNET_IFACE -s $DMZ_WEB_IP \
          -p tcp -m multiport --sport 80,443 -j ACCEPT
```

Con ambas cosas, `http://203.0.113.10` funciona. La captura muestra la conexión llegando a `10.10.10.30:80` desde `172.16.0.20`.

### 8. Bloquear el acceso directo a la IP privada

`fw-ejerc8.txt` redirige a `127.0.0.1` el tráfico que llega por Internet con destino a la DMZ o a la LAN:

```bash
$IPTABLES -t nat -A PREROUTING -i $INTERNET_IFACE -d $DMZ_IP \
          -j DNAT --to $LO_IFACE_IP
$IPTABLES -t nat -A PREROUTING -i $INTERNET_IFACE -d $LAN_IP \
          -j DNAT --to $LO_IFACE_IP
```

Así, `http://203.0.113.10` sigue funcionando, pero `http://10.10.10.30` desde Internet se bloquea. La LAN no se ve afectada porque la regla solo se aplica a `eth0`.

### 9. Registro de accesos no permitidos

Se añadieron reglas `LOG` con comentario y límite de tasa. Para recibir los registros en `/var/log/messages` desde GNS3:

```bash
sudo sysctl -w net.netfilter.nf_log_all_netns=1
```

Ejemplo de regla:

```bash
iptables -A FORWARD -m limit --limit 10/min --limit-burst 20 \
  -m comment --comment "Registro FORWARD no permitido" \
  -j LOG --log-prefix "FORWARD DROPPED: "
```

Los descartes de `LAN -> EXT:22` y `EXT -> FW` aparecen en `/var/log/messages` y en `dmesg` con el prefijo correspondiente. El límite evita llenar el disco con un escaneo.

### 10. Opcional: bloquear patrones de ataque

Se descartan paquetes inválidos (`-m conntrack --ctstate INVALID`) y direcciones privadas que llegan por la interfaz de Internet o que cruzan zonas que no les corresponden. Se colocan **después** de las reglas `LOG` para que sus descartes también queden registrados. El tráfico legítimo sigue funcionando. La prueba con un alias de origen `192.168.1.10` en `PC_EXT` y un `ping` a `8.8.8.8` confirma que los paquetes se descartan y se registran (Figura 9). No se ha usado tráfico crudo: la prueba se basa en un alias de la propia interfaz, suficiente para verificar la regla y el registro.

## Script y evidencias

- [Script completo del firewall](../../assets/scripts/firewall/fw-rules.sh)
- [Script original de partida](../../assets/scripts/firewall/fw-rules-base.sh)
- [Matriz de pruebas](../../assets/scripts/firewall/matrix.sh) y [lanzador](../../assets/scripts/firewall/run-lab.sh)
- [Tablas finales de iptables](../../assets/resultados/firewall/iptables-save.txt) y [tabla de conexiones](../../assets/resultados/firewall/conntrack.txt)
- [Direcciones y rutas de los nodos](../../assets/resultados/firewall/topologia-nodos.txt)
- [Prueba anti-spoofing](../../assets/resultados/firewall/13-anti-spoofing.txt)
- [Entradas de /var/log/messages](../../assets/resultados/firewall/14-var-log-messages.txt)
- [Matriz sin reglas (etapa 1)](../../assets/resultados/firewall/01-sin-reglas.txt) y [matriz final](../../assets/resultados/firewall/11-final.txt)
- [Capturas de Wireshark](../../assets/capturas/lab-firewall/04-dnat-publico.pcap) y [logs de descartes](../../assets/capturas/lab-firewall/logs-drops.txt)

## Entrega

- Soluciones documentadas de cada ejercicio, con capturas y análisis.
- **Script completo** del firewall.
- Tiempo dedicado: **1 h 45 min**.

## Teoría relacionada

- [Firewalls](../teoria/firewalls.md): tipos de filtrado, topologías y recomendaciones.
- [Introducción a la seguridad operacional](../teoria/seguridad-operacional.md): mecanismos y defensa en profundidad.
