# Revisión de calidad — Informe y capturas de la actividad de firewall

**Fecha:** 2026-12-08
**Alcance revisado:** `informe/informe.md` y `informe/informe.pdf`, las nueve capturas principales de `capturas/pantallazos/`, `scripts/fw-rules.sh`, `resultados/`, la página `docs/tema4/actividades/firewall.md`, los enlaces a assets y el guion de capturas.
**Método:** lectura del PDF renderizado, contraste de cada tabla y cifra con las salidas de `resultados/`, comparación del anexo con el script, inspección visual de cada PNG, comprobación de enlaces y build estricto.

## Hallazgos y correcciones

| ID | Severidad | Hallazgo | Corrección | Verificación |
| --- | --- | --- | --- | --- |
| R-01 | major | Las reglas anti-*spoofing* iban antes de las reglas `LOG`, por lo que sus descartes no se registraban. | Se movieron después del bloque `LOG` en el script y en el anexo. | Prueba con alias `192.168.1.10`: `FORWARD DROPPED`, contadores `LOG` y `DROP` incrementados (`resultados/13-anti-spoofing.txt`). |
| R-02 | major | `resultados/iptables-save.txt` y `resultados/11-final.txt` mostraban el orden antiguo de reglas. | Se regeneraron con el script revisado. | `iptables-save` muestra el `LOG` antes de los `DROP`; matriz final idéntica. |
| R-03 | minor | La tabla del ejercicio 1 omitía `LAN -> EXT:22`. | Se añadió la fila y se corrigió el plural «puertos 22». | La tabla tiene 13 filas, igual que la matriz. |
| R-04 | minor | El texto citaba `/var/log/messages` y la figura mostraba `dmesg`, sin explicar la relación. | Se añadió la nota y se guardó `resultados/14-var-log-messages.txt`. | Captura 06 y fichero de messages coherentes. |
| R-05 | minor | La vista ASCII de Wireshark muestra las vocales acentuadas como puntos. | Se añadió una nota en el informe y en la página, y se remite a la captura del terminal, que muestra los acentos. | Captura 04 con `Jorge Arévalo y Jon González`; captura 08 con nota. |
| R-06 | minor | El comando `sed` del PDF extraía `^` como un acento circunflejo. | Se eliminó el ancla `^` del comando; la sustitución sigue siendo correcta. | Texto del PDF y comando ejecutable. |
| R-07 | minor | La metodología describía la API headless, pero las capturas se tomaron en la GUI. | Se añadió la frase que explica la ejecución en la GUI para las capturas. | Sección 2.2 del informe. |
| R-08 | minor | El anexo de evidencias usaba rutas relativas ambiguas (`capturas/...`). | Se cambiaron a `../capturas/...` y `../resultados/...`. | Rutas válidas desde `informe/`. |
| R-09 | minor | La captura de reglas era demasiado pequeña en el PDF. | Se creó un recorte `02-fw-filtrado-pdf.png` (900×380) para el informe; la página usa la captura completa. | Figura 2 legible en A4. |
| R-10 | minor | La captura de Wireshark seleccionaba el SYN, no la respuesta HTTP. | Se regeneró desde la captura completa y se seleccionó `HTTP/1.1 200 OK`. | Captura 07 con detalle HTTP. |
| R-11 | minor | El guion de capturas tenía un `docker cp` de ejemplo incompleto. | Se sustituyó por el comando real de localización del contenedor y copia. | `guion-capturas.md`. |
| R-12 | minor | La tabla del ejercicio 8 se partía dejando filas huérfanas. | Se redujo la figura 3 al 90 % y se movió la nota de Wireshark después de la tabla. | Página 7 con la tabla completa. |
| R-13 | minor | La figura 2 de la página citaba solo `FORWARD` e `INPUT`. | Se añadió `OUTPUT` a la leyenda. | `docs/tema4/actividades/firewall.md`. |
| R-14 | minor | «La única dirección pública de la LAN» era impreciso. | Se cambió por «de la organización». | Sección 2 del informe. |
| R-15 | minor | La figura 1 del informe era un esquema TikZ, no una captura del simulador. | Se sustituyó por `img/topologia-gns3.png`, captura real de GNS3 tomada con la VM en headless. | Figura 1 del PDF y del informe. |

## Comprobaciones cuantitativas

- Anexo A frente a `scripts/fw-rules.sh`: **108 reglas**, listas idénticas tras normalizar comentarios.
- Matriz del informe frente a `resultados/11-final.txt`: **13 filas**, idénticas.
- `run-lab.sh` ejecutado en la VM: misma matriz final; puerto 12345 bloqueado.
- Prueba anti-*spoofing*: `ping` con origen `192.168.1.10` a `8.8.8.8`, 100 % de pérdida; `LOG` 13 paquetes, `DROP` 6; entradas `FORWARD DROPPED` en `dmesg` y `/var/log/messages`.
- Capturas: 9 principales (12 PNG con los recortes para el sitio y el PDF), 1372×862 salvo la topología completa (1372×814), sin datos sensibles; enlaces correctos.
- `mkdocs build --strict` y build offline: correctos.
- Informe PDF: **13 páginas**, figuras 1–4 numeradas y con leyenda.

## Estado

- **Científico/técnico:** `ready`. No quedan afirmaciones sin evidencia ni tablas contradictorias.
- **Material de publicación:** `ready`. Enlaces, capturas y PDF verificados.
- **Riesgo residual:** la vista ASCII de Wireshark no muestra acentos; está documentado y se compensa con la captura del terminal.
