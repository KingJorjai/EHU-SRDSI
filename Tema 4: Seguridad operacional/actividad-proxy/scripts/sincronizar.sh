#!/bin/sh
# Copia configs y scripts a la carpeta de trabajo de la VM.
set -eu
DIR=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
ssh -o BatchMode=yes SRDSI 'mkdir -p /tmp/proxy-lab'
scp -qr "$DIR/configs" "$DIR/scripts" "SRDSI:/tmp/proxy-lab/"
