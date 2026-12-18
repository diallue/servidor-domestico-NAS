# Homelab & NAS ligero (Docker Compose)

[![Validate Homelab Stack](https://github.com/diallue/servidor-domestico-nas/actions/workflows/ci.yml/badge.svg)](https://github.com/diallue/servidor-domestico-nas/actions/workflows/ci.yml)

Stack autoalojado optimizado para hardware antiguo (2–4 núcleos, 2–4 GB de RAM).
El núcleo fijo consume ~370 MB de RAM en reposo; los módulos opcionales se gestionan mediante `profiles` de Docker Compose (0 MB de RAM mientras estén desactivados).

## Servicios y URLs locales

Requiere una reescritura DNS comodín en AdGuard Home (`*.home.arpa` → IP fija de la torre).

| Capa | Servicio | URL | Puerto directo | Perfil |
| :--- | :--- | :--- | :---: | :--- |
| Núcleo | Homer (Dashboard) | `http://home.home.arpa` | `8081` | — |
| Núcleo | Samba (NAS SMB) | `\\IP_SERVIDOR\NAS` | `445` | — |
| Núcleo | FileBrowser | `http://files.home.arpa` | `8080` | — |
| Núcleo | Syncthing | `http://sync.home.arpa` | `8384` | — |
| Núcleo | Dockge | `http://dockge.home.arpa` | `5001` | — |
| Núcleo | Beszel (Métricas) | `http://monitor.home.arpa` | `8090` | — |
| Núcleo | Dozzle (Logs) | `http://logs.home.arpa` | `8082` | — |
| Núcleo | IT-Tools | `http://tools.home.arpa` | `8084` | — |
| Núcleo | AdGuard Home | `http://dns.home.arpa` | `8083` (`3000` setup) | — |
| Núcleo | Caddy (Proxy) | `http://*.home.arpa` | `80` | — |
| Opcional | Tailscale (VPN) | Acceso remoto | Host | `remote` |
| Opcional | qBittorrent | `http://downloads.home.arpa` | `8085` | `downloads` |
| Opcional | Jellyfin | `http://media.home.arpa` | `8096` | `media` |

## Estructura del repositorio

```text
.
├── .github/workflows/ci.yml    # Validación CI (LF, ShellCheck, YAML, Compose, Caddy)
├── scripts/
│   ├── setup-host.sh           # Aprovisionamiento inicial de Debian Server
│   ├── healthcheck.sh          # Diagnóstico de RAM, discos, Docker y SMART
│   ├── backup.sh               # Copia cifrada y deduplicada con Restic
│   └── restore.sh              # Listado y restauración segura en carpeta temporal
├── systemd/
│   ├── homelab-backup.service  # Servicio oneshot para backup nocturno
│   └── homelab-backup.timer    # Programación diaria a las 04:00
├── Caddyfile                   # Proxy inverso para *.home.arpa
├── Makefile                    # Atajos de operación diaria
├── docker-compose.yml          # Definición del stack y perfiles opcionales
├── homer.yml                   # Configuración del dashboard de inicio
└── .env.example                # Plantilla de variables sin secretos
```

## Despliegue en Debian Server

1. Clonar el repositorio en `/opt/stacks/homelab`:
   ```bash
   sudo mkdir -p /opt/stacks && sudo chown "$USER:$USER" /opt/stacks
   git clone [https://github.com/diallue/servidor-domestico-nas.git](https://github.com/diallue/servidor-domestico-nas.git) /opt/stacks/homelab
   cd /opt/stacks/homelab
   ```
2. Dar permisos y ejecutar el aprovisionamiento del sistema (ajusta `LAN_SUBNET`, `NAS_DISK_UUID` y `HDD_DEVICE` según `blkid` y `lsblk`):
   ```bash
   chmod +x scripts/*.sh
   sudo LAN_SUBNET=192.168.1.0/24 NAS_DISK_UUID="" HDD_DEVICE="" ./scripts/setup-host.sh
   ```
3. Cerrar y volver a abrir sesión SSH para aplicar el grupo `docker`.
4. Crear `.env` a partir de `.env.example`, descomentar las rutas de producción (`/opt/stacks/homelab/config`, `/srv/nas`, `/opt/stacks`) y definir contraseñas reales:
   ```bash
   cp .env.example .env
   chmod 600 .env
   nano .env
   ```
5. Levantar el stack:
   ```bash
   make up          # Solo núcleo ligero (~370 MB RAM)
   make up-remote   # Núcleo + Tailscale
   ```

## Operación diaria (`Makefile`)

Ejecuta `make` sin argumentos para ver la ayuda interactiva. Comandos principales:

| Comando | Descripción |
| :--- | :--- |
| `make up` / `make up-remote` / `make up-all` | Arranca núcleo, núcleo + VPN o todos los perfiles |
| `make down` / `make restart` | Detiene o reinicia contenedores conservando datos |
| `make ps` / `make stats` | Estado de contenedores y consumo real de CPU/RAM |
| `make logs s=caddy` | Sigue los logs en tiempo real de un servicio concreto |
| `make validate` / `make reload-caddy` | Valida configuración y recarga Caddy sin cortes |
| `make update` | Descarga últimas imágenes, recrea y limpia huérfanas |
| `make health HDD=/dev/sdb` | Revisa RAM, espacio, montaje del NAS, Docker y SMART |
| `make backup` / `make snapshots` | Lanza un backup manual o lista snapshots de Restic |

## Backups automáticos y restauración (Restic + systemd)

1. Crear `/etc/homelab-backup.env` fuera del repositorio con permisos restringidos:
   ```bash
   sudo tee /etc/homelab-backup.env >/dev/null <<'EOF'
   export RESTIC_REPOSITORY="/mnt/backup-usb/homelab-restic"
   export RESTIC_PASSWORD="CambiaPorUnaClaveLargaDeCifrado"
   EOF
   sudo chmod 600 /etc/homelab-backup.env
   ```
2. Inicializar el repositorio la primera vez:
   ```bash
   sudo bash -c 'source /etc/homelab-backup.env && restic init'
   ```
3. Instalar y activar el temporizador diario de `systemd` (04:00 AM):
   ```bash
   sudo cp systemd/homelab-backup.{service,timer} /etc/systemd/system/
   sudo systemctl daemon-reload
   sudo systemctl enable --now homelab-backup.timer
   systemctl list-timers homelab-backup.timer
   ```
4. Restaurar una copia en un directorio temporal seguro:
   ```bash
   make snapshots
   sudo ./scripts/restore.sh latest
   ```