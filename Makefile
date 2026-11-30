DESIGN ?= formal/opposed-propellers.json
# Package downloads use the machine's DNS during image builds.
BAKE = docker buildx bake -f compose.yaml --load --allow=network.host --set '*.network=host'

.PHONY: up down design build test

up:
	$(BAKE) sim web
	docker compose up -d --no-build --pull never sim web

down:
	docker compose down

design:
	$(BAKE) cad
	docker compose run --rm --pull never --user "$$(id -u):$$(id -g)" cad "$(DESIGN)"
	@if docker compose ps --status running --services | grep -qx sim; then docker compose restart sim; fi

build:
	$(BAKE) cad sim web

test:
	$(BAKE) --set cad.target=test --set cad.tags=drone-design-cad-test:local --set sim.target=test --set sim.tags=drone-design-sim-test:local cad sim
	docker run --rm --network none drone-design-cad-test:local
	docker run --rm --network none --gpus 1 drone-design-sim-test:local
