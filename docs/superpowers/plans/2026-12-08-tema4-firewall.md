# Tema 4 y actividad de firewall — Plan de implementación

> **Estado:** completado el 2026-12-08. Documento de registro: recoge el plan, los comandos y la verificación real.

**Objetivo:** completar el Tema 4 (4.1 Introducción y 4.2 Firewalls) y resolver la actividad de firewall con `iptables` sobre la VM GNS3, siguiendo la estructura del resto del repositorio: teoría resumida, actividad con resultados reales, capturas, scripts e informe PDF.

**Arquitectura:** el escenario se ejecuta en la VM `SRDSI-Debian11-GNS3` (VirtualBox). GNS3 2.2.27 arranca los nodos como contenedores Docker; el nodo `FW` aplica las reglas con `iptables` legacy. Las pruebas se automatizan con `docker exec` y se recogen con `tcpdump`, `iptables-save`, `/proc/net/nf_conntrack` y `/var/log/messages`.

**Stack:** Debian 11, VirtualBox 7.2, GNS3 2.2.27, Docker 20.10.11, iptables legacy, tcpdump, Pandoc + LaTeX (iflatex), MkDocs Material.

---

## Estructura de ficheros

```text
Tema 4: Seguridad operacional/
  SRDSI_T4-1-2.pdf
  actividad-firewall/
    lab_firewall.pdf
    scripts/{fw-rules.sh,fw-rules-base.sh,nodo.sh,matrix.sh,run-lab.sh}
    resultados/{01..12-*.txt,iptables-save.txt,conntrack.txt,topologia-nodos.txt}
    capturas/{01..04-*.pcap,*.txt,logs-drops.txt,guion-capturas.md,pantallazos/*.png}
    informe/{informe.md,informe.pdf,Makefile,iflatex/,img/topologia.{tex,png}}
docs/tema4/
  index.md
  teoria/{seguridad-operacional,firewalls}.md
  actividades/firewall.md
docs/superpowers/plans/2026-12-08-tema4-firewall.md
```

La VM (`SRDSI-Debian11-GNS3/`, `.vdi`), el ZIP y `iptermlog.tar.gz` quedan fuera de git por `.gitignore`.

---

## Tareas

### Tarea 1 — Importar y arrancar la VM

- [x] Descomprimir `SRDSI-Debian11-GNS3.zip` en `Tema 4 .../vm/`.
- [x] Registrar la VM con `VBoxManage registervm`.
- [x] Corregir el adaptador host-only: el `.vbox` referencia `VirtualBox Host-Only Ethernet Adapter`, pero en el host es `vboxnet0`.
  ```bash
  VBoxManage modifyvm "SRDSI-Debian11-GNS3" --nic2 hostonly --hostonlyadapter2 vboxnet0
  VBoxManage startvm "SRDSI-Debian11-GNS3" --type headless
  ```
- [x] Verificar SSH en `127.0.0.1:2222` con `user1/user1`.

**Aceptación:** `hostname` responde `demo`, `docker --version` responde 20.10.11 y `gns3server --version` responde 2.2.27.

### Tarea 2 — Preparar el proyecto GNS3

- [x] Extraer `~/Images-GNS3/srdsi-firewall.tar.gz` en `~/GNS3/projects/`.
- [x] Comprobar las imágenes Docker: `iptermlog:latest`, `iptermpluswebssh:latest`, `gns3/ipterm:latest`.
- [x] Arrancar `gns3server` sin autenticación con una copia de `gns3_server.conf`.
- [x] Abrir el proyecto y arrancar los 8 nodos con la API REST v2.

**Aceptación:** `GET /v2/projects` lista `srdsi-firewall`; los 8 nodos están `started`; `docker ps` muestra 6 contenedores.

### Tarea 3 — Descubrir la topología y los materiales

- [x] Leer el `.gns3` y los `project-files/docker/*/etc/network/interfaces`.
- [x] Confirmar direcciones: LAN `192.168.1.0/24`, DMZ `10.10.10.0/24`, Internet `203.0.113.0/24` y `172.16.0.0/16`, ISP `89.54.0.0/24`.
- [x] Localizar `fw-rules.sh` y `fw-ejerc2..8.txt` en `/root` del contenedor `FW`.
- [x] Personalizar `index.html` de los tres servidores web con el nombre del grupo.

**Aceptación:** cada PC responde por web y el `FW` tiene `ip_forward=1`.

### Tarea 4 — Construir las etapas

- [x] Crear variantes acumulativas `fw-stage1..10.sh` insertando los ficheros del enunciado en sus marcadores.
- [x] Añadir las respuestas que no vienen en los ficheros: ping LAN-DMZ en `FORWARD` (3c), filtrado del DNAT (7c) y reglas anti-spoofing (10).
- [x] Probar cada etapa con la misma matriz de 13 pruebas.

**Aceptación:** la matriz de cada etapa coincide con la teoría (ver `resultados/`).

### Tarea 5 — Ejecutar los ejercicios

- [x] 1: sin reglas; conectividad total.
- [x] 2: políticas `DROP`; todo bloqueado.
- [x] 3: ICMP al firewall y ping LAN-DMZ.
- [x] 4: web LAN-DMZ.
- [x] 5: SNAT LAN-DMZ; capturas antes/después.
- [x] 6: filtrado y SNAT LAN-Internet.
- [x] 7: DNAT; demostrar que sin filtro no funciona; añadir filtro.
- [x] 8: bloquear acceso directo a IP privada.
- [x] 9: `LOG` con comentario y límite; `nf_log_all_netns=1`; `/var/log/messages`.
- [x] 10: `INVALID` y anti-spoofing; tráfico legítimo intacto.

**Aceptación:** `resultados/11-final.txt` contiene la matriz final y `capturas/logs-drops.txt` los descartes.

### Tarea 6 — Capturas y evidencias

- [x] `01-lan-dmz-sin-nat.pcap`: origen `192.168.1.10`.
- [x] `02-lan-dmz-con-snat.pcap`: origen `10.10.10.1`.
- [x] `03-lan-internet-snat.pcap`: origen `203.0.113.10`.
- [x] `04-dnat-publico.pcap`: `203.0.113.10:80 -> 10.10.10.30:80`.
- [x] `conntrack.txt` con las traducciones y `iptables-save.txt` con las tablas finales.
- [x] Listener en el puerto 12345: permitido sin reglas, bloqueado con el script final.
- [x] Capturas de pantalla de la VM (`pantallazos/`): topología en GNS3, filtrado, NAT, pruebas web, `tcpdump`, Wireshark y logs.
- [x] `guion-capturas.md` con el procedimiento (VirtualBox GUI, GNS3, terminales y Wireshark).

**Aceptación:** los `.pcap` se abren con `tshark`/Wireshark y las trazas coinciden con las tablas.

### Tarea 7 — Script final y reproducibilidad

- [x] Limpiar el script probado y guardarlo como `scripts/fw-rules.sh`.
- [x] Añadir `nodo.sh` (docker exec por hostname), `matrix.sh` (matriz), `run-lab.sh` (aplicar y recoger).
- [x] Ejecutar `run-lab.sh` en la VM y comprobar que reproduce la matriz final.

**Aceptación:** `run-lab.sh` termina con la misma matriz y `iptables-save` equivalente.

### Tarea 8 — Informe

- [x] Crear `informe.md` con introducción, topología, metodología, ejercicios, resultados, conclusiones y tiempo.
- [x] Capturar la topología real de GNS3 en `img/topologia-gns3.png` (VM en headless y `scrot`) y verificar el render.
- [x] Compilar con `make informe` (Pandoc + iflatex); 11 páginas.
- [x] Revisar visualmente las páginas 1, 2, 3, 7 y 11.

**Aceptación:** `informe.pdf` existe, no tiene admoniciones sin renderizar y las tablas/código caben en A4.

### Tarea 9 — Publicar en el sitio

- [x] Actualizar `docs/tema4/actividades/firewall.md` con resultados, figura y enlaces.
- [x] Añadir el informe a `docs/tema4/index.md`, `docs/recursos/pdfs.md` y `docs/recursos/descargas.md`.
- [x] Copiar PDF, capturas, resultados, scripts e imágenes en `scripts/prepare_docs_assets.sh`.
- [x] Verificar `mkdocs build --strict` y el build offline.

**Aceptación:** las páginas y assets responden 200 en GitHub Pages.

### Tarea 10 — Documentar el estado

- [x] Actualizar `AGENTS.md` (mapa, sección Tema 4 y gotchas).
- [x] Registrar este plan.

**Aceptación:** el repositorio queda limpio y el workflow de Pages en verde.

---

## Verificación

```bash
bash scripts/prepare_docs_assets.sh
.venv/bin/mkdocs build --strict
.venv/bin/mkdocs build -f mkdocs.offline.yml -d site-offline --strict
```

Resultados reales de la matriz final:

```text
OK    LAN -> FW (ping)
OK    DMZ -> FW (ping)
FALLO EXT -> FW (ping)
OK    LAN -> DMZ (ping)
FALLO DMZ -> LAN (ping)
OK    LAN -> EXT (ping)
FALLO EXT -> LAN (ping)
OK    LAN -> DMZ (web)
OK    LAN -> EXT (web)
FALLO EXT -> DMZ privada (web)
OK    EXT -> FW publica (web)
FALLO LAN -> DMZ:22
FALLO LAN -> EXT:22
```

## Riesgos y gotchas

- La VM exportada desde Windows usa un nombre de adaptador host-only distinto; hay que reasignarlo.
- `docker cp` a `/root` de los nodos GNS3 no funciona (es un volumen); usar `/tmp`.
- `fw-rules.sh` no restablece las políticas; para repetir la etapa 1 hay que poner `ACCEPT` a mano.
- El registro entre *namespaces* requiere `net.netfilter.nf_log_all_netns=1`.
- La imagen arranca Apache, no `lighttpd`.
- La prueba de *spoofing* con paquetes crudos no se ha realizado; sí se verificó con un alias de origen en `PC_EXT` que las reglas descartan y registran el tráfico.

## Revisión de calidad (2026-12-08)

- [x] Revisar informe y capturas; hallazgos y correcciones en `actividad-firewall/informe/revision-calidad.md`.
- [x] Reordenar anti-*spoofing* después del `LOG` y verificar el registro con un alias de origen.
- [x] Regenerar `iptables-save.txt` y `11-final.txt` con el script revisado.
- [x] Recortar las figuras 2 y 4 para el PDF y la topología para el sitio.
- [x] Verificar anexo contra script (108 reglas), matriz (13 filas) y enlaces.
- [x] `mkdocs build --strict`, build offline y PDF de 13 páginas correctos.
