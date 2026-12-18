.DEFAULT_GOAL := help
COMPOSE := docker compose

.PHONY: help up up-remote up-all down restart ps stats logs validate fmt-caddy reload-caddy update health backup snapshots

help: ## Muestra todos los comandos disponibles
	@awk 'BEGIN {FS = ":.*##"} /^[a-zA-Z0-9_-]+:.*##/ {printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

up: ## Arranca solo el núcleo ligero (~370 MB RAM)
	$(COMPOSE) up -d

up-remote: ## Arranca núcleo + Tailscale (acceso remoto)
	$(COMPOSE) --profile remote up -d

up-all: ## Arranca todos los servicios y perfiles
	$(COMPOSE) --profile remote --profile downloads --profile media up -d

down: ## Detiene y elimina los contenedores (conserva datos)
	$(COMPOSE) --profile remote --profile downloads --profile media down

restart: ## Reinicia todos los contenedores activos
	$(COMPOSE) restart

ps: ## Lista el estado de los contenedores
	$(COMPOSE) ps

stats: ## Muestra consumo puntual de CPU y RAM por contenedor
	docker stats --no-stream

logs: ## Sigue los logs en vivo (uso: make logs s=caddy)
	$(COMPOSE) logs -f --tail=100 $(s)

validate: ## Valida sintaxis del docker-compose.yml y del Caddyfile
	$(COMPOSE) --profile remote --profile downloads --profile media config --quiet
	docker run --rm -e LOCAL_DOMAIN=home.arpa -v "$$(pwd)/Caddyfile:/etc/caddy/Caddyfile:ro" caddy:2-alpine caddy validate --config /etc/caddy/Caddyfile

fmt-caddy: ## Formatea el Caddyfile in-place
	docker run --rm -v "$$(pwd):/work" caddy:2-alpine caddy fmt --overwrite /work/Caddyfile

reload-caddy: ## Recarga Caddy sin reiniciar el contenedor
	docker exec caddy caddy reload --config /etc/caddy/Caddyfile

update: ## Actualiza imágenes, recrea contenedores y limpia imágenes huérfanas
	$(COMPOSE) pull
	$(COMPOSE) up -d
	docker image prune -f

health: ## Ejecuta el diagnóstico del servidor (opcional: HDD=/dev/sdb)
	sudo HDD_DEVICE=$(HDD) ./scripts/healthcheck.sh

backup: ## Lanza una copia manual con Restic
	sudo ./scripts/backup.sh

snapshots: ## Lista los snapshots disponibles en Restic
	sudo ./scripts/restore.sh --list