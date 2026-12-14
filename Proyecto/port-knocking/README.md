# Proyecto SRDSI #16 — Port Knocking y SPA (fwknop)

**Autores:** Jorge Arévalo y Jon González  
**Asignatura:** Seguridad, Rendimiento y Disponibilidad de Servicios e Infraestructuras (UPV/EHU)

Proyecto sobre **Port Knocking** y **Single Packet Authorization** con `fwknop`, con una demostración real en dos VM Debian 13.

**Presentación:** 10 minutos, sin demostración online.
**Entrega:** `informe/informe.pdf` y `presentacion/presentacion.pdf`. La
bitácora de reproducción está integrada como anexo A del informe; la copia de
`bitacora/bitacora.pdf` queda como versión de trabajo.

## Estructura

```text
port-knocking/
├── informe/
│   ├── informe.md          # memoria
│   ├── informe.pdf         # memoria compilada
│   ├── img/                # capturas incluidas en la memoria
│   ├── diagramas/          # TikZ: arquitectura y paquete SPA
│   ├── iflatex/            # plantilla UPV/EHU
│   └── Makefile
├── presentacion/
│   ├── presentacion.md     # fuente de las diapositivas
│   ├── presentacion.pdf    # PDF de la presentación
│   ├── guion.md            # guion del orador y reparto por diapositiva
│   ├── img/
│   └── Makefile
├── bitacora/
│   ├── bitacora.md         # comandos y salidas paso a paso
│   ├── bitacora.pdf        # PDF de la bitácora
│   └── Makefile
└── lab/
    ├── setup-server.sh     # configuración de VM1 (firewall, knockd, fwknopd)
    ├── knockd.conf         # secuencia 7000,8000,9000
    ├── access.conf         # claves SPA
    ├── run-tests.sh        # pruebas completas desde el host
    ├── evidencias.sh       # reglas, fw-list y journal
    ├── persistencia.sh     # unidades systemd para sobrevivir al reinicio
    ├── firewall-base.sh    # reglas base (PROTECTED + INPUT)
    ├── portknocking-firewall.service
    ├── portknocking-http.service
    ├── capturas/           # .pcapng y capturas de Wireshark
    └── resultados/         # pruebas, nmap, evidencias y persistencia
```

## Reproducción

### 1. Servidor (VM1, 192.168.56.110)

```bash
sudo apt-get install iptables knockd fwknop-server
sudo bash lab/setup-server.sh
```

El script:

- configura `fwknopd` en modo UDP (puerto 62201);
- instala `knockd.conf` y `access.conf`;
- crea la cadena `PROTECTED` con `DROP` para `tcp/8080`;
- arranca un servidor HTTP de prueba en `8080`;
- habilita y reinicia `knockd` y `fwknop-server`.

### 2. Cliente (VM2, 192.168.56.111)

```bash
sudo apt-get install knockd fwknop-client
```

### 3. Pruebas

Desde el host, con las dos VM encendidas:

```bash
bash lab/run-tests.sh      # casos funcionales
bash lab/evidencias.sh     # reglas, fw-list y journal
```

Genera `lab/resultados/pruebas.txt` (sin knock, secuencia, timeout, SPA, HMAC incorrecta y replay) y `lab/resultados/evidencias.txt`.

Para que el proyecto sobreviva a un reinicio, en la VM1:

```bash
sudo bash lab/persistencia.sh
```

## Evidencias

- `lab/capturas/knockd.pcapng`: secuencia `7000,8000,9000` y acceso HTTP.
- `lab/capturas/fwknop.pcapng`: un datagrama UDP 62201 y acceso HTTP.
- `lab/capturas/01-wireshark-knockd.png` y `02-wireshark-fwknop.png`.
- `lab/resultados/pruebas.txt`: salida real de las pruebas funcionales.
- `lab/resultados/nmap.txt`: `filtered` antes de autorizar y `open` tras knock/SPA.
- `lab/resultados/evidencias.txt`: reglas `iptables`, `fw-list` y journal (HMAC/replay).
- `lab/resultados/persistencia.txt`: estado tras reiniciar la VM1.

## Notas

- `fwknopd` funciona en modo servidor UDP (puerto 62201).
- Se protege HTTP en `8080` en lugar de SSH para no perder la sesión de administración; el procedimiento es idéntico para `tcp/22`.
- Fecha de presentación: **16-17/12/2026**, de 9:30 a 11:00.

## Compilar

```bash
cd informe && make informe
cd ../presentacion && make presentacion
cd ../bitacora && make bitacora
```
