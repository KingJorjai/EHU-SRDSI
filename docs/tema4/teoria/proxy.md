# Servidores proxy

Un **servidor proxy** es un proceso intermediario que actúa a la vez como cliente y como servidor: recibe peticiones en nombre de otros clientes y las atiende él mismo o las reenvía a terceros, posiblemente modificando la petición o la respuesta (RFC 3040). Rompe la comunicación directa cliente-servidor en dos conexiones y se coloca en el punto por el que pasa todo el tráfico.

[:material-file-pdf-box: Transparencias — 4.3 Servidores proxy (PDF)](../../assets/pdf/SRDSI_T4-3.pdf#page=6){ .md-button }

## Proxy dedicado (*dedicated proxy server*)

Muchos proxies forman parte de un **firewall de aplicación** como agentes proxy. Otros funcionan de forma independiente para **liberar de carga al firewall** y realizar filtrados especiales e identificación de usuarios: son los *dedicated proxy servers*.

La diferencia clave es la dirección de la intermediación:

- **Proxy directo o *forward proxy***: el cliente no contacta con el servidor, sino con el proxy, que es quien se conecta al servidor. El servidor no ve al cliente; el cliente gana **anonimato** y la organización puede filtrar y registrar la salida.
- **Proxy inverso (*reverse proxy*)**: los usuarios externos no contactan con el servidor interno, sino con el proxy, que reenvía la petición. El servidor queda oculto y protegido; el proxy puede cachear, balancear y acelerar TLS.

| | *Forward proxy* | *Reverse proxy* |
| --- | --- | --- |
| Protege | Al cliente | Al servidor |
| Quién lo configura | El cliente o la red | El administrador del servicio |
| Ven el tráfico | Interno → Internet | Internet → interno |
| Usos típicos | Filtrado de salida, caché, anonimato | Publicación web, balanceo, caché, TLS |

## Funciones

### Caché (*proxy cache*)

Es la función original para el servicio web. El proxy guarda copias de la información recibida tras cada petición y, si llega otra petición de la misma información **vigente**, la sirve directamente. Ahorra ancho de banda de la conexión de red y reduce los tiempos de respuesta.

### Seguridad

El proxy gestiona toda la comunicación entre los usuarios y un servicio:

- bloquea URIs y filtra o bloquea contenido no deseado;
- mantiene **registros de actividad** de los usuarios;
- **autentica** a los usuarios;
- **oculta la red interna**, que se presenta como una única máquina;
- **decrementa la carga del firewall**, porque el filtrado de aplicación lo asume el proxy.

### Privacidad

Un **proxy anónimo** permite navegar sin revelar la IP del cliente al servidor de destino. Es la cara opuesta del registro y la autenticación: la misma tecnología que da anonimato permite identificar y auditar a los usuarios de una organización.

## Tipos

- **Transparente**: invisible para el usuario final, sin configuración en el cliente. El tráfico se **intercepta y redirige** al proxy.
- **No transparente**: exige configurar la aplicación cliente para enviar todo el tráfico al proxy. Permite **autenticación de usuarios** y es más seguro.
- **Basado en SOCKS** (RFC 1928), en desuso: protocolo genérico que permite hacer proxy de aplicaciones y servicios distintos. Es transparente y **no examina el contenido** del paquete.

## Proxy web / caché web / proxy HTTP

Es el proxy específico para **HTTP/HTTPS** (opcionalmente FTP). Sus funciones típicas son:

- caché de contenidos web estáticos;
- filtrado de contenidos y protección antimalware;
- autenticación y control de accesos;
- **inspección SSL** (*SSL inspection / HTTPS interception*): descifra, examina y vuelve a cifrar;
- reducir la carga del servidor original, el tráfico y la latencia.

### Caché HTTP en acción

El servidor original marca la vigencia con `Cache-Control: max-age`. El proxy sirve la copia mientras está vigente y, cuando caduca, **valida** con `If-Modified-Since`. Si el recurso no ha cambiado, el origen responde `304 Not Modified` y el proxy renueva la copia sin volver a descargarla.

```text
GET /image.jpg            → 200 OK, Cache-Control: max-age=10
GET /image.jpg            → servido desde caché (0 s)
GET /image.jpg            → 200 OK, Cache-Control: max-age=100
GET /image.jpg            → servido desde caché (0 s)
GET /image.jpg            → caducado: If-Modified-Since
                          → 304 Not Modified, max-age=100
```

## Jerarquías de proxies

Para reducir el **cuello de botella** y distribuir la caché entre varios equipos se organizan jerarquías: caché del navegador, caché del proxy de la LAN, caché del ISP y **caché del proxy inverso** del servidor de destino. Cada nivel comparte objetos con su ámbito.

La coordinación entre cachés necesita protocolos específicos:

- **ICP** (*Internet Cache Protocol*, RFC 2186);
- **HTCP** (*Hypertext Caching Protocol*, RFC 2756).

En la jerarquía aparecen tres papeles: **parent** (padre, al que se consulta hacia arriba), **sibling** (hermano, con el que se comparte) y **child** (hijo, que consulta al proxy superior).

## Proxy inverso

El proxy inverso es el intermediario para los **usuarios externos** que acceden a un servidor interno: reenvía sus solicitudes de forma indirecta. Sus ventajas:

- **protege al servidor interno** de un ataque directo, porque no es alcanzable desde fuera;
- si opera con **caché**, disminuye la carga del servidor web interno, sobre todo con contenido estático;
- realiza **balanceo de carga** entre varios servidores internos;
- puede disponer de hardware de **aceleración SSL**, que libera al servidor interno de las tareas de cifrado y descifrado.

En una arquitectura con DMZ, el proxy inverso es el servicio publicado en la zona desmilitarizada: los clientes solo ven el *frontend*, y las réplicas del servidor web quedan en la red interna.

!!! tip "Actividad relacionada"
    La actividad de [Apache como proxy](../actividades/proxy-apache.md) pone en práctica estas ideas con GNS3: proxy inverso, cabeceras `X-Forwarded-*`, TLS, balanceo de carga y enmascarado de una URL.
