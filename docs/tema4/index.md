# Tema 4 — Seguridad operacional

Mecanismos que protegen la **operativa** de la red: cortafuegos, servidores proxy, detección y prevención de intrusiones, VPN y gestión unificada. El objetivo no es solo impedir intrusiones, sino reducir la superficie de ataque y tener visibilidad y control sobre lo que ocurre en la red.

En este repositorio están disponibles las transparencias de **4.1 Introducción**, **4.2 Firewalls** y **4.3 Servidores proxy**, junto con la actividad de firewall con `iptables` y GNS3.

[:material-file-pdf-box: Transparencias — Tema 4 (4.1 y 4.2) (PDF)](../assets/pdf/SRDSI_T4-1-2.pdf){ .md-button }
[:material-file-pdf-box: Transparencias — 4.3 Servidores proxy (PDF)](../assets/pdf/SRDSI_T4-3.pdf){ .md-button }
[:material-file-pdf-box: Enunciado — Actividad firewall (PDF)](../assets/pdf/lab-firewall-actividad.pdf){ .md-button }
[:material-file-pdf-box: Informe de la actividad firewall (PDF)](../assets/pdf/informe-firewall.pdf){ .md-button }
[:material-file-pdf-box: Enunciado — Actividad Apache proxy (PDF)](../assets/pdf/lab-proxy-actividad.pdf){ .md-button }
[:material-file-pdf-box: Informe de la actividad Apache proxy (PDF)](../assets/pdf/informe-proxy.pdf){ .md-button }

## Teoría

- [Introducción a la seguridad operacional](teoria/seguridad-operacional.md): qué protege, mecanismos que integra y defensa en profundidad.
- [Firewalls](teoria/firewalls.md): tipos de filtrado, clasificación, topologías, recomendaciones y su traducción a `iptables`.
- [Servidores proxy](teoria/proxy.md): proxy directo e inverso, funciones, tipos, caché HTTP, jerarquías y balanceo.

## Actividades

- [Actividad firewall con iptables](actividades/firewall.md): red con DMZ, políticas de filtrado, NAT y análisis del tráfico con GNS3 y Wireshark. **Resuelta y verificada en la VM**.
- [Apache como proxy](actividades/proxy-apache.md): proxy inverso, cabeceras `X-Forwarded-*`, TLS, balanceo de carga, gestor y enmascarado de URL. **Resuelta y verificada en la VM**.

!!! note "Alcance del material"
    Las transparencias cubren **4.1 Introducción**, **4.2 Firewalls** y **4.3 Servidores proxy**. Los apartados **4.4 IDS/IPS**, **4.5 VPN** y **4.6 Gestión unificada** se consultan en el material oficial de eGela.

!!! warning "Las actividades necesitan la VM"
    Las actividades se ejecutan sobre la VM Debian con GNS3, el contenedor `iptermlog.tar.gz` y los proyectos `srdsi-firewall` y `proxy-web-apache`. En este repositorio están resueltas con resultados reales; los pasos que requieren ese entorno están marcados como **VM**.
