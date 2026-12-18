#!/usr/bin/env bash
set -euo pipefail

# Archivo de credenciales fuera del repositorio (permisos 600, propiedad de root)
# Contenido esperado de /etc/homelab-backup.env:
#   export RESTIC_REPOSITORY="/mnt/backup-usb/homelab-restic" # o s3: / b2: / sftp:
#   export RESTIC_PASSWORD="TuClaveLargaDeCifrado"
ENV_FILE="${BACKUP_ENV_FILE:-/etc/homelab-backup.env}"
STACK_DIR="${STACK_DIR:-/opt/stacks/homelab}"

if [[ ! -f "$ENV_FILE" ]]; then
  echo "Error: no existe $ENV_FILE. Créalo en la torre con RESTIC_REPOSITORY y RESTIC_PASSWORD."
  exit 1
fi

# shellcheck source=/dev/null
source "$ENV_FILE"

echo "[$(date '+%F %T')] Iniciando backup de ${STACK_DIR}..."

nice -n 19 ionice -c 3 restic backup "$STACK_DIR" \
  --exclude="config/beszel/socket/*" \
  --exclude="config/adguard/work/data/querylog*" \
  --exclude="config/jellyfin/cache/*" \
  --exclude="config/jellyfin/metadata/*" \
  --exclude="*.sock" \
  --tag homelab-config

echo "[$(date '+%F %T')] Aplicando política de retención y limpiando snapshots antiguos..."
nice -n 19 ionice -c 3 restic forget \
  --keep-daily 7 \
  --keep-weekly 4 \
  --keep-monthly 6 \
  --prune

echo "[$(date '+%F %T')] Verificando integridad (muestra del 5%)..."
nice -n 19 ionice -c 3 restic check --read-data-subset=5%

echo "[$(date '+%F %T')] Backup completado."