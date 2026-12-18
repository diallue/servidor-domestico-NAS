# Homelab & NAS ligero (Docker Compose)

Stack autoalojado optimizado para hardware antiguo (2–4 núcleos, 2–4 GB de RAM).
El núcleo fijo consume ~370 MB de RAM en reposo; los módulos pesados se controlan con `profiles` de Docker Compose.

## Servicios y URLs locales

Requiere una reescritura DNS comodín en AdGuard Home (`*.home.arpa` → IP fija del servidor).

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

## Despliegue rápido en Debian Server

1. Clonar o copiar este repositorio en `/opt/stacks/homelab`.
2. Ejecutar el aprovisionamiento del sistema:
   ```bash
   chmod +x scripts/*.sh
   sudo LAN_SUBNET=192.168.1.0/24 ./scripts/setup-host.sh