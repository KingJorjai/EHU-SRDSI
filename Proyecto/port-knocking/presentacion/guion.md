# Guion de la presentación: Port Knocking y SPA (fwknop)

Presentación de 10 minutos, sin demostración en directo. Las capturas y los
resultados que se muestran salen de la ejecución real en dos VM Debian 13
(`lab/capturas/` y `lab/resultados/` del proyecto). El objetivo de tiempo es
terminar el contenido en 9:30 y dejar unos 30 segundos de margen.

El reparto va en dos bloques seguidos, con un único relevo. Jorge abre con el
problema, el port knocking clásico y su captura. Jon toma el relevo en
`fwknop`, presenta la solución SPA y cierra con resultados y conclusiones.
Cada bloque dura 4:45.

| Diapositiva | Título | Quién | Duración | Acumulado |
| --- | --- | --- | --- | --- |
| 1 | Portada | Jorge | 0:15 | 0:15 |
| 2 | El problema | Jorge | 0:40 | 0:55 |
| 3 | Port knocking | Jorge | 0:45 | 1:40 |
| 4 | Single Packet Authorization | Jorge | 0:40 | 2:20 |
| 5 | Formato del paquete SPA | Jorge | 0:30 | 2:50 |
| 6 | Entorno de pruebas | Jorge | 0:25 | 3:15 |
| 7 | Arquitectura | Jorge | 0:25 | 3:40 |
| 8 | knockd: configuración | Jorge | 0:30 | 4:10 |
| 9 | knockd: captura | Jorge | 0:35 | 4:45 |
| 10 | fwknop: SPA | Jon | 0:45 | 5:30 |
| 11 | fwknop: captura | Jon | 0:30 | 6:00 |
| 12 | Resultados | Jon | 0:50 | 6:50 |
| 13 | nmap antes/después | Jon | 0:30 | 7:20 |
| 14 | Ataques y límites | Jon | 0:45 | 8:05 |
| 15 | Conclusiones | Jon | 0:50 | 8:55 |
| 16 | Bibliografía (1/2) | Jon | 0:20 | 9:15 |
| 17 | Bibliografía (2/2) | Jon | 0:15 | 9:30 |

## Diapositiva 1. Portada · Jorge · 0:15

Buenos días. Somos Jorge Arévalo y Jon González. Nuestro proyecto trata de
ocultar un servicio tras el cortafuegos y abrirlo solo ante una petición
válida, con port knocking y con SPA mediante fwknop.

## Diapositiva 2. El problema · Jorge · 0:40

Un servicio expuesto, como SSH o un panel web, recibe escaneos y fuerza bruta
de forma constante. Además, un puerto abierto ya da información: revela que
hay un servicio y, con el banner, qué tecnología y versión corren detrás.

Si el cortafuegos mantiene ese puerto cerrado por defecto, el escáner no ve
nada y se reduce el ruido de bots. Ahora bien, ocultar el servicio no
autentica a quien lo usa. Tiene que quedar claro desde el principio: esto es
una capa previa, no un sustituto de la autenticación.

## Diapositiva 3. Port knocking · Jorge · 0:45

La técnica clásica es el port knocking. El cortafuegos deja el servicio en
DROP y el cliente autorizado envía antes una secuencia de paquetes a unos
puertos acordados. En nuestro caso, 7000, 8000 y 9000, en ese orden.

El demonio `knockd` observa el tráfico y, si la secuencia llega completa
dentro de la ventana de tiempo, inserta una regla temporal que abre el
servicio solo para la IP de origen. Pasados unos segundos, la regla se borra.

El problema es evidente: la secuencia viaja en claro. Quien la capture puede
repetirla tal cual y conseguir que se le abra el servicio.

## Diapositiva 4. Single Packet Authorization · Jorge · 0:40

La alternativa es SPA, Single Packet Authorization, la idea que implementa
fwknop. Aquí ya no hay una secuencia que descubrir. Toda la petición va en un
único paquete, en el payload, cifrada: usuario, IP a autorizar, puerto,
timestamp y datos aleatorios, con un HMAC al final.

El servidor comprueba primero el HMAC. Si la clave no corresponde, descarta
el paquete sin abrir nada. Si es correcto, descifra, mira el timestamp y
comprueba que ese paquete no se ha usado antes. Solo entonces abre el
servicio, y también solo durante un tiempo limitado.

## Diapositiva 5. Formato del paquete SPA · Jorge · 0:30

Este es el formato del paquete. A la izquierda van los datos, con un SHA-256
y el HMAC. Después se cifra todo con Rijndael en modo CBC, se codifica en
base64 y se envía en un único datagrama UDP al 62201. Lo importante es el
orden: contenido cifrado y autenticado, y ningún puerto se abre hasta
verificar la petición completa.

## Diapositiva 6. Entorno de pruebas · Jorge · 0:25

Todo esto lo montamos en dos VM Debian 13 en red host-only. La VM1,
192.168.56.110, es el servidor: `knockd`, `fwknopd` y un HTTP en el 8080. La
VM2, 192.168.56.111, es el cliente, con `knock` y `fwknop`. Usamos el 8080 y
no SSH para no cerrar nuestra sesión de administración; el procedimiento
para el 22 sería el mismo.

## Diapositiva 7. Arquitectura · Jorge · 0:25

En el esquema se ve el flujo. El cliente envía el knock o la SPA al
cortafuegos, que mantiene el 8080 en DROP. `knockd` añade la regla temporal
en `PROTECTED` y `fwknopd` en `FWKNOP_INPUT`. Los demonios no sirven
contenido: solo autorizan y abren el hueco unos segundos.

## Diapositiva 8. knockd: configuración · Jorge · 0:30

Esta es la configuración de `knockd`. La secuencia es 7000, 8000, 9000, con
un timeout de 10 segundos entre paquetes y `tcpflags = syn`, es decir,
basta con paquetes SYN.

Al completarse la secuencia, el comando inserta en la cadena `PROTECTED` una
regla ACCEPT para la IP de origen contra el puerto 8080. El `cmd_timeout` es
también de 10 segundos, y el `stop_command` borra la regla cuando caduca.

## Diapositiva 9. knockd: captura · Jorge · 0:35

En Wireshark se ven los tres SYN a 7000, 8000 y 9000 en las seis primeras
filas, respondidos con RST/ACK. Después, la conexión al 8080 ya devuelve un
200. Funciona, pero la secuencia queda completa en la captura: quien la vea
puede reproducirla y abrir el servicio.

Esa es la foto del knock clásico. La mejora es un solo paquete cifrado, y
eso lo explica Jon.

## Diapositiva 10. fwknop: SPA · Jon · 0:45

Gracias. Con fwknop desaparece la secuencia. El cliente envía un solo
datagrama UDP al puerto 62201 del servidor, con la petición cifrada con
Rijndael y autenticada con HMAC SHA-256.

Aquí está el comando que usamos: pedimos abrir el tcp/8080 para la IP
192.168.56.111, que es la VM2, y pasamos las dos claves, la de cifrado y la
HMAC. Fijaos en que la IP autorizada viaja dentro del paquete cifrado, no
dependemos de leerla de la cabecera.

Si todo cuadra, `fwknopd` añade una regla temporal a la cadena
`FWKNOP_INPUT` y el servicio queda abierto durante 10 segundos.

## Diapositiva 11. fwknop: captura · Jon · 0:30

La captura lo resume en una fila. Hay un único datagrama UDP de 225 bytes al
puerto 62201 y, a continuación, la conexión HTTP al 8080 con su 200.

No se ve ninguna secuencia, ni la IP que se pide autorizar, ni el puerto que
se quiere abrir. Todo eso va dentro del payload cifrado. Es la diferencia
práctica entre las dos capturas.

## Diapositiva 12. Resultados · Jon · 0:50

Sin knock ni SPA, el HTTP falla por timeout. Tras la secuencia de knockd da
un 200, y a los 10 segundos vuelve a fallar al caducar la regla. Con una SPA
correcta, igual: 200 y caducidad.

Lo interesante son los casos negativos. Con una HMAC incorrecta no se abre
nada y queda registrado en el journal. Y si reenviamos el mismo paquete SPA,
el servidor responde `Replay detected` y no crea otra regla. En knockd,
repetir la secuencia siempre funcionaría.

## Diapositiva 13. nmap antes/después · Jon · 0:30

Con nmap se confirma el efecto de ocultación. Sin autorizar, el 8080 aparece
`filtered`, porque el cortafuegos descarta los paquetes sin responder. Tras
el knock y tras la SPA aparece `open`, y al caducar la regla vuelve a
`filtered`.

Es decir, para un escaneo externo el servicio no se distingue de un puerto
inexistente hasta que llega una autorización válida.

## Diapositiva 14. Ataques y límites · Jon · 0:45

Con los límites conviene ser honestos. En port knocking la secuencia se ve,
se puede repetir y parece un escaneo, con lo que un IDS puede alertar. SPA
elimina esa secuencia y frena el replay, pero depende de la clave: si se
compromete, cualquiera puede pedir la apertura. Y ninguna técnica autentica
al usuario: solo abren el cortafuegos para una IP unos segundos.

Por eso es una capa más, junto a una VPN, un jump host, mTLS o fail2ban,
siempre con autenticación fuerte detrás.

## Diapositiva 15. Conclusiones · Jon · 0:50

Para cerrar, tres conclusiones. Primera: el port knocking es seguridad por
oscuridad. Oculta el servicio, pero la secuencia se ve y se puede reutilizar.
Segunda: SPA añade criptografía real, cifrado, HMAC y anti-replay en un solo
paquete. Por eso fwknop es la opción recomendable. Tercera: ninguna sustituye
a la autenticación del servicio. La defensa ha de ser en profundidad: SPA más
autenticación fuerte más TLS. En producción, nftables, rotación de claves y
monitorización de fallos de HMAC y replays en el journal.

## Diapositivas 16 y 17. Bibliografía · Jon · 0:35 en total

No vamos a leer la bibliografía, pero estas son las fuentes del trabajo: la
documentación de fwknop de Michael Rash y las páginas de manual de los
paquetes Debian, la documentación de knockd de ZeroFlux, y la guía de
firewalls del NIST. Muchas gracias por vuestra atención. Quedamos a
disposición para las preguntas.

## Si falta tiempo

- Diapositiva 5: recorrer el diagrama en una sola frase, sin enumerar los campos.
- Diapositiva 7: señalar cliente, cortafuegos y servicio, y seguir.
- Diapositiva 12: comentar solo las filas de HMAC incorrecta y de replay. Las
  caducidades ya se ven en la diapositiva de nmap.
- Diapositivas 16 y 17: pasarlas sin leer ningún título.

## Preguntas previsibles

**¿Por qué protegéis el HTTP 8080 y no SSH?**
Para no perder la sesión de administración mientras probamos. El mecanismo es
idéntico sobre `tcp/22`: cambiarían el puerto abierto y nada más.

**¿El paquete SPA no revela nada?**
El datagrama al 62201 sí es visible como tráfico UDP, y un IDS puede marcarlo
como tráfico desconocido. Lo cifrado es el contenido: no se ven la IP
autorizada ni el puerto que se pide. Y el servicio protegido, el 8080, sigue
en DROP hasta que la petición se valida.

**¿Cómo detecta fwknop un replay?**
Cada paquete lleva timestamp y un digest SHA-256. `fwknopd` registra los
digests ya vistos: si llega el mismo paquete otra vez, lo descarta con
`Replay detected` y no crea una segunda regla. Lo comprobamos reenviando el
mismo paquete guardado en un fichero.

**¿Qué pasa si el cliente está detrás de NAT?**
En SPA, la IP que se autoriza viaja cifrada dentro del paquete con el
parámetro `-a`, así que debe ser la IP pública de salida del NAT. En port
knocking, el servidor solo ve la IP del NAT y abre la regla para ella, con lo
que todos los clientes tras el mismo NAT compartirían el acceso.

**¿Y con IPv6?**
fwknop soporta SPA sobre IPv6, aplicando las reglas en `ip6tables` o
nftables. knockd está pensado para IPv4; habría que adaptar la captura y las
reglas.

**¿Esto sustituye a una VPN o a mTLS?**
No. SPA solo abre el cortafuegos para una IP y un puerto durante unos
segundos. Sigue haciendo falta la autenticación del servicio, SSH con
claves, mTLS o lo que corresponda. Es una capa previa de ocultación, no una
VPN.

**¿Qué pasa si roban las claves?**
Las claves viven en `/etc/fwknop/access.conf`, con permisos 600 y propiedad
de root. La práctica correcta es una clave por usuario o stanza, rotación
periódica y revocación si una se compromete. fwknop también admite claves
GnuPG si se quiere autenticación asimétrica.

**¿Por qué no hay demo en directo en la presentación?**
Las capturas y las salidas de `lab/run-tests.sh`, `lab/resultados/pruebas.txt`
y `lab/resultados/nmap.txt` son de la ejecución real. En directo dependemos
de que las dos VM estén arrancadas y conectadas en ese momento.
