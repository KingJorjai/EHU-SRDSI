#!/usr/bin/env bash
# Copia a docs/assets los PDFs, imágenes, capturas, scripts, configuraciones,
# código y certificados de laboratorio que usa la documentación.
#
# docs/assets/ está ignorado por git: el material original sigue siendo la única
# fuente de verdad y el sitio se construye a partir de estas copias.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="$ROOT/docs/assets"
T1="$ROOT/Tema 1: Introducción a la seguridad informática"
T2="$ROOT/Tema 2: Seguridad en la comunicación"
T3="$ROOT/Tema 3: Seguridad en los servicios"
T4="$ROOT/Tema 4: Seguridad operacional"
G="$ROOT/General"

rm -rf "$DEST"
mkdir -p "$DEST"/{pdf,img/lab-pki,img/lab-openssh,img/lab-macsec,img/lab-pki2,img/lab-lynis,capturas/lab-ssl,capturas/lab-macsec,capturas/lab-apache,capturas/lab-pki2,resultados/lynis,scripts,config,config/apache,config/pki2,codigo/lab-ssl,certs/lab-ssl,certs/lab-certs,certs/apache,benchmarks}

copy() {
    local src=$1 dst=$2
    if [ -e "$src" ]; then
        mkdir -p "$(dirname "$dst")"
        cp -a "$src" "$dst"
    else
        echo "AVISO: no existe $src" >&2
    fi
}

copy_dir() {
    local src=$1 dst=$2
    if [ -d "$src" ]; then
        mkdir -p "$dst"
        cp -a "$src/." "$dst/"
    else
        echo "AVISO: no existe $src" >&2
    fi
}

# ------------------------------------------------------------------ PDFs
copy "$G/programaSRDSI_26-27.pdf"                 "$DEST/pdf/programa.pdf"
copy "$G/Anexo_laboratorios_26-27.pdf"            "$DEST/pdf/anexo-laboratorios.pdf"
copy "$G/Personalizar_Entorno.pdf"                "$DEST/pdf/personalizar-entorno.pdf"
copy "$G/6.- b) Protocolo plagio cas -.pdf"       "$DEST/pdf/protocolo-plagio.pdf"

for f in "$T1"/SRDSI_T1-*.pdf; do
    [ -e "$f" ] && cp -a "$f" "$DEST/pdf/"
done
for f in "$T2"/SRDSI_T2-*.pdf; do
    [ -e "$f" ] && cp -a "$f" "$DEST/pdf/"
done
copy "$T3/SRDSI_T3-1-2.pdf" "$DEST/pdf/SRDSI_T3-1-2.pdf"
copy "$T3/SRDSI_T3-3.pdf"   "$DEST/pdf/SRDSI_T3-3.pdf"
copy "$T3/SRDSI_T3-4.pdf"   "$DEST/pdf/SRDSI_T3-4.pdf"
copy "$T4/SRDSI_T4-1-2.pdf" "$DEST/pdf/SRDSI_T4-1-2.pdf"
copy "$T4/SRDSI_T4-3.pdf" "$DEST/pdf/SRDSI_T4-3.pdf"

copy "$T1/lab-pki/docs/Enunciado-lab-PKI-1.pdf"              "$DEST/pdf/lab-pki-enunciado.pdf"
copy "$T1/lab-pki/docs/Enunciado-lab-PKI-2.pdf"              "$DEST/pdf/lab-pki2-enunciado.pdf"
copy "$T3/actividad-apache/Actividad_Apache.pdf"             "$DEST/pdf/lab-apache-actividad.pdf"
copy "$T3/actividad-lynis/Lynis-hardening-tool.pdf"          "$DEST/pdf/lab-lynis.pdf"
copy "$T3/actividad-dns/Lab_DNS.pdf"                         "$DEST/pdf/lab-dns-actividad.pdf"
copy "$T4/actividad-firewall/lab_firewall.pdf" "$DEST/pdf/lab-firewall-actividad.pdf"
copy "$T4/actividad-proxy/Lab_proxy.pdf" "$DEST/pdf/lab-proxy-actividad.pdf"
copy "$T4/actividad-proxy/informe/informe.pdf" "$DEST/pdf/informe-proxy.pdf"
copy "$T4/actividad-firewall/informe/informe.pdf" "$DEST/pdf/informe-firewall.pdf"
copy "$T3/actividad-dns/informe/informe.pdf"                 "$DEST/pdf/informe-dns.pdf"
copy "$T3/actividad-dns/entrega-dns.zip"                     "$DEST/pdf/entrega-dns.zip"
copy "$T3/actividad-correo/T3_actividad-correo.pdf"          "$DEST/pdf/actividad-correo.pdf"
copy "$T3/actividad-imap/informe/informe.pdf"                "$DEST/pdf/informe-imap.pdf"
copy "$T1/lab-pki/informe/informe.pdf"                       "$DEST/pdf/informe-pki.pdf"
copy "$T1/actividad-criptografia/Actividad-criptografia.pdf" "$DEST/pdf/actividad-criptografia.pdf"
copy "$T1/actividad-criptografia/[SRDSI] ASCON.pdf"          "$DEST/pdf/actividad-ascon.pdf"
copy "$T1/actividad-estudio-CAs/Autoridad de certificación - GlobalSign.pdf" "$DEST/pdf/actividad-estudio-ca.pdf"
copy "$T1/Material extra/cysec5/cripto.pdf"                  "$DEST/pdf/cripto-lucena.pdf"

copy "$T2/lab-ssl/Lab-ssl-actividad.pdf"     "$DEST/pdf/lab-ssl-actividad.pdf"
copy "$T2/lab-ssl/Lab-ssl-teoria.pdf"        "$DEST/pdf/lab-ssl-teoria.pdf"
copy "$T2/lab-ssl/GDB.pdf"                   "$DEST/pdf/gdb.pdf"
copy "$T2/lab-ssl/informe/informe.pdf"       "$DEST/pdf/informe-ssl.pdf"
copy "$T1/lab-pki/informe-pki2/informe.pdf"  "$DEST/pdf/informe-pki2.pdf"
copy "$T1/lab-pki/informe-pki2/entrega-pki2.zip" "$DEST/pdf/entrega-pki2.zip"
copy "$T2/lab-openssh/Lab_SSH.pdf"           "$DEST/pdf/lab-openssh.pdf"
copy "$T2/lab-openssh/SSH_PORT-FORWARDING.pdf" "$DEST/pdf/lab-openssh-port-forwarding.pdf"
copy "$T2/lab-openssh/informe_open_ssh.pdf"  "$DEST/pdf/informe-openssh.pdf"
copy "$T2/ejercicio-tls-dtls/Lab-TLS_y_DTLS.pdf" "$DEST/pdf/lab-tls-dtls.pdf"
copy "$T2/SRDSI_T2-5_parcial.pdf"            "$DEST/pdf/SRDSI_T2-5.pdf"
copy "$T2/actividad-macsec/Lab_macsec_comandos.pdf" "$DEST/pdf/lab-macsec-comandos.pdf"
copy "$T2/actividad-macsec/informe/informe.pdf"     "$DEST/pdf/informe-macsec.pdf"

# ------------------------------------------------------------------ imágenes
copy_dir "$T1/lab-pki/informe/img"   "$DEST/img/lab-pki"
for f in "$T2/lab-openssh"/*.png; do
    [ -e "$f" ] && cp -a "$f" "$DEST/img/lab-openssh/"
done
copy_dir "$T2/lab-ssl/capturas"      "$DEST/capturas/lab-ssl"
copy_dir "$T2/actividad-macsec/informe/img" "$DEST/img/lab-macsec"
copy_dir "$T2/actividad-macsec/capturas"   "$DEST/capturas/lab-macsec"
copy_dir "$T3/actividad-apache/capturas"   "$DEST/capturas/lab-apache"
copy_dir "$T3/actividad-imap/informe/img"  "$DEST/img/lab-imap"
copy_dir "$T3/actividad-dns/capturas"      "$DEST/capturas/lab-dns"
copy "$T3/actividad-dns/informe/img/topologia.png" "$DEST/img/lab-dns/topologia.png"
copy_dir "$T4/actividad-firewall/capturas"   "$DEST/capturas/lab-firewall"
copy_dir "$T4/actividad-firewall/resultados" "$DEST/resultados/firewall"
copy_dir "$T4/actividad-firewall/informe/img" "$DEST/img/lab-firewall"
copy_dir "$T4/actividad-proxy/capturas" "$DEST/capturas/lab-proxy"
copy_dir "$T4/actividad-proxy/resultados" "$DEST/resultados/proxy"
copy_dir "$T3/actividad-dns/resultados"    "$DEST/resultados/dns"
copy_dir "$T3/actividad-correo/capturas"   "$DEST/capturas/lab-correo"
copy_dir "$T3/actividad-correo/resultados" "$DEST/resultados/correo"
copy_dir "$T3/actividad-correo/lab"        "$DEST/codigo/lab-correo"
copy_dir "$T3/actividad-lynis/capturas"    "$DEST/img/lab-lynis"
copy_dir "$T3/actividad-lynis/resultados"  "$DEST/resultados/lynis"
copy_dir "$T1/lab-pki/informe-pki2/img"    "$DEST/img/lab-pki2"
copy_dir "$T1/lab-pki/informe-pki2/capturas" "$DEST/capturas/lab-pki2"

# ------------------------------------------------------------------ scripts y configs
for f in "$T1/lab-pki/scripts"/*.sh; do
    [ -e "$f" ] && cp -a "$f" "$DEST/scripts/"
done
for f in "$T3/actividad-dns"/*.sh; do
    [ -e "$f" ] && copy "$f" "$DEST/scripts/dns/$(basename "$f")"
done
for f in "$T4/actividad-firewall/scripts"/*.sh; do
    [ -e "$f" ] && copy "$f" "$DEST/scripts/firewall/$(basename "$f")"
done
for f in "$T4/actividad-proxy/scripts"/*; do
    [ -e "$f" ] && copy "$f" "$DEST/scripts/proxy/$(basename "$f")"
done
for f in "$T1/lab-pki/pki-config-files"/*.cnf; do
    [ -e "$f" ] && cp -a "$f" "$DEST/config/"
done

# ------------------------------------------------------------------ código C
for f in "$T2/lab-ssl/source_files"/*.c; do
    [ -e "$f" ] && cp -a "$f" "$DEST/codigo/lab-ssl/"
done

# ------------------------------------------------------------------ certificados y claves (sintéticos)
copy_dir "$T2/lab-ssl/source_files/certificados" "$DEST/certs/lab-ssl"
copy_dir "$T2/ejercicio-tls-dtls/lab-certs"      "$DEST/certs/lab-certs"
copy_dir "$T3/actividad-apache/certificados"     "$DEST/certs/apache"

# ------------------------------------------------------------------ configuraciones de Apache
copy_dir "$T3/actividad-apache/configs" "$DEST/config/apache"
copy_dir "$T4/actividad-proxy/configs" "$DEST/config/proxy"
copy_dir "$T1/lab-pki/pki2-configs"     "$DEST/config/pki2"

# ------------------------------------------------------------------ benchmarks
copy "$T1/actividad-criptografia/benchmark_ascon.txt" "$DEST/benchmarks/benchmark_ascon.txt"
copy "$T1/actividad-criptografia/benchmark_all.txt"   "$DEST/benchmarks/benchmark_all.txt"

# Los .md que viajan junto a las imágenes (p. ej. MANIFIESTO.md) no deben
# convertirse en páginas del sitio.
find "$DEST" -type f -name '*.md' -delete

echo "Assets preparados en $DEST ($(find "$DEST" -type f | wc -l) ficheros)."
