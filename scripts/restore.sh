#!/usr/bin/env bash
set -euo pipefail

ENV_FILE="${BACKUP_ENV_FILE:-/etc/homelab-backup.env}"

usage() {
  cat <<'EOF'
Uso:
  sudo ./scripts/restore.sh --list
  sudo ./scripts/restore.sh <snapshot_id|latest> [directorio_destino]

Ejemplos:
  sudo ./scripts/restore.sh --list
  sudo ./scripts/restore.sh latest
  sudo ./scripts/restore.sh a1b2c3d4 /tmp/recuperacion
EOF
}

if [[ ! -f "$ENV_FILE" ]]; then
  echo "Error: no existe $ENV_FILE. Créalo con RESTIC_REPOSITORY y RESTIC_PASSWORD."
  exit 1
fi

# shellcheck source=/dev/null
source "$ENV_FILE"

if [[ $# -eq 0 || "${1:-}" == "-h" \vert{}\vert{} "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if [[ "$1" == "--list" || "$1" == "list" ]]; then
  echo "Snapshots disponibles en ${RESTIC_REPOSITORY}:"
  restic snapshots
  exit 0
fi

SNAPSHOT_ID="$1"
TARGET_DIR="${2:-/tmp/homelab-restore-$(date '+%Y%m%d-%H%M%S')}"

mkdir -p "$TARGET_DIR"

echo "[$(date '+%F %T')] Restaurando snapshot '${SNAPSHOT_ID}' en '${TARGET_DIR}'..."
nice -n 19 ionice -c 3 restic restore "$SNAPSHOT_ID" --target "$TARGET_DIR"

echo ""
echo "Restauración completada en: ${TARGET_DIR}"
echo ""
echo "Siguientes pasos recomendados para aplicar la restauración sin corromper bases de datos:"
echo "  1. Revisa los archivos recuperados dentro de: ${TARGET_DIR}/opt/stacks/homelab"
echo "  2. Detén el stack:            cd /opt/stacks/homelab && make down"
echo "  3. Restaura lo que necesites: sudo rsync -av ${TARGET_DIR}/opt/stacks/homelab/config/ /opt/stacks/homelab/config/"
echo "  4. Arranca de nuevo:          make up"
echo "  5. Limpia el temporal:        sudo rm -rf ${TARGET_DIR}"