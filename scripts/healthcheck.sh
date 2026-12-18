#!/usr/bin/env bash
set -euo pipefail

NAS_DIR="${NAS_DIR:-/srv/nas}"
HDD_DEVICE="${HDD_DEVICE:-}"
DISK_WARN_PCT="${DISK_WARN_PCT:-85}"
ERRORS=0

echo "=========================================="
echo " HOMELAB HEALTHCHECK - $(date '+%F %T')"
echo "=========================================="

echo ""
echo "[1] Sistema (Uptime, RAM y Swap)"
uptime -p
free -h | awk 'NR==1 || NR==2 || NR==3 {printf "  %s\n", $0}'

echo ""
echo "[2] Almacenamiento"
for path in "/" "$NAS_DIR"; do
  if [[ -d "$path" ]]; then
    pct=$(df -P "$path" | awk 'NR==2 {gsub("%",""); print $5}')
    line=$(df -hP "$path" | awk 'NR==2 {printf "%s usado de %s (%s)", $3, $2, $5}')
    echo "  $path -> $line"
    if (( pct >= DISK_WARN_PCT )); then
      echo "  [AVISO] $path supera el ${DISK_WARN_PCT}% de uso"
      ERRORS=$((ERRORS + 1))
    fi
  else
    echo "  [AVISO] No existe el directorio $path"
  fi
done

if [[ -d "$NAS_DIR" ]]; then
  if mountpoint -q "$NAS_DIR"; then
    echo "  Punto de montaje $NAS_DIR: OK"
  else
    echo "  [AVISO] $NAS_DIR no es un punto de montaje activo (estás escribiendo en el disco del SO)"
  fi
fi

echo ""
echo "[3] Contenedores Docker"
if ! command -v docker >/dev/null 2>&1; then
  echo "  [ERROR] Docker no está instalado"
  ERRORS=$((ERRORS + 1))
else
  docker ps -a --format "  {{.Names}}\t{{.Status}}" | column -t -s $'\t'
  problematic=$(docker ps -a --filter "status=exited" --filter "status=restarting" --filter "status=dead" --format "{{.Names}} ({{.Status}})")
  if [[ -n "$problematic" ]]; then
    echo "  [ERROR] Contenedores con problemas:"
    echo "$problematic" | sed 's/^/    - /'
    ERRORS=$((ERRORS + 1))
  fi
fi

echo ""
echo "[4] Salud SMART del disco duro"
if [[ -n "$HDD_DEVICE" ]]; then
  if [[ "$EUID" -ne 0 ]]; then
    echo "  Ejecuta con sudo para consultar SMART de $HDD_DEVICE"
  elif command -v smartctl >/dev/null 2>&1; then
    smart_status=$(smartctl -H "$HDD_DEVICE" | awk -F': ' '/overall-health/ {print $2}')
    temp=$(smartctl -A "$HDD_DEVICE" | awk '/Temperature_Celsius|Airflow_Temperature_Cel/ {print $10 " °C"; exit}')
    echo "  $HDD_DEVICE -> Estado: ${smart_status:-Desconocido} | Temp: ${temp:-N/D}"
    if [[ "${smart_status:-}" != "PASSED" ]]; then
      echo "  [ERROR] Fallo en comprobación SMART de $HDD_DEVICE"
      ERRORS=$((ERRORS + 1))
    fi
  fi
else
  echo "  Omitido (pasa HDD_DEVICE=/dev/sdX para comprobar un disco concreto)"
fi

echo ""
echo "=========================================="
if (( ERRORS == 0 )); then
  echo " RESULTADO: TODO OK"
  exit 0
else
  echo " RESULTADO: $ERRORS incidencia(s) detectada(s)"
  exit 1
fi