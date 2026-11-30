DESIGN ?= formal/parts/cube.json
# Package downloads use the machine's DNS during image builds.
BAKE = docker buildx bake -f compose.yaml --load --allow=network.host --set '*.network=host'

.PHONY: up down design build test

up:
	$(BAKE) web
	docker compose up -d --no-build --pull never --remove-orphans web

down:
	docker compose down --remove-orphans

design:
	$(BAKE) cad
	docker compose run --rm --pull never --user "$$(id -u):$$(id -g)" cad "$(DESIGN)"

build:
	$(BAKE) cad web

test:
	$(BAKE) cad
	docker compose run --rm --pull never --entrypoint node cad --test cad/compile.test.mjs
