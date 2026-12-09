# Actividad «Apache como proxy» y teoría 4.3 — Plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Publicar la teoría 4.3 (servidores proxy) y resolver en GNS3, con evidencia real, la actividad de Apache como proxy inverso, balanceador y enmascarador de URL.

**Architecture:** El material original vive en `Tema 4: Seguridad operacional/actividad-proxy/` (enunciado, proyecto GNS3 prístino, configuraciones y scripts). La configuración se aplica en los contenedores de GNS3 con `docker exec`; las comprobaciones y las capturas de consola se ejecutan dentro de la VM con el arnés Xvfb + `scrot` ya probado en MACsec. El sitio MkDocs resume y enlaza; el informe PDF se genera con Pandoc + `ifreport`.

**Tech Stack:** GNS3 2.2.27, Docker 20.10, Apache 2.4 (`mod_proxy`, `mod_proxy_http`, `mod_proxy_balancer`, `mod_ssl`), `curl`, `lynx`, `tshark`/`dumpcap`, Xvfb/openbox/lxterminal/scrot, MkDocs Material, Pandoc + `ifreport`.

**Spec:** `docs/superpowers/specs/2026-12-09-actividad-proxy-design.md`

## Global Constraints

- La VM es `SRDSI-Debian11-GNS3` (alias SSH `SRDSI`, `192.168.56.110`); hoy está apagada.
- Los comandos del plan se ejecutan desde la raíz del repositorio salvo que se indique otra cosa.
- En los nodos Docker de GNS3, `/root` es un volumen: copiar siempre a `/tmp`.
- El proyecto GNS3 se versiona **sin modificar**; los cambios viven en `configs/` y `scripts/` y se reaplican con `setup-proxy.sh`.
- No se reemite ningún certificado; se usa `proxy.crt` + `ca-root.crt` y se documenta la ausencia de SAN.
- Las horas del informe se **miden** (`date -Iseconds` al empezar y al acabar cada tarea) en `actividad-proxy/horas.txt`.
- No se versionan `SRDSI-Debian11-GNS3*`, `iptermlog*.tar.gz` ni `docs/assets/`.
- Todo resultado publicado debe ser real; si algo no se puede comprobar, se marca **VM** o se omite, nunca se simula.
- La documentación va en español; los bloques de comandos son copiables; los PDF se enlazan con ancla 1-based.

## Review Focus

1. **Resolución de nombres en clientes**: `curl http://frontend.srdsi.lab/` desde `cliente1` y `cliente2` debe llegar al backend; sin `/etc/hosts` el fallo es de resolución, no del proxy. Se prueba en la tarea 4.
2. **`ProxyPreserveHost On`**: el backend debe seguir respondiendo (no 404) y debe verse el cambio de `Host`. Se prueba en la tarea 4.
3. **TLS sin SAN**: `curl --cacert ca-root.crt https://frontend.srdsi.lab/` debe validar; el aviso del navegador se documenta. Se prueba en la tarea 4.
4. **Backend caído**: el balanceador debe devolver 503, reflejarlo en el gestor y recuperarse al volver el backend. Se prueba en la tarea 5.
5. **Puerto 8080 cerrado desde fuera**: el sitio origen existe solo en `proxyweb`; desde los clientes, `203.0.113.24:8080` debe fallar. Se prueba en la tarea 6.
6. **Reinicio de nodos**: tras reiniciar un nodo se pierden `/etc/hosts`, vhosts y módulos; `setup-proxy.sh` debe restaurarlos. Se prueba en la tarea 6.

---

### Task 1: Teoría 4.3 y PDF en el sitio

**Files:**
- Create: `Tema 4: Seguridad operacional/SRDSI_T4-3.pdf` (copia del original)
- Create: `docs/tema4/teoria/proxy.md`
- Modify: `scripts/prepare_docs_assets.sh` (bloque PDFs de T4)
- Modify: `mkdocs.yml` (nav de Tema 4)
- Modify: `docs/tema4/index.md`
- Modify: `docs/recursos/pdfs.md`
- Modify: `docs/recursos/descargas.md`

**Interfaces:**
- Produce: la página `docs/tema4/teoria/proxy.md`, enlazada como `tema4/teoria/proxy.md` y publicada en `assets/pdf/SRDSI_T4-3.pdf`.

- [ ] **Step 1: Registrar el inicio de horas**

```bash
mkdir -p "Tema 4: Seguridad operacional/actividad-proxy"
printf 'teoria\t%s\tinicio\n' "$(date -Iseconds)" >> "Tema 4: Seguridad operacional/actividad-proxy/horas.txt"
```

- [ ] **Step 2: Copiar el PDF al material original y a assets**

```bash
cp /home/jorjai/Downloads/SRDSI_T4-3.pdf "Tema 4: Seguridad operacional/SRDSI_T4-3.pdf"
```

En `scripts/prepare_docs_assets.sh`, junto a la línea de `SRDSI_T4-1-2.pdf`, añadir:

```bash
copy "$T4/SRDSI_T4-3.pdf" "$DEST/pdf/SRDSI_T4-3.pdf"
```

- [ ] **Step 3: Escribir `docs/tema4/teoria/proxy.md`**

Contenido obligatorio, en este orden, con enlaces `../../assets/pdf/SRDSI_T4-3.pdf#page=N` (1-based) a las páginas del PDF 6–16 (diapositivas 53–63):

1. Qué es un proxy (RFC 3040) y diferencia *forward* / *reverse*.
2. Funciones: caché, seguridad (bloqueo de URIs, registro, autenticación, ocultación de la red, descarga del firewall) y privacidad.
3. Tipos: transparente, no transparente, SOCKS (RFC 1928, en desuso).
4. Proxy web/HTTP: caché estática, filtrado, antimalware, autenticación, *SSL inspection*.
5. Caché HTTP: `Cache-Control: max-age`, validación con `If-Modified-Since` y `304 Not Modified`.
6. Jerarquías y protocolos (ICP RFC 2186, HTCP RFC 2756); *parent/sibling/child*.
7. Proxy inverso: protección, caché, balanceo, aceleración TLS; tabla comparativa *forward* vs. *reverse*.

No enlazar todavía a la actividad: esa página se crea en la tarea 8 y el enlace se añade allí.

- [ ] **Step 4: Añadir la página al nav y al índice**

En `mkdocs.yml`, dentro de `Tema 4` → `Teoría`, tras Firewalls:

```yaml
          - Servidores proxy: tema4/teoria/proxy.md
```

En `docs/tema4/index.md`: añadir el botón de las transparencias 4.3, la entrada de teoría y actualizar la nota de alcance para decir que 4.3 ya está cubierto y que quedan 4.4–4.6.

- [ ] **Step 5: Añadir el PDF a recursos**

En `docs/recursos/pdfs.md` (sección Teoría):

```markdown
- [Tema 4 — Servidores proxy (4.3)](../assets/pdf/SRDSI_T4-3.pdf)
```

En `docs/recursos/descargas.md`, en la línea de **Teoría**, añadir `· [4.3 Proxy](../assets/pdf/SRDSI_T4-3.pdf)`.

- [ ] **Step 6: Verificar el sitio**

```bash
bash scripts/prepare_docs_assets.sh
.venv/bin/mkdocs build --strict
.venv/bin/mkdocs build -f mkdocs.offline.yml -d site-offline --strict
```

Esperado: los dos builds terminan sin avisos; `docs/assets/pdf/SRDSI_T4-3.pdf` existe.

- [ ] **Step 7: Cerrar horas y commit**

```bash
printf 'teoria\t%s\tfin\n' "$(date -Iseconds)" >> "Tema 4: Seguridad operacional/actividad-proxy/horas.txt"
git add "Tema 4: Seguridad operacional/SRDSI_T4-3.pdf" docs/tema4 docs/recursos scripts/prepare_docs_assets.sh mkdocs.yml "Tema 4: Seguridad operacional/actividad-proxy/horas.txt"
git commit -m "docs(tema4): añadir teoría 4.3 de servidores proxy"
```

---

### Task 2: Materiales, configuraciones y arnés de captura

**Files:**
- Create: `Tema 4: Seguridad operacional/actividad-proxy/Lab_proxy.pdf`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/infra/proxy-web-apache.tar.gz`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/configs/README.md`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/configs/proxyweb/frontend.conf`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/configs/proxyweb/balanceo.conf`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/configs/proxyweb/servicio.conf`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/configs/proxyweb/sitio-8080.conf`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/configs/proxyweb/ports.conf.extra`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/configs/proxyweb/hosts.extra`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/configs/clientes/hosts.extra`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/scripts/nodo.sh`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/scripts/sincronizar.sh`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/scripts/capturar.sh`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/scripts/screenshot-terminal.sh`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/scripts/setup-proxy.sh`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/scripts/ej1-cabeceras.sh`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/scripts/ej2-reparto.sh`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/scripts/ej3-pruebas.sh`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/capturas/pantallazos/.gitkeep`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/resultados/.gitkeep`

**Interfaces:**
- Produce: `nodo.sh <hostname> <cmd...>` (como en firewall), `sincronizar.sh` (host → `/tmp/proxy-lab` de la VM), `capturar.sh <png-local> <script-remoto>` (copia, ejecuta y trae PNG), `setup-proxy.sh [ej1|ej2|ej3|todo]`, los guiones `ej*-*.sh` que se ejecutan **dentro de la VM**, y los vhosts que consumen las tareas 4–6.

- [ ] **Step 1: Crear el árbol y copiar el material**

```bash
cd "Tema 4: Seguridad operacional"
mkdir -p actividad-proxy/{infra,configs/proxyweb,configs/clientes,scripts,capturas/pantallazos,resultados,informe}
cp /home/jorjai/Downloads/Lab_proxy.pdf actividad-proxy/Lab_proxy.pdf
cp /home/jorjai/Downloads/proxy-web-apache.tar.gz actividad-proxy/infra/proxy-web-apache.tar.gz
touch actividad-proxy/capturas/pantallazos/.gitkeep actividad-proxy/resultados/.gitkeep
```

Esperado: `tar -tzf actividad-proxy/infra/proxy-web-apache.tar.gz | head` lista `proxy-web-apache.gns3` y `project-files/`.

- [ ] **Step 2: Escribir los vhosts**

`configs/proxyweb/frontend.conf` (versión final, con TLS):

```apache
<VirtualHost *:80>
    ServerName frontend.srdsi.lab
    Redirect permanent / https://frontend.srdsi.lab/
</VirtualHost>

<VirtualHost *:443>
    ServerName frontend.srdsi.lab
    ServerAdmin webmaster@localhost
    SSLEngine On
    SSLCertificateFile /etc/apache2/certificados/proxy.crt
    SSLCertificateKeyFile /etc/apache2/certificados/proxy.key
    SSLProxyEngine On
    ProxyRequests Off
    ProxyPreserveHost Off
    ProxyPass / http://backend-1.srdsi.lab/
    ProxyPassReverse / http://backend-1.srdsi.lab/
    ErrorLog ${APACHE_LOG_DIR}/frontend-error.log
    CustomLog ${APACHE_LOG_DIR}/frontend-access.log combined
</VirtualHost>
```

`configs/proxyweb/balanceo.conf`:

```apache
<VirtualHost *:80>
    ServerName balanceo.srdsi.lab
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
    ProxyRequests Off
    ProxyPreserveHost Off
    ProxyPass /gestor-balanceo !
    ProxyPass / balancer://mycluster
    ProxyPassReverse / balancer://mycluster
</VirtualHost>
```

`configs/proxyweb/servicio.conf`:

```apache
<VirtualHost *:80>
    ServerName servicio.srdsi.lab
    ProxyRequests Off
    ProxyPreserveHost Off
    ProxyPass / http://www.srdsi.lab:8080/
    ProxyPassReverse / http://www.srdsi.lab:8080/
</VirtualHost>
```

`configs/proxyweb/sitio-8080.conf`:

```apache
<VirtualHost *:8080>
    ServerName www.srdsi.lab
    DocumentRoot /var/www/sitio-8080
    ErrorLog ${APACHE_LOG_DIR}/sitio-8080-error.log
    CustomLog ${APACHE_LOG_DIR}/sitio-8080-access.log combined
</VirtualHost>
```

`configs/proxyweb/ports.conf.extra`: fragmento que se añade a `/etc/apache2/ports.conf` si no contiene `Listen 8080`:

```apache
Listen 8080
```

`configs/proxyweb/hosts.extra`: fragmento que se añade a `/etc/hosts` del nodo si falta:

```text
127.0.0.1 www.srdsi.lab
```

`configs/clientes/hosts.extra`: fragmento que se añade a `/etc/hosts` de `cliente1` y `cliente2` si falta:

```text
203.0.113.24 servicio.srdsi.lab
203.0.113.24 www.srdsi.lab
```

`configs/README.md`: tabla nodo → fichero → destino (`/etc/apache2/sites-available/`, `/etc/apache2/ports.conf`, `/etc/hosts`), cómo se añaden los fragmentos `.extra` sin duplicar líneas y aviso de que el proyecto GNS3 no se modifica.

- [ ] **Step 3: Escribir `scripts/nodo.sh`, `scripts/sincronizar.sh` y `scripts/capturar.sh`**

`nodo.sh`: idéntico al de `actividad-firewall/scripts/nodo.sh` (busca el contenedor por `Config.Hostname` y hace `docker exec -i`).

`sincronizar.sh` (se ejecuta en el host; evita rutas con espacios dentro de la VM):

```bash
#!/bin/sh
# Copia configs y scripts a la carpeta de trabajo de la VM.
set -eu
DIR=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
ssh -o BatchMode=yes SRDSI 'mkdir -p /tmp/proxy-lab'
scp -qr "$DIR/configs" "$DIR/scripts" "SRDSI:/tmp/proxy-lab/"
```

`capturar.sh`:

```bash
#!/bin/sh
# Uso: capturar.sh <png-local> <script-de-terminal-local>
# Copia el arnés y el guion a la VM, captura con scrot y trae el PNG.
set -eu
PNG=$1; TERM=$2
DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
TMP=/tmp/proxy-capturas
ssh -o BatchMode=yes SRDSI "mkdir -p $TMP"
scp -q "$DIR/screenshot-terminal.sh" "$TERM" "SRDSI:$TMP/"
ssh -o BatchMode=yes SRDSI "bash $TMP/screenshot-terminal.sh /tmp/$(basename "$PNG") $TMP/$(basename "$TERM")"
scp -q "SRDSI:/tmp/$(basename "$PNG")" "$PNG"
```

- [ ] **Step 4: Adaptar el arnés `screenshot-terminal.sh`**

Copiar `Tema 2: Seguridad en la comunicación/actividad-macsec/screenshot-terminal.sh` y cambiar solo los nombres de los ficheros temporales (`openbox-macsec.xml` → `openbox-proxy.xml`, `term-macsec.sh` → `term-proxy.sh`, logs `*-proxy.log`). Mantener `Xvfb :99`, `openbox`, `lxterminal --geometry=120x32` y `scrot`.

- [ ] **Step 5: Escribir `scripts/setup-proxy.sh`**

Responsabilidades, idempotentes, con `set -eu` y `NODO=./nodo.sh`:

1. Para `proxyweb`: copiar los cuatro vhosts a `/tmp` e instalarlos en `/etc/apache2/sites-available/`; añadir el contenido de `ports.conf.extra` a `/etc/apache2/ports.conf` solo si no está ya; `a2enmod proxy proxy_http proxy_balancer lbmethod_bybusyness ssl`, `a2ensite frontend balanceo servicio sitio-8080`, crear `/var/www/sitio-8080/index.html` con un texto distintivo, `apache2ctl configtest` y `apache2ctl graceful`.
2. Para `proxyweb`: añadir `hosts.extra` a `/etc/hosts` si falta.
3. Para `cliente1` y `cliente2`: añadir `configs/clientes/hosts.extra` a `/etc/hosts` si falta.
4. Aceptar `ej1|ej2|ej3|todo` para aplicar solo lo necesario (ej1: frontend; ej2: balanceo; ej3: servicio + sitio-8080 + puerto + hosts de proxy y clientes).
5. Abortar si `apache2ctl configtest` falla, mostrando la salida.

Los tres guiones de evidencia se ejecutan dentro de la VM y son los que evitan comillas anidadas frágiles:

- `ej1-cabeceras.sh <on|off>`: para el tráfico, lanza `dumpcap` en `s_backend-1`, hace la petición desde `cliente1`, para `dumpcap`, extrae con `tshark` los campos `http.host`, `http.x_forwarded_for`, `http.x_forwarded_host` y `http.x_forwarded_server`, y copia el pcap a `/tmp`.
- `ej2-reparto.sh <n>`: hace `n` peticiones a `balanceo.srdsi.lab` desde `cliente1` e imprime el nombre de backend de cada respuesta.
- `ej3-pruebas.sh`: imprime el origen directo, el acceso enmascarado y el código/error del acceso a `www.srdsi.lab:8080` desde `cliente1`.

- [ ] **Step 6: Verificar sintaxis y contenido**

```bash
cd "Tema 4: Seguridad operacional/actividad-proxy"
for f in scripts/*.sh; do bash -n "$f"; done
tar -tzf infra/proxy-web-apache.tar.gz >/dev/null
grep -c "ProxyPass" configs/proxyweb/*.conf
```

Esperado: `bash -n` sin salida, tar legible, y `ProxyPass` presente en los tres vhosts de proxy.

- [ ] **Step 7: Commit**

```bash
git add "Tema 4: Seguridad operacional/actividad-proxy"
git commit -m "feat(tema4): materiales y configuraciones de la actividad de proxy"
```

---

### Task 3: VM, imágenes y proyecto GNS3 en marcha

**Files:**
- Create: `Tema 4: Seguridad operacional/actividad-proxy/resultados/00-entorno.txt`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/resultados/01-imagenes.txt`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/resultados/02-nodos.txt`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/capturas/pantallazos/01-topologia.png`

**Interfaces:**
- Produce: VM arrancada, proyecto cargado y 8 contenedores (FW, INTERNET, proxyweb, 3 backends, 2 clientes) en ejecución; mapa de imágenes en `01-imagenes.txt`.

- [ ] **Step 1: Registrar el inicio y arrancar la VM**

```bash
printf 'infra\t%s\tinicio\n' "$(date -Iseconds)" >> "Tema 4: Seguridad operacional/actividad-proxy/horas.txt"
VBoxManage startvm "SRDSI-Debian11-GNS3" --type headless
until ssh -o ConnectTimeout=3 -o BatchMode=yes SRDSI true 2>/dev/null; do sleep 5; done
```

- [ ] **Step 2: Registrar el entorno**

```bash
ssh SRDSI 'hostname; uname -a; docker --version; gns3server --version 2>/dev/null || true; ip -brief a' \
  > "Tema 4: Seguridad operacional/actividad-proxy/resultados/00-entorno.txt"
```

- [ ] **Step 3: Comprobar imágenes y resolver las que falten**

```bash
ssh SRDSI 'docker images --format "{{.Repository}}:{{.Tag}}"' \
  > "Tema 4: Seguridad operacional/actividad-proxy/resultados/01-imagenes.txt"
```

Si falta alguna de `iptermplus:latest`, `iptermpluswebssh:latest`, `gns3/webterm:latest`, `gns3/ipterm:latest`: cargar `iptermlog.tar.gz` si está, y **en la copia extraída dentro de la VM** sustituir en `proxy-web-apache.gns3` la imagen ausente por una disponible (por ejemplo `iptermpluswebssh:latest`), dejando constancia en `01-imagenes.txt` de la sustitución. El tar del repositorio no se toca.

- [ ] **Step 4: Extraer el proyecto y arrancar GNS3 sin actualizar**

```bash
ssh SRDSI 'mkdir -p ~/GNS3/projects && tar xzf /media/sf_SRDSI/"Tema 4: Seguridad operacional"/actividad-proxy/infra/proxy-web-apache.tar.gz -C ~/GNS3/projects'
"Tema 4: Seguridad operacional/actividad-proxy/scripts/sincronizar.sh"
```

Si la carpeta compartida no está montada, copiar el tar con `scp` a `/tmp` y extraerlo desde allí.

Arrancar el servidor headless con `auth = False` y `--daemon` (mismo procedimiento que la actividad firewall). Cargar el proyecto por API:

```bash
ssh SRDSI 'curl -s -X POST http://localhost:3080/v2/projects/load -H "Content-Type: application/json" \
  -d "{\"path\":\"/home/user1/GNS3/projects/proxy-web-apache/proxy-web-apache.gns3\"}"'
```

Arrancar todos los nodos (`POST /v2/projects/{id}/nodes/start`) y esperar a que `docker ps` muestre los 8 contenedores.

- [ ] **Step 5: Verificar direcciones**

```bash
ssh SRDSI 'for n in FW proxyweb s_backend-1 s_backend-2 s_backend-3 cliente1 cliente2 INTERNET; do
  echo "## $n"; ./nodo.sh "$n" ip -brief a; done' \
  > "Tema 4: Seguridad operacional/actividad-proxy/resultados/02-nodos.txt"
```

Esperado: `10.1.1.1`, `10.0.0.100`, `10.1.1.101-103`, `192.0.1.125`, `192.0.2.125`, `203.0.113.23`/`.24`.

- [ ] **Step 6: Capturar la topología**

Orden de intentos, sin dibujar nunca una topología sintética:

1. Lanzar `gns3` sobre `Xvfb :99` pasando el fichero del proyecto como argumento.
2. Si no lo abre, usar `xdotool` (`key ctrl+o`, `type <ruta>`, `key Return`) sobre el GUI.
3. Si no hay GUI utilizable, capturar con `scrot` la salida de `docker ps` y la tabla de nodos/IP en una terminal maximizada y anotar en el informe que no hay vista gráfica.

Guardar el PNG como `capturas/pantallazos/01-topologia.png`.

- [ ] **Step 7: Verificar, cerrar horas y commit**

```bash
ssh SRDSI 'docker ps --format "{{.Names}}"' | wc -l   # esperado: 8
printf 'infra\t%s\tfin\n' "$(date -Iseconds)" >> "Tema 4: Seguridad operacional/actividad-proxy/horas.txt"
git add "Tema 4: Seguridad operacional/actividad-proxy/resultados" "Tema 4: Seguridad operacional/actividad-proxy/capturas" "Tema 4: Seguridad operacional/actividad-proxy/horas.txt"
git commit -m "feat(tema4): entorno GNS3 de la actividad de proxy en marcha"
```

---

### Task 4: Ejercicio 1 — reverse proxy, cabeceras y TLS

**Files:**
- Create: `Tema 4: Seguridad operacional/actividad-proxy/scripts/term-ej1-*.sh` (un guion por captura)
- Create: `Tema 4: Seguridad operacional/actividad-proxy/capturas/pantallazos/02-*.png` … `06-*.png`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/capturas/ej1-*.pcap` y `.txt`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/resultados/10-*.txt`

**Interfaces:**
- Consumes: `setup-proxy.sh ej1`, `nodo.sh`, `capturar.sh`.
- Produce: evidencia de acceso, cabeceras, `ProxyPreserveHost` y TLS.

- [ ] **Step 1: Sincronizar, registrar el inicio y aplicar el ejercicio 1**

```bash
"Tema 4: Seguridad operacional/actividad-proxy/scripts/sincronizar.sh"
printf 'ej1\t%s\tinicio\n' "$(date -Iseconds)" >> "Tema 4: Seguridad operacional/actividad-proxy/horas.txt"
ssh SRDSI '/tmp/proxy-lab/scripts/setup-proxy.sh ej1'
```

Esperado: `Syntax OK` en `configtest`; `a2query -m proxy_http` responde `enabled`.

- [ ] **Step 2: Comprobar desde el proxy y desde los clientes**

```bash
ssh SRDSI '/tmp/proxy-lab/scripts/nodo.sh proxyweb curl -sS -D - -o /dev/null http://frontend.srdsi.lab/'
ssh SRDSI '/tmp/proxy-lab/scripts/nodo.sh cliente1 curl -sSL http://frontend.srdsi.lab/'
ssh SRDSI '/tmp/proxy-lab/scripts/nodo.sh cliente2 curl -sSL http://frontend.srdsi.lab/'
```

Esperado: `301` hacia `https://frontend.srdsi.lab/` desde HTTP y, tras seguir la redirección, el HTML de `BACKEND ONE`. Desde `cliente1`/`cliente2` sin `-L` se ve el 301; con `-L` se ve el backend (y puede avisar del certificado: usar `-k` solo para esta comprobación, documentándolo).

- [ ] **Step 3: Capturar las cabeceras en el backend**

```bash
ssh SRDSI '/tmp/proxy-lab/scripts/ej1-cabeceras.sh off' | tee "Tema 4: Seguridad operacional/actividad-proxy/resultados/10-cabeceras-off.txt"
scp -q SRDSI:/tmp/ej1.pcap "Tema 4: Seguridad operacional/actividad-proxy/capturas/ej1-cabeceras-off.pcap"
```

`ej1-cabeceras.sh` debe escribir el pcap en `/tmp/ej1.pcap` del **host de la VM** (con `dumpcap -w -` redirigido), hacer la petición desde `cliente1`, extraer con `tshark` los cuatro campos y dejar el pcap en `/tmp/ej1.pcap`. Guardar el pcap en `capturas/`.

Esperado con `ProxyPreserveHost Off`: `Host` = `backend-1.srdsi.lab`; `X-Forwarded-Host` = `frontend.srdsi.lab`; `X-Forwarded-For` = IP del cliente.

- [ ] **Step 4: Comparar con `ProxyPreserveHost On`**

Editar `configs/proxyweb/frontend.conf` en el host (cambiar `Off` por `On` en el vhost 443), sincronizar, reaplicar `setup-proxy.sh ej1` y ejecutar `ej1-cabeceras.sh on`, guardando `resultados/11-cabeceras-on.txt`. Esperado: `Host` = `frontend.srdsi.lab`; el backend sigue respondiendo porque su vhost es el de por defecto. Dejar la directiva en `Off` al terminar y reaplicar.

- [ ] **Step 5: Verificar TLS**

```bash
ssh SRDSI '/tmp/proxy-lab/scripts/nodo.sh proxyweb cat /etc/apache2/certificados/ca-root.crt' > /tmp/ca-root.crt
ssh SRDSI '/tmp/proxy-lab/scripts/nodo.sh cliente1 sh -c "cat > /tmp/ca.crt"' < /tmp/ca-root.crt
ssh SRDSI '/tmp/proxy-lab/scripts/nodo.sh cliente1 curl -sS --cacert /tmp/ca.crt https://frontend.srdsi.lab/'
```

Esperado: HTML de `BACKEND ONE` sin error de verificación. Guardar la salida en `resultados/12-tls.txt` y el `curl -v` en `resultados/13-tls-verbose.txt`.

- [ ] **Step 6: Capturar pantallas**

Crear un guion de terminal por captura (p. ej. `term-ej1-cliente1.sh` con `curl -sv http://frontend.srdsi.lab/` ejecutado vía `docker exec`) y ejecutar `scripts/capturar.sh capturas/pantallazos/02-acceso-cliente1.png scripts/term-ej1-cliente1.sh`. Repetir para cabeceras, `ProxyPreserveHost On`, TLS y `lynx` si está disponible.

- [ ] **Step 7: Guardar resultados, horas y commit**

Guardar todas las salidas en `resultados/`, cerrar el intervalo de horas y:

```bash
printf 'ej1\t%s\tfin\n' "$(date -Iseconds)" >> "Tema 4: Seguridad operacional/actividad-proxy/horas.txt"
git add "Tema 4: Seguridad operacional/actividad-proxy"
git commit -m "feat(tema4): ejercicio 1 de proxy inverso con TLS y cabeceras"
```

---

### Task 5: Ejercicio 2 — balanceo de carga

**Files:**
- Create: `Tema 4: Seguridad operacional/actividad-proxy/scripts/term-ej2-*.sh`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/capturas/pantallazos/07-*.png` … `10-*.png`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/resultados/20-*.txt`

**Interfaces:**
- Consumes: `setup-proxy.sh ej2`.
- Produce: reparto entre backends, comportamiento con un backend caído y gestor restringido.

- [ ] **Step 1: Sincronizar, registrar el inicio y aplicar el balanceo**

```bash
"Tema 4: Seguridad operacional/actividad-proxy/scripts/sincronizar.sh"
printf 'ej2\t%s\tinicio\n' "$(date -Iseconds)" >> "Tema 4: Seguridad operacional/actividad-proxy/horas.txt"
ssh SRDSI '/tmp/proxy-lab/scripts/setup-proxy.sh ej2'
```

Esperado: `configtest` OK y el módulo `lbmethod_bybusyness` habilitado.

- [ ] **Step 2: Medir el reparto**

```bash
ssh SRDSI '/tmp/proxy-lab/scripts/ej2-reparto.sh 10' | tee "Tema 4: Seguridad operacional/actividad-proxy/resultados/20-reparto.txt"
```

`ej2-reparto.sh` imprime una línea por petición con el backend que respondió. Contar ocurrencias con `sort | uniq -c`; con `loadfactor=2` el backend 1 debería salir más veces (documentar el recuento real, sin corregirlo a mano).

- [ ] **Step 3: Comprobar el gestor y su restricción**

```bash
ssh SRDSI '/tmp/proxy-lab/scripts/nodo.sh cliente1 curl -sS -o /dev/null -w "%{http_code}\n" http://balanceo.srdsi.lab/gestor-balanceo'
ssh SRDSI '/tmp/proxy-lab/scripts/nodo.sh cliente2 curl -sS -o /dev/null -w "%{http_code}\n" http://balanceo.srdsi.lab/gestor-balanceo'
ssh SRDSI '/tmp/proxy-lab/scripts/nodo.sh cliente1 lynx -dump http://balanceo.srdsi.lab/gestor-balanceo' | tee "Tema 4: Seguridad operacional/actividad-proxy/resultados/21-gestor.txt"
```

Esperado: `200` desde `cliente1` (192.0.1.0/24) y `403` desde `cliente2`. Si `lynx` no está en el cliente, usar `curl -sS` y guardar el HTML.

- [ ] **Step 4: Parar un backend y observar**

```bash
ssh SRDSI '/tmp/proxy-lab/scripts/nodo.sh s_backend-1 apache2ctl stop'
ssh SRDSI '/tmp/proxy-lab/scripts/nodo.sh s_backend-1 ss -ltn | grep :80 || echo "80 cerrado"'
ssh SRDSI '/tmp/proxy-lab/scripts/ej2-reparto.sh 6' | tee "Tema 4: Seguridad operacional/actividad-proxy/resultados/22-backend-caido.txt"
ssh SRDSI '/tmp/proxy-lab/scripts/nodo.sh cliente1 lynx -dump http://balanceo.srdsi.lab/gestor-balanceo' > "Tema 4: Seguridad operacional/actividad-proxy/resultados/23-gestor-caido.txt"
```

Esperado: `80 cerrado`; las peticiones devuelven `503` mientras el miembro está caído (o muestran el error de conexión del balanceador); el gestor lo marca como error/deshabilitado. Si `apache2ctl stop` no detiene el servicio (el contenedor lo reinicia), usar `kill $(cat /var/run/apache2/apache2.pid)` dentro del nodo y documentarlo.

- [ ] **Step 5: Recuperar el backend**

```bash
ssh SRDSI '/tmp/proxy-lab/scripts/nodo.sh s_backend-1 apache2ctl start'
sleep 65
ssh SRDSI '/tmp/proxy-lab/scripts/ej2-reparto.sh 6' | tee "Tema 4: Seguridad operacional/actividad-proxy/resultados/24-recuperado.txt"
```

Esperado: el backend vuelve tras el `retry` (60 s por defecto) o al pulsar *Enable* en el gestor; guardar la secuencia y el estado final.

- [ ] **Step 6: Capturas, horas y commit**

Capturar con el arnés: reparto en cliente1, gestor en `lynx`, backend parado (503) y gestor con el miembro caído. Guardar resultados, cerrar horas y commit:

```bash
printf 'ej2\t%s\tfin\n' "$(date -Iseconds)" >> "Tema 4: Seguridad operacional/actividad-proxy/horas.txt"
git add "Tema 4: Seguridad operacional/actividad-proxy"
git commit -m "feat(tema4): ejercicio 2 de balanceo de carga"
```

---

### Task 6: Ejercicio 3 — enmascarar la URL

**Files:**
- Create: `Tema 4: Seguridad operacional/actividad-proxy/scripts/term-ej3-*.sh`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/capturas/pantallazos/11-*.png` … `13-*.png`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/resultados/30-*.txt`

**Interfaces:**
- Consumes: `setup-proxy.sh ej3`.
- Produce: acceso directo al origen, acceso enmascarado y prueba negativa del 8080 desde clientes.

- [ ] **Step 1: Sincronizar, registrar el inicio y aplicar el ejercicio 3 dos veces**

```bash
"Tema 4: Seguridad operacional/actividad-proxy/scripts/sincronizar.sh"
printf 'ej3\t%s\tinicio\n' "$(date -Iseconds)" >> "Tema 4: Seguridad operacional/actividad-proxy/horas.txt"
ssh SRDSI '/tmp/proxy-lab/scripts/setup-proxy.sh ej3'
ssh SRDSI '/tmp/proxy-lab/scripts/setup-proxy.sh ej3'
```

Esperado: ambas ejecuciones terminan con `Syntax OK` (idempotente), `grep -c "Listen 8080" /etc/apache2/ports.conf` da 1 y `ss -ltn` en `proxyweb` muestra `:8080`.

- [ ] **Step 2: Probar el origen y el nombre enmascarado**

```bash
ssh SRDSI '/tmp/proxy-lab/scripts/ej3-pruebas.sh' | tee "Tema 4: Seguridad operacional/actividad-proxy/resultados/30-pruebas.txt"
```

`ej3-pruebas.sh` imprime, separados por cabeceras: el origen directo (`proxyweb → http://www.srdsi.lab:8080/`), el acceso enmascarado (`cliente1 → http://servicio.srdsi.lab/`) y la prueba negativa (`cliente1 → http://www.srdsi.lab:8080/`).

Esperado: mismo HTML distintivo en los dos primeros; en el segundo, las cabeceras son las del proxy (`servicio.srdsi.lab`), no las del origen.

- [ ] **Step 3: Verificar que el 8080 no está publicado**

La tercera prueba de `ej3-pruebas.sh` debe salir `BLOQUEADO` o un código distinto de `200` (el firewall solo publica 80/443). Documentar que el nombre `www.srdsi.lab` se añade en clientes solo para esta prueba negativa.

- [ ] **Step 4: Verificar que reaplicar todo no rompe nada**

```bash
ssh SRDSI '/tmp/proxy-lab/scripts/setup-proxy.sh todo'
ssh SRDSI '/tmp/proxy-lab/scripts/nodo.sh cliente1 curl -sS http://servicio.srdsi.lab/'
ssh SRDSI '/tmp/proxy-lab/scripts/nodo.sh cliente1 curl -sSL http://frontend.srdsi.lab/'
```

Esperado: los tres ejercicios siguen funcionando tras reaplicar todo.

- [ ] **Step 5: Capturas, resultados, horas y commit**

Capturar origen, enmascarado y prueba negativa; guardar salidas en `resultados/30-*.txt`; cerrar horas y:

```bash
printf 'ej3\t%s\tfin\n' "$(date -Iseconds)" >> "Tema 4: Seguridad operacional/actividad-proxy/horas.txt"
git add "Tema 4: Seguridad operacional/actividad-proxy"
git commit -m "feat(tema4): ejercicio 3 de enmascarado de URL"
```

---

### Task 7: Informe PDF

**Files:**
- Create: `Tema 4: Seguridad operacional/actividad-proxy/informe/informe.md`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/informe/Makefile`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/informe/iflatex/` (copia de `actividad-firewall/informe/iflatex/`)
- Create: `Tema 4: Seguridad operacional/actividad-proxy/informe/img/` (figuras usadas)
- Create: `Tema 4: Seguridad operacional/actividad-proxy/informe/revision-calidad.md`
- Create: `Tema 4: Seguridad operacional/actividad-proxy/informe/informe.pdf`

**Interfaces:**
- Consumes: las capturas y resultados de las tareas 4–6.
- Produce: `informe.pdf`, que consumen la tarea 8 (assets) y la página de actividad.

- [ ] **Step 1: Copiar la plantilla**

```bash
cp -a "Tema 4: Seguridad operacional/actividad-firewall/informe/iflatex" \
      "Tema 4: Seguridad operacional/actividad-proxy/informe/"
cp "Tema 4: Seguridad operacional/actividad-firewall/informe/Makefile" \
      "Tema 4: Seguridad operacional/actividad-proxy/informe/"
```

- [ ] **Step 2: Escribir `informe.md`**

Secciones, siguiendo el informe de firewall: 1 Introducción y objetivo; 2 Entorno y topología (tabla de nodos/IP); 3 Metodología; 4 Ejercicio 1; 5 Ejercicio 2; 6 Ejercicio 3; 7 Resultados y análisis; 8 Problemas encontrados; 9 Conclusiones; 10 Tiempo dedicado; Anexo de configuraciones; Anexo de evidencias. Cada ejercicio incluye la configuración aplicada, los comandos y la salida real, con figuras `../capturas/pantallazos/*.png`.

- [ ] **Step 3: Calcular la tabla de horas**

Leer `horas.txt` y convertir cada par inicio/fin en minutos; la tabla final debe sumar el total real. No dejar filas «pendiente».

- [ ] **Step 4: Compilar y revisar**

```bash
cd "Tema 4: Seguridad operacional/actividad-proxy/informe" && make informe
pdftotext informe.pdf - | grep -n "pendiente\|TBD\|XXX"
```

Esperado: PDF generado; el `grep` no encuentra marcadores.

- [ ] **Step 5: Revisión de calidad**

Comprobar en `revision-calidad.md`: sumas de horas coherentes, figuras referenciadas existen, IPs/nombres coinciden con `resultados/`, ningún resultado contradice las capturas.

- [ ] **Step 6: Commit**

```bash
git add "Tema 4: Seguridad operacional/actividad-proxy/informe"
git commit -m "docs(tema4): informe de la actividad de proxy"
```

---

### Task 8: Página de actividad, assets y navegación

**Files:**
- Create: `docs/tema4/actividades/proxy-apache.md`
- Modify: `mkdocs.yml` (nav de actividades de Tema 4)
- Modify: `docs/tema4/index.md` (botones, actividad, nota de alcance)
- Modify: `docs/recursos/pdfs.md`
- Modify: `docs/recursos/descargas.md`
- Modify: `scripts/prepare_docs_assets.sh`

**Interfaces:**
- Consumes: `informe.pdf`, capturas, configs y scripts.
- Produce: página publicada y assets copiados.

- [ ] **Step 1: Ampliar `prepare_docs_assets.sh`**

Añadir, en los bloques correspondientes:

```bash
copy "$T4/actividad-proxy/Lab_proxy.pdf"            "$DEST/pdf/lab-proxy-actividad.pdf"
copy "$T4/actividad-proxy/informe/informe.pdf"      "$DEST/pdf/informe-proxy.pdf"
copy_dir "$T4/actividad-proxy/capturas"             "$DEST/capturas/lab-proxy"
copy_dir "$T4/actividad-proxy/resultados"           "$DEST/resultados/proxy"
copy_dir "$T4/actividad-proxy/configs"              "$DEST/config/proxy"
for f in "$T4/actividad-proxy/scripts"/*.sh; do
    [ -e "$f" ] && copy "$f" "$DEST/scripts/proxy/$(basename "$f")"
done
```

Añadir `capturas/lab-proxy`, `resultados/proxy`, `config/proxy` y `scripts/proxy` a los `mkdir -p` iniciales si el `copy`/`copy_dir` no los crea (sí lo hacen; comprobar el build).

- [ ] **Step 2: Escribir `docs/tema4/actividades/proxy-apache.md`**

Estructura: título; botones al enunciado y al informe; admonición «Ejecutada en la VM»; tabla de entorno (nodos, IPs, imágenes); puesta en marcha (extraer proyecto, cargar imágenes, arrancar); un apartado por ejercicio con configuración, comandos, resultados reales y figuras; gotchas (SAN, `/etc/hosts`, `/root` volumen, reinicio, `retry`, gestor restringido, reinicio de nodos); enlaces a `assets/config/proxy`, `assets/scripts/proxy`, `assets/resultados/proxy`, `assets/capturas/lab-proxy`; entrega con horas reales; teoría relacionada.

- [ ] **Step 3: Navegación e índices**

En `mkdocs.yml`, tras la actividad de firewall:

```yaml
          - Apache como proxy: tema4/actividades/proxy-apache.md
```

En `docs/tema4/index.md`: botón del enunciado y del informe, entrada en Actividades, y nota actualizada (4.3 cubierto; actividades de firewall y proxy ejecutadas en la VM).

Añadir al final de `docs/tema4/teoria/proxy.md` la admonición que enlaza a la actividad:

```markdown
!!! tip "Actividad relacionada"
    [Apache como proxy](../actividades/proxy-apache.md) resuelve el proxy inverso,
    el balanceo con `mod_proxy_balancer` y el enmascarado de URL en GNS3.
```

En `docs/recursos/pdfs.md`: enunciado (`lab-proxy-actividad.pdf`) e informe (`informe-proxy.pdf`).
En `docs/recursos/descargas.md`: añadir a las líneas de actividades e informes.

- [ ] **Step 4: Verificar**

```bash
bash scripts/prepare_docs_assets.sh
.venv/bin/mkdocs build --strict
.venv/bin/mkdocs build -f mkdocs.offline.yml -d site-offline --strict
test -f docs/assets/pdf/lab-proxy-actividad.pdf
test -f docs/assets/pdf/informe-proxy.pdf
grep -c "lab-proxy" site/search/search_index.json
```

Esperado: ambos builds en verde y los términos presentes en el índice de búsqueda.

- [ ] **Step 5: Commit**

```bash
git add docs mkdocs.yml scripts/prepare_docs_assets.sh
git commit -m "docs(tema4): publicar la actividad de Apache como proxy"
```

---

### Task 9: Notas del repositorio, verificación final y despliegue

**Files:**
- Modify: `AGENTS.md`
- Modify: `docs/superpowers/specs/2026-12-09-actividad-proxy-design.md` (estado)

- [ ] **Step 1: Actualizar `AGENTS.md`**

En el mapa del repositorio, añadir `SRDSI_T4-3.pdf` y `actividad-proxy/` (con `infra/`, `configs/`, `scripts/`, `capturas/`, `resultados/`, `informe/`). En «Tema 4», añadir una subsección con: topología, IPs, imágenes, proyecto prístino + inyección de hosts, certificado sin SAN, `/root` volumen, `retry`, restricción del gestor y la trampa del 8080. En «Limitaciones y gotchas», las que apliquen. En el mapa de `docs/`, añadir `docs/tema4/teoria/proxy.md` y `docs/tema4/actividades/proxy-apache.md`.

- [ ] **Step 2: Verificación completa**

```bash
bash scripts/prepare_docs_assets.sh
.venv/bin/mkdocs build --strict
.venv/bin/mkdocs build -f mkdocs.offline.yml -d site-offline --strict
```

Esperado: sin avisos, `site/` y `site-offline/` generados.

- [ ] **Step 3: Revisar el diff**

```bash
git status --short
git diff --stat
```

Esperado: solo material nuevo/modificado previsto; ni `docs/assets/`, ni `site/`, ni VM, ni `iptermlog`, ni `proxy-web-apache` extraído.

- [ ] **Step 4: Commit, push y despliegue**

```bash
git add AGENTS.md docs/superpowers/specs/2026-12-09-actividad-proxy-design.md docs/superpowers/plans/2026-12-09-actividad-proxy.md
git commit -m "docs: notas y estado del diseño de la actividad de proxy"
git push origin main
gh run list --workflow docs.yml --limit 1
```

Esperado: workflow en verde. Comprobar el sitio publicado y que `https://kingjorjai.github.io/EHU-SRDSI/tema4/actividades/proxy-apache/` y `.../tema4/teoria/proxy/` cargan, con los PDFs y las figuras.

- [ ] **Step 5: Cerrar la VM**

```bash
ssh SRDSI 'sudo shutdown -h now' || VBoxManage controlvm "SRDSI-Debian11-GNS3" poweroff
```
