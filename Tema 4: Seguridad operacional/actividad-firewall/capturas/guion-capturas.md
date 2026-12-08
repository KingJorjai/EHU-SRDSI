# Guion de capturas de la actividad de firewall

Capturas tomadas de la pantalla virtual de la VM `SRDSI-Debian11-GNS3` para documentar el desarrollo paso a paso.

## Preparación de la VM

Arrancar la VM **sin abrir ventana** en el escritorio:

```bash
VBoxManage startvm "SRDSI-Debian11-GNS3" --type headless
```

En el login, escribir usuario y contraseña con el teclado virtual de VirtualBox (`user1` / `user1`). Después, por SSH:

```bash
ssh -p 2222 user1@127.0.0.1
```

Ajustar la resolución y evitar que el salvapantallas bloquee las capturas:

```bash
export DISPLAY=:0 XAUTHORITY=/home/user1/.Xauthority
xrandr --output Virtual1 --mode 1360x768
pkill xscreensaver
```

Las capturas se hacen dentro de la VM con `scrot`, porque `VBoxManage controlvm ... screenshotpng` puede devolver negro tras el login con el driver VMSVGA:

```bash
scrot /tmp/captura.png
```

## GNS3

Abrir el proyecto desde la línea de comandos:

```bash
~/.local/bin/gns3 ~/GNS3/projects/srdsi-firewall/srdsi-firewall.gns3
```

Cerrar el aviso de actualización, maximizar la ventana y arrancar todos los nodos: `Ctrl+A` para seleccionarlos todos, clic derecho sobre uno y **Start**. Los nodos pasan a verde y `docker ps` muestra seis contenedores.

Captura: `01-topologia-gns3.png` (completa), `01-topologia-gns3-crop.png` (recorte usado en el sitio) e `informe/img/topologia-gns3.png` (captura para el informe, tomada en headless).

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
- `09-anti-spoofing.png`: alias `192.168.1.10` en `PC_EXT`, `ping` a `8.8.8.8`, contadores y `dmesg`.

## Anti-spoofing

Prueba de la regla `-i eth0 -s 192.168.1.0/24 -j DROP` con un alias de origen en `PC_EXT`:

```bash
nodo.sh PC_EXT sh -c "ifconfig eth0:1 192.168.1.10 netmask 255.255.255.255 up"
nodo.sh PC_EXT ping -c 2 -W 1 -I 192.168.1.10 8.8.8.8 || true
nodo.sh FW iptables -L FORWARD -n -v | grep -E "eth0.*192.168.1.0/24|FORWARD DROPPED"
nodo.sh FW sh -c 'dmesg | grep "SRC=192.168.1.10" | tail -2'
nodo.sh PC_EXT sh -c "ifconfig eth0:1 down"
```

El tráfico se descarta y aparece como `FORWARD DROPPED`; los contadores de `LOG` y `DROP` aumentan.

## Wireshark

Captura completa del acceso público (incluye la respuesta HTTP):

```bash
/tmp/fwlab/nodo.sh PC_DMZ timeout 12 tcpdump -i eth0 -c 12 -s 0 -nn -w /tmp/dnat-full.pcap "tcp port 80" &
sleep 2
/tmp/fwlab/nodo.sh PC_EXT wget -q -O /dev/null http://203.0.113.10/
sleep 12
C=$(for x in $(docker ps -q); do
        [ "$(docker inspect -f '{{.Config.Hostname}}' "$x")" = PC_DMZ ] && echo "$x"
    done)
docker cp "$C:/tmp/dnat-full.pcap" /tmp/dnat-full.pcap
```

Abrir el fichero, seleccionar el paquete `HTTP/1.1 200 OK` y usar **Seguir -> Flujo TCP** (`Ctrl+Alt+Mayúsculas+T`):

```bash
wireshark /tmp/dnat-full.pcap
```

Capturas:

- `07-wireshark-dnat.png`: lista de paquetes `172.16.0.20 -> 10.10.10.30` con el `200 OK` seleccionado.
- `08-wireshark-http.png`: flujo HTTP con `Host: 203.0.113.10`, `200 OK` y el HTML con el nombre del grupo. La vista ASCII de Wireshark muestra las vocales acentuadas como puntos; la captura del terminal (`04-pruebas-web.png`) las muestra correctamente.

## Nota

Las capturas se guardan en `capturas/pantallazos/` y se publican en el sitio como `assets/capturas/lab-firewall/pantallazos/`.
