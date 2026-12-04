# Firewalls

Un **cortafuegos** (*firewall*) es un dispositivo y/o proceso que inspecciona y controla el tráfico de información entre redes o máquinas con distinto nivel de confianza. Separa un dominio **no confiable** (*untrusted*) de otro **confiable** (*trusted*).

[:material-file-pdf-box: Transparencias — 4.2 Firewalls (PDF)](../../assets/pdf/SRDSI_T4-1-2.pdf#page=6){ .md-button }

## Requisitos

Para que un cortafuegos sea efectivo:

1. **Todo** el tráfico de entrada y salida de la red interna debe pasar a través de él.
2. Solo puede atravesarlo el tráfico **permitido por la política de seguridad**, tanto entrante (*inbound*) como saliente (*outbound*).
3. Debe ser **inmune a intrusiones**: si se compromete, desaparece la protección.

La referencia habitual son las RFC 2647 y 2979, la RFC 4890 para ICMP y la guía **NIST SP 800-41r1**.

!!! warning "Limitaciones"
    - No protege de ataques que **no pasan** por él (USB, Wi-Fi, acceso físico).
    - No protege frente a **amenazas internas** ni frente a lo que la política no contempla.
    - Puede ser un **cuello de botella**.
    - Obliga a prescindir de servicios difíciles de filtrar (RPC, FTP clásico).
    - Una **configuración errónea** o una administración deficiente lo inutilizan.

## Tipos de filtrado

### Filtrado de paquetes (*packet filtering*)

Funciona a nivel de IP, MAC y transporte. Aplica un conjunto de reglas estáticas (*ACLs*) que deciden, paquete a paquete, si se acepta o se deniega. Solo mira la **cabecera**: direcciones origen y destino, protocolo, puertos, *flags* e interfaz.

- **Ventajas**: alto rendimiento y reglas sencillas.
- **Inconvenientes**: configuraciones grandes y difíciles de mantener; no examina el contenido; es vulnerable a ataques que explotan TCP/IP o la capa de aplicación; no entiende el estado de la conexión (*stateless*).

### Inspección de estados (*stateful inspection*)

Trabaja a nivel de transporte y mantiene una **tabla de estados** por cada conexión TCP (y pseudo-conexión UDP) aceptada. Solo deja pasar paquetes que pertenecen a una conexión registrada y que encajan con el estado esperado (*established*, *closed*, *reset*, *negotiating*).

- **Ventaja**: mucho más seguro que el filtrado estático, sin renunciar a un rendimiento razonable.
- **Inconvenientes**: peor rendimiento con mucho tráfico; no protege de ataques de aplicación; el comportamiento depende del fabricante.

### Inspección profunda de paquetes (*DPI*)

Evoluciona el *stateful inspection* hacia la **capa de aplicación**: analiza la actividad de los protocolos y la compara con patrones para detectar incumplimientos, firmas de malware, *spam*, DoS o intrusiones. El *deep content inspection* sigue el contenido repartido en varios paquetes.

- **Limitación**: no puede analizar datos cifrados, comprimidos o codificados, y consume muchos recursos.
- Es la base de los **próximos firewalls de aplicación** y de parte de los IDS/IPS.

### Pasarela de aplicación (*application-proxy gateway*)

Contiene un **agente proxy** que actúa de intermediario: no existe conexión directa entre cliente y servidor, sino dos conexiones separadas (cliente–proxy y proxy–servidor). Examina cabeceras y datos de aplicación, y retransmite solo lo permitido.

- **Ventajas**: aislamiento total (las IP internas no son visibles), autenticación de usuarios, mayor capacidad de registro y posibilidad de inspeccionar TLS (*SSL inspection*: descifra, examina y vuelve a cifrar).
- **Inconvenientes**: menos flexible y más lento; necesita un proxy específico por protocolo; menor rendimiento.

| Tipo | Nivel | Estado | Examina contenido | Rendimiento |
| --- | --- | --- | --- | --- |
| Filtrado de paquetes | IP/transporte | No | No | Alto |
| *Stateful inspection* | Transporte | Sí (tabla) | No | Medio-alto |
| DPI / firewall de aplicación | Aplicación | Sí + patrones | Sí | Medio-bajo |
| Pasarela proxy | Aplicación | Sí (dos conexiones) | Sí, con proxy por protocolo | Bajo |

## Clasificación por ubicación

- **Dedicados**: hardware específico.
- **Integrados**: dentro de otro equipo, por ejemplo un router.
- **Basados en servidores de red**: software firewall sobre un servidor.
- **Personales**: aplicación en el equipo del usuario.
- **Distribuidos**: agentes en los equipos con gestión centralizada.

## Topologías

| Topología | Descripción | Ventajas | Limitaciones |
| --- | --- | --- | --- |
| ***Screening router*** | Router de frontera con filtrado de paquetes. | Simple y efectivo como primera defensa. | Toda la seguridad depende de sus reglas; no oculta direcciones (salvo NAT); poca monitorización. |
| ***Screened host*** (*bastion host*) | El router dirige todo el tráfico al *host* bastión, único accesible desde el exterior. | Flexible: el router puede dar servicio a hosts internos para lo que el bastión no soporta. | Un solo punto de entrada; el bastión debe estar muy endurecido. |
| ***Dual-homed host*** | Host bastión con dos NIC y reenvío IP deshabilitado; todo el tráfico atraviesa físicamente el equipo. | Dos niveles de protección con coste mínimo. | Si cae, se pierde la conexión; puede sobrecargarse. |
| ***Screened subnet*** (DMZ) | Subred intermedia con los servicios públicos, entre dos routers de filtrado. | Arquitectura dominante: tres niveles de defensa; la red interna no es visible desde Internet. | Cara de implementar y compleja de gestionar. |

En la **DMZ** se publican los servicios accesibles desde Internet (web, correo, proxy inverso). La DMZ es alcanzable desde fuera, pero **no puede iniciar conexiones hacia la red interna**. Los dos *screening routers* ocultan mutuamente las redes: el externo solo anuncia la subred protegida a Internet y el interno solo la anuncia a la red interna.

## Recomendaciones

- Preferir un firewall **a nivel de aplicación**.
- **No permitir** el acceso desde el exterior al propio firewall para configuración o gestión.
- Si el firewall es software: endurecer el sistema operativo, actualizarlo, eliminar software y *scripts* de arranque innecesarios, ejecutar los *daemons* sin privilegios (y *chroot* si es posible) e instalar un verificador de integridad (HIDS).
- Activar las protecciones **anti-IP-spoofing** si están disponibles.
- **Monitorizar y registrar** todos los accesos; analizar los *logs*.
- Separar servicios públicos e internos (*split DNS*, servidor DNS reducido en la DMZ).
- Endurecer los servidores de la DMZ (*bastion hosts*).
- **Denegar por defecto** y permitir solo lo necesario.
- Restringir la **salida**: no dar acceso saliente ilimitado a los sistemas internos (ahorra ancho de banda, evita ataques desde equipos comprometidos y limita fugas de información).
- Permitir conexiones entrantes solo a servidores y puertos concretos de la DMZ y restringir su salida a puertos conocidos.
- Aplicar **NAT** para ocultar las direcciones internas.
- Encaminar el correo SMTP a un **SMTP gateway** que filtre y encamine; denegar ICMP; bloquear Telnet entrante (especialmente a los servidores de nombres) y el acceso externo a servicios web de uso interno.

## De la teoría a `iptables`

La actividad utiliza **Netfilter** mediante `iptables`. Las tablas y cadenas que aparecen en el enunciado son:

| Tabla | Cadena | Para qué sirve |
| --- | --- | --- |
| `filter` | `INPUT` | Paquetes dirigidos a un proceso local. |
| `filter` | `OUTPUT` | Paquetes originados por un proceso local. |
| `filter` | `FORWARD` | Paquetes encaminados que ni se originan ni terminan en el equipo. |
| `nat` | `PREROUTING` | Cambia la dirección de destino al entrar (DNAT). |
| `nat` | `POSTROUTING` | Cambia la dirección de origen antes de salir (SNAT/MASQUERADE). |
| `nat` | `OUTPUT` | NAT de paquetes originados localmente. |

Sintaxis general:

```bash
iptables [-t tabla] operación [cadena] [filtros] [-j acción]
```

Con política por defecto `DROP`, las reglas suelen ir por parejas para permitir la solicitud y la respuesta. Cuanto más específica sea la regla, mejor:

```bash
iptables -A FORWARD -i eth1 -s 10.0.0.1 -o eth0 -d 8.8.8.8 \
  -p udp --dport 53 -j ACCEPT
```

es preferible a:

```bash
iptables -A FORWARD -p udp --dport 53 -j ACCEPT
```

El estado de las conexiones se consulta con `conntrack`; los registros se escriben con el objetivo `LOG` y un prefijo descriptivo.

!!! tip "Siguiente paso"
    La [actividad de firewall](../actividades/firewall.md) aplica todo esto sobre una red con LAN, DMZ, Internet y sucursal remota.
