# Actividad «Apache como proxy» y teoría 4.3 — Diseño

Fecha: 2026-12-09
Estado: aprobado (2026-12-09)

## Intención y por qué

El sitio documenta 4.1 y 4.2 y declara que 4.3 no está. Además, la actividad
de proxy de Tema 4 nunca se ha resuelto en el repositorio. Con los materiales
nuevos (`SRDSI_T4-3.pdf`, `Lab_proxy.pdf`, `proxy-web-apache.tar.gz`) se puede
cerrar el hueco y publicar la práctica resuelta con evidencia real, del mismo
modo que se hizo con la actividad de firewall.

El enfoque elegido por el autor es el **guiado** (B): hacer la práctica con
consolas reales y capturas de pantalla paso a paso, como espera el enunciado,
pero apoyándose en el arnés de captura ya probado en la actividad MACsec
(Xvfb + openbox + lxterminal + scrot) para que las capturas sean
reproducibles y no dependan de un escritorio interactivo.

## Objetivos

1. **Teoría 4.3**: `docs/tema4/teoria/proxy.md` con el resumen de las 16
   páginas del PDF (proxy dedicado, funciones, tipos, proxy web, caché,
   jerarquías, proxy inverso) y enlaces con ancla al PDF.
2. **Materiales**: `Tema 4: Seguridad operacional/actividad-proxy/` con
   enunciado, proyecto GNS3 versionado, configuraciones, scripts, capturas,
   resultados e informe.
3. **Actividad resuelta**: los tres ejercicios del enunciado (reverse proxy +
   cabeceras + TLS; balanceo de carga; enmascarado de URL), con configuración
   real aplicada y evidencia capturada.
4. **Informe PDF**: `informe/informe.md` → `informe.pdf` con el estilo
   `ifreport` que usan las demás actividades, incluido el tiempo dedicado.
5. **Sitio**: nueva página de teoría y de actividad en `nav`, actualización de
   `tema4/index.md`, `recursos/pdfs.md`, `recursos/descargas.md`,
   `scripts/prepare_docs_assets.sh` y las notas de `AGENTS.md`.
6. **Verificación**: builds `--strict` online y offline, y despliegue en Pages
   comprobado.

## No objetivos

- Reemitir certificados ni tocar la CA del proyecto (no hay clave privada de
  `CA-SRDSI`).
- Documentar 4.4 IDS/IPS, 4.5 VPN ni 4.6 Gestión unificada.
- Rehacer o modificar la actividad firewall.
- Versionar la VM, su `.zip` ni `iptermlog.tar.gz`.

## Restricciones y hechos comprobados

- La VM `SRDSI-Debian11-GNS3` está **apagada** (2 GB, Debian 64-bit). Hay que
  arrancarla para toda la fase de laboratorio.
- El proyecto ya trae: FW de tres patas (`10.1.1.1` LAN, `10.0.0.1` DMZ,
  `203.0.113.24` Internet), `proxyweb` (`10.0.0.100`), `s_backend-1/2/3`
  (`10.1.1.101-103`), `cliente1` (`192.0.1.125`), `cliente2`
  (`192.0.2.125`) e `INTERNET` (`203.0.113.23`). Los `index.html` de los tres
  backends ya están personalizados y `proxyweb` ya tiene
  `/etc/apache2/certificados/{proxy.crt,proxy.key,ca-root.crt}`.
- `ProxyPreserveHost`, `mod_proxy_balancer`, `lbmethod_*` y TLS **no** están
  configurados: todo el trabajo de Apache está pendiente.
- Imágenes Docker referenciadas: `iptermplus:latest` (FW, cliente2),
  `iptermpluswebssh:latest` (proxyweb y backends), `gns3/webterm:latest`
  (cliente1) y `gns3/ipterm:latest` (INTERNET). Hay que comprobar que existen
  en la VM y cargar/retag si faltan; `iptermlog.tar.gz` solo contiene
  `iptermlog:latest`.
- En los nodos Docker de GNS3, `/root` es un volumen: copiar a `/tmp`.
- `proxy.crt` es `CN=frontend.srdsi.lab`, **sin SAN**, emitido por `CA-SRDSI`
  (válido hasta 2029). El navegador puede exigir excepción; `curl`/`lynx` con
  `ca-root.crt` validan.
- El host no tiene `tcpdump`; las capturas se hacen con `dumpcap` dentro de
  los contenedores y se analizan con `tshark` en el host.
- Capturas de consola: patrón de `Tema 2 .../actividad-macsec/screenshot-terminal.sh`
  (`Xvfb :99`, `openbox`, `lxterminal`, `scrot`), ejecutado **dentro de la VM**.
- El proyecto GNS3 ocupa 220 KB y se versiona; el `.zip` de la VM y
  `iptermlog.tar.gz` siguen ignorados por git.

## Enfoque

**B — guiado con capturas reales.** La configuración se escribe en ficheros del
repositorio y se aplica en los contenedores con `docker exec`; las
comprobaciones se ejecutan en sesiones reales y se capturan con el arnés de
Xvfb, de modo que cada figura muestra una consola auténtica con el comando y su
salida. Se descartan A (solo headless, menos fiel al enunciado) y C (híbrido,
redundante).

## Diseño

### Estructura de ficheros

```
Tema 4: Seguridad operacional/
  SRDSI_T4-3.pdf                          # transparencias (nuevo)
  actividad-proxy/
    Lab_proxy.pdf                         # enunciado
    infra/proxy-web-apache.tar.gz         # proyecto GNS3 versionado
    configs/
      proxyweb/frontend-tls.conf
      proxyweb/balanceo.conf
      proxyweb/servicio.conf
      proxyweb/sitio-8080.conf
      proxyweb/hosts
      proxyweb/ports.conf
      clientes/hosts                     # servicio.srdsi.lab -> 203.0.113.24
      README.md                           # qué se aplica y en qué nodo
    scripts/
      nodo.sh                             # docker exec por hostname
      setup-proxy.sh                      # aplica todas las configuraciones
      run-ejercicio1.sh                   # comprobaciones + evidencias
      run-ejercicio2.sh
      run-ejercicio3.sh
      capturar-cabeceras.sh               # dumpcap/tshark en el proxy y backend
      screenshot-terminal.sh              # arnés Xvfb + scrot (adaptado)
      screenshot-wireshark.sh
    capturas/
      pantallazos/*.png
      *.pcap, *.txt
    resultados/*.txt
    informe/
      informe.md
      informe.pdf
      Makefile
      iflatex/                            # clase ifreport, como en firewall
      img/                                # figuras que usa el informe
```

### Fases

1. **Teoría 4.3.** OCR de las 16 páginas → resumen en español con tablas
   (tipos, funciones, forward vs. reverse), admoniciones y enlaces
   `../../assets/pdf/SRDSI_T4-3.pdf#page=N`.
2. **Infra.** Copiar `SRDSI_T4-3.pdf` y `Lab_proxy.pdf` a sus destinos, mover
   el tar a `infra/`, arrancar la VM, verificar/actualizar imágenes Docker,
   extraer el proyecto en `~/GNS3/projects`, arrancar GNS3 sin actualizar y
   abrir el proyecto.
3. **Ejercicio 1 — reverse proxy.** `frontend.srdsi.lab` → `s_backend-1`:
   `a2enmod proxy proxy_http`, `/etc/hosts` de `proxyweb`, vhost con
   `ProxyRequests Off`, `ProxyPreserveHost Off`, `ProxyPass`/`ProxyPassReverse`.
   Comprobación con `curl`/`lynx` desde `proxyweb`, `cliente1` y `cliente2`.
   Captura de las cabeceras `X-Forwarded-For/Host/Server` en el backend y
   comparación con `ProxyPreserveHost On`. TLS con el certificado existente y
   redirección 80→443.
4. **Ejercicio 2 — balanceo.** `balancer://mycluster` con los tres backends,
   `loadfactor=2` en uno, `lbmethod=bybusyness`, `balancer-manager` en
   `/gestor-balanceo`; comprobar reparto, caída de un backend (503 y estado en
   el gestor), recuperación y restricción del gestor con `Require ip`.
5. **Ejercicio 3 — enmascarar URL.** El sitio **origen** `www.srdsi.lab:8080`
   se crea en la propia `proxyweb` (así lo indica el enunciado, paso 2), con
   `Listen 8080` y un vhost que sirve una página distintiva; no se toca el
   firewall ni se publica el 8080. Después, `servicio.srdsi.lab` (puerto 80) se
   configura como reverse proxy hacia `http://www.srdsi.lab:8080`. Los clientes
   solo conocen `servicio.srdsi.lab`; el acceso directo al 8080 se compara y se
   documenta como no accesible desde fuera.
6. **Capturas.** Ejecutar los scripts de captura por paso y guardar PNG en
   `capturas/pantallazos/`; las trazas de red, en `capturas/` y `resultados/`.
7. **Informe.** `informe.md` con introducción, entorno, los tres ejercicios,
   resultados, gotchas, conclusiones y una tabla de horas **medidas** durante
   la ejecución (inicio y fin por fase, sin estimaciones); `make informe` →
   PDF; revisión de calidad (`revision-calidad.md` si se sigue el patrón de
   firewall).
8. **Sitio.** `docs/tema4/teoria/proxy.md`,
   `docs/tema4/actividades/proxy-apache.md`, `nav`, `tema4/index.md`,
   `recursos/pdfs.md`, `recursos/descargas.md`,
   `scripts/prepare_docs_assets.sh` (PDF de teoría, enunciado, informe,
   capturas, configs, scripts) y `AGENTS.md`.
9. **Verificación y despliegue.** `bash scripts/prepare_docs_assets.sh`,
   `mkdocs build --strict`, `mkdocs build -f mkdocs.offline.yml --strict`,
   commit/push y comprobación del workflow `docs.yml`.

### Evidencia por ejercicio

| Ejercicio | Evidencias mínimas |
| --- | --- |
| 1 | `curl -v` desde `proxyweb` y desde los dos clientes; `Host` recibido en el backend con `ProxyPreserveHost` Off/On; tshark con `X-Forwarded-*`; `https://frontend` con `--cacert ca-root.crt`; `a2query -m` |
| 2 | 6 peticiones consecutivas mostrando reparto (y el doble peso del `loadfactor=2`); gestor con los tres miembros; backend parado → 503 y estado `Init/Error`; reinicio → recuperación; acceso al gestor permitido/denegado por IP |
| 3 | `curl -v http://www.srdsi.lab:8080` directo; `curl -v http://servicio.srdsi.lab` enmascarado; `Host` original en el backend; puerto 8080 no accesible desde clientes |

### Decisiones tomadas por el constructor

- **El tar de GNS3 se versiona sin modificar.** El proyecto original solo
  resuelve `frontend.srdsi.lab` y `balanceo.srdsi.lab` en los clientes. Por eso
  `setup-proxy.sh` inyecta en tiempo de ejecución `servicio.srdsi.lab` en
  `cliente1`/`cliente2` y `www.srdsi.lab` en `proxyweb`, y lo reaplica tras
  cada reinicio. El artefacto publicado sigue siendo el de eGela.
- Los vhosts, `ports.conf` y entradas de `/etc/hosts` viven en `configs/` y se
  aplican con `docker exec`; nada se edita solo dentro del contenedor.
- No se reemite el certificado: se usa `proxy.crt` + `ca-root.crt` y se
  documenta la limitación del SAN.
- Las horas del informe se **miden** durante la ejecución (inicio y fin por
  fase) y se vuelcan en la tabla; no se estiman ni se dejan como marcador.

### Gotchas que deben quedar documentados

- Certificado sin SAN: por qué puede avisar el navegador y cómo validar con
  `curl --cacert`.
- Reiniciar Apache tras `a2enmod`/`a2ensite` (`apache2ctl configtest` antes).
- `/root` como volumen en los nodos: usar `/tmp`.
- El DNAT 80/443 del FW base ya publica `proxyweb`; sin él, desde los clientes
  no se llega.
- `ProxyPreserveHost On` cambia el `Host` que ve el backend y puede romper el
  vhost si el nombre no resuelve allí.
- `balancer-manager` sin restricción es un riesgo; se limita con `Require ip`
  sobre `<Location>`.
- Para que un backend vuelva al balanceo hay que esperar el `retry` o forzar
  su estado desde el gestor (`Enable`).
- `lbmethod=bytraffic` está obsoleto en 2.4; se usa `bybusyness`.
- Los nombres `*.srdsi.lab` se resuelven por `/etc/hosts`, no por DNS.

### Riesgos y mitigación

| Riesgo | Mitigación |
| --- | --- |
| Faltan imágenes Docker | Comprobar `docker images`; cargar `iptermlog.tar.gz` y retag a los nombres que pide el proyecto, o sustituir la imagen en el `.gns3` (documentado) |
| La VM no arranca o GNS3 falla | Ajustar `vboxnet0` como en la actividad firewall; arrancar el servidor GNS3 con `auth = False` y `--daemon` |
| Navegadores rechazan el certificado | Usar `lynx`/`curl` para la comprobación TLS y documentar la excepción |
| Capturas no salen | Arnés Xvfb ya probado en MACsec; verificar `scrot` y `lxterminal` en la VM |
| Pérdida de trabajo al reiniciar nodos | Configs y scripts versionados; `setup-proxy.sh` reaplica todo |

### Criterios de aceptación

- [ ] `docs/tema4/teoria/proxy.md` cubre todo 4.3 y enlaza al PDF por páginas.
- [ ] La actividad publica los tres ejercicios con configuración y resultados
      reales; ningún resultado simulado.
- [ ] `mkdocs build --strict` y el build offline pasan.
- [ ] El informe PDF compila y no tiene marcadores pendientes.
- [ ] Los dos builds se publican y el workflow `docs.yml` termina en verde.
- [ ] `AGENTS.md` refleja el nuevo material y sus gotchas.

### Dejado al constructor

Redacción exacta de teoría y actividad, formato de tablas y admoniciones,
número y encuadre de las figuras, y el orden fino de las subsecciones del
informe.
