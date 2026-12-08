# Guion de capturas de la actividad de firewall

Capturas tomadas de la pantalla virtual de la VM `SRDSI-Debian11-GNS3` para documentar el desarrollo paso a paso.

## Preparación de la VM

```bash
VBoxManage startvm "SRDSI-Debian11-GNS3" --type gui
```

En la pantalla de login: usuario `user1`, contraseña `user1`. Para evitar que el salvapantallas bloquee las capturas:

```bash
pkill xscreensaver
```

## GNS3

Abrir el proyecto desde la línea de comandos:

```bash
~/.local/bin/gns3 ~/GNS3/projects/srdsi-firewall/srdsi-firewall.gns3
```

Cerrar el aviso de actualización, maximizar la ventana y arrancar todos los nodos: `Ctrl+A` para seleccionarlos todos, clic derecho sobre uno y **Start**. Los nodos pasan a verde y `docker ps` muestra seis contenedores.

Captura: `01-topologia-gns3.png`.

## Terminales

Helper usado en la VM (`shot.sh`): abre un `lxterminal` maximizado con el título indicado y ejecuta un cuerpo de comandos.

```bash
#!/bin/bash
export DISPLAY=:0 XAUTHORITY=/home/user1/.Xauthority
title="$1"
pkill -x lxterminal 2>/dev/null
sleep 1
lxterminal --geometry=160x45 --title="$title" -e "bash /tmp/shot-body.sh" >/dev/null 2>&1 &
sleep 3
W=$(xdotool search --name "$title" | head -1)
xdotool windowactivate --sync "$W"
wmctrl -r "$title" -b add,maximized_vert,maximized_horz
```

Los cuerpos de comandos están en `body-*.sh` y usan `nodo.sh` para entrar en cada contenedor por su hostname:

```bash
/tmp/fwlab/nodo.sh FW iptables -L FORWARD -n -v
/tmp/fwlab/nodo.sh PC_LAN wget -qO- http://10.10.10.30/
```

Capturas:

- `02-fw-filtrado.png`: cadenas `FORWARD`, `INPUT` y `OUTPUT`.
- `03-fw-nat.png`: tablas `PREROUTING` y `POSTROUTING`.
- `04-pruebas-web.png`: ping, web LAN-DMZ, web pública y bloqueo de la IP privada.
- `05-captura-snat.png`: `tcpdump` en `PC_DMZ` durante un acceso desde la LAN.
- `06-registro-descartes.png`: `dmesg` con `INPUT DROPPED` y `FORWARD DROPPED`.

## Wireshark

Captura completa del acceso público (incluye la respuesta HTTP):

```bash
nodo.sh PC_DMZ timeout 12 tcpdump -i eth0 -c 12 -s 0 -nn -w /tmp/dnat-full.pcap "tcp port 80" &
sleep 2
nodo.sh PC_EXT wget -q -O /dev/null http://203.0.113.10/
sleep 8
docker cp "$(docker ps -q --filter ...)" ...   # copiar el pcap
```

Abrir el fichero y usar **Seguir -> Flujo TCP** (`Ctrl+Alt+Mayúsculas+T`):

```bash
wireshark /tmp/dnat-full.pcap
```

Capturas:

- `07-wireshark-dnat.png`: lista de paquetes `172.16.0.20 -> 10.10.10.30`.
- `08-wireshark-http.png`: flujo HTTP con `Host: 203.0.113.10`, `200 OK` y el HTML con el nombre del grupo.

## Nota

Las capturas se guardan en `capturas/pantallazos/` y se publican en el sitio como `assets/capturas/lab-firewall/pantallazos/`.
