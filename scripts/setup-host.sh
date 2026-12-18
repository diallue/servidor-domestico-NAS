#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# CONFIGURACIÓN (ajusta antes de ejecutar en la torre)
# =============================================================================
LAN_SUBNET="${LAN_SUBNET:-192.168.1.0/24}"
STACK_DIR="${STACK_DIR:-/opt/stacks/homelab}"
NAS_DIR="${NAS_DIR:-/srv/nas}"
NAS_DISK_UUID="${NAS_DISK_UUID:-}"        # Opcional: rellena con el UUID de `blkid`
NAS_DISK_FSTYPE="${NAS_DISK_FSTYPE:-ext4}"
HDD_DEVICE="${HDD_DEVICE:-}"              # Opcional: ej. /dev/sdb para configurar reposo hdparm

if [[ "$EUID" -ne 0 ]]; then
  echo "Ejecuta este script con sudo: sudo ./scripts/setup-host.sh"
  exit 1
fi

TARGET_USER="${SUDO_USER:-root}"
PUID="$(id -u "$TARGET_USER")"
PGID="$(id -g "$TARGET_USER")"

echo "==> [1/7] Actualizando paquetes e instalando utilidades base..."
apt-get update
apt-get install -y --no-install-recommends \
  ca-certificates curl gnupg git make ufw hdparm smartmontools restic htop jq

echo "==> [2/7] Instalando Docker Engine y Docker Compose plugin..."
if ! command -v docker >/dev/null 2>&1; then
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/debian/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  chmod a+r /etc/apt/keyrings/docker.gpg

  . /etc/os-release
  echo \
    "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian \
    ${VERSION_CODENAME} stable" > /etc/apt/sources.list.d/docker.list

  apt-get update
  apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
fi

if [[ "$TARGET_USER" != "root" ]]; then
  usermod -aG docker "$TARGET_USER"
fi

echo "==> [3/7] Activando IP forwarding (requerido para Tailscale subnet router)..."
cat <<'EOF' > /etc/sysctl.d/99-homelab.conf
net.ipv4.ip_forward = 1
net.ipv6.conf.all.forwarding = 1
vm.swappiness = 10
EOF
sysctl --system >/dev/null

echo "==> [4/7] Liberando puerto 53 si systemd-resolved está activo..."
if systemctl is-active --quiet systemd-resolved; then
  mkdir -p /etc/systemd/resolved.conf.d
  cat <<'EOF' > /etc/systemd/resolved.conf.d/adguard.conf
[Resolve]
DNS=1.1.1.1
DNSStubListener=no
EOF
  ln -sf /run/systemd/resolve/resolv.conf /etc/resolv.conf
  systemctl reload-or-restart systemd-resolved
fi

echo "==> [5/7] Configurando firewall UFW (solo SSH y red local ${LAN_SUBNET})..."
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow from "$LAN_SUBNET" to any port 22 proto tcp comment 'SSH LAN'
ufw allow from "$LAN_SUBNET" to any port 80 proto tcp comment 'Caddy HTTP'
ufw allow from "$LAN_SUBNET" to any port 53 comment 'AdGuard DNS'
ufw allow from "$LAN_SUBNET" to any port 445 proto tcp comment 'Samba NAS'
ufw allow from "$LAN_SUBNET" to any port 22000 comment 'Syncthing sync'
ufw allow from "$LAN_SUBNET" to any port 21027 proto udp comment 'Syncthing discovery'
# Puertos iniciales de administración (puedes cerrarlos tras configurar Caddy/AdGuard)
ufw allow from "$LAN_SUBNET" to any port 3000 proto tcp comment 'AdGuard setup'
ufw allow from "$LAN_SUBNET" to any port 8080:8096 proto tcp comment 'Web UIs homelab'
ufw allow from "$LAN_SUBNET" to any port 5001 proto tcp comment 'Dockge'
ufw --force enable

echo "==> [6/7] Creando estructura de directorios y permisos..."
mkdir -p \
  "$STACK_DIR"/config/{adguard/{conf,work},beszel/{data,agent,socket},caddy/{data,config},dockge,filebrowser/{config,database},syncthing,tailscale,qbittorrent,jellyfin} \
  "$NAS_DIR"/{compartido,sync,descargas,media}

if [[ -n "$NAS_DISK_UUID" ]]; then
  if ! grep -q "$NAS_DISK_UUID" /etc/fstab; then
    echo "UUID=${NAS_DISK_UUID} ${NAS_DIR} ${NAS_DISK_FSTYPE} defaults,noatime,nofail 0 2" >> /etc/fstab
    systemctl daemon-reload
    mount -a
  fi
fi

chown -R "${PUID}:${PGID}" "$STACK_DIR" "$NAS_DIR"

echo "==> [7/7] Configurando ahorro de energía de HDD (si se especificó HDD_DEVICE)..."
if [[ -n "$HDD_DEVICE" && -b "$HDD_DEVICE" ]]; then
  hdparm -S 120 "$HDD_DEVICE" || true
  if ! grep -q "$HDD_DEVICE" /etc/hdparm.conf 2>/dev/null; then
    cat <<EOF >> /etc/hdparm.conf

${HDD_DEVICE} {
    spindown_time = 120
}
EOF
  fi
fi

echo ""
echo "Host preparado correctamente."
echo "Siguiente paso: cierra y vuelve a abrir SSH (para aplicar el grupo docker), copia el repo a ${STACK_DIR}, edita .env y ejecuta 'docker compose up -d'."