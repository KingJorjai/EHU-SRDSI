# Introducción a la seguridad operacional

La **seguridad operacional** integra diversos elementos y sistemas para proteger la operativa de una red: reducir los intentos de intrusión y disuadir a los atacantes, tanto internos como externos. No es un producto único, sino un conjunto de mecanismos coordinados con la política de seguridad.

[:material-file-pdf-box: Transparencias — 4.1 Introducción (PDF)](../../assets/pdf/SRDSI_T4-1-2.pdf#page=5){ .md-button }

## Qué integra

| Mecanismo | Función principal |
| --- | --- |
| **Firewall** | Controla el tráfico entre redes o equipos con distinto nivel de confianza. |
| **IDS/IPS** | Detecta y, en su caso, bloquea actividad anómala o maliciosa. |
| **VPN** | Protege las comunicaciones entre sedes o usuarios remotos sobre redes no confiables. |
| **Proxy** | Intermedia las conexiones, oculta la topología interna y permite aplicar políticas por aplicación. |
| **Antivirus, antispam, SMTP *gateway*, filtrado web** | Inspeccionan contenido y bloquean amenazas en servicios concretos. |
| **QoS, monitorización, centralización de *logs*, gestión de ancho de banda** | Mantienen visibilidad, disponibilidad y capacidad de respuesta. |
| **NAC** | Controla qué dispositivos pueden conectarse a la red y con qué condiciones. |
| **DLP** | Evita la fuga de información sensible. |

## Defensa en profundidad

Los mecanismos anteriores se solapan a propósito. Un firewall filtra en el perímetro, pero no ve el tráfico interno ni protege frente a un usuario que conecta un USB; un IDS detecta patrones, pero no sustituye a una política de acceso; una VPN cifra el transporte, pero no autentica por sí sola a los usuarios finales. La seguridad operacional combina capas para que el fallo de una no deje la red sin protección.

!!! tip "Idea clave"
    Proteger la operativa es también **gestionarla**: inventario, parches, registros, monitorización y respuesta. Un control que no se actualiza ni se revisa deja de ser un control.

## Relación con los temas anteriores

- El **Tema 1** aporta los mecanismos criptográficos (claves, certificados, firmas) que usan VPN y proxies TLS.
- El **Tema 2** estudia la protección del canal (TLS/DTLS, IPsec, SSH), base de las VPN.
- El **Tema 3** endurece los servicios expuestos; la seguridad operacional decide **qué tráfico** puede llegar a esos servicios.

## Siguiente paso

La parte con más peso de estas transparencias es el [firewall](firewalls.md): tipos de filtrado, topologías y recomendaciones. La actividad asociada se resuelve con [iptables sobre una red con DMZ](../actividades/firewall.md).
