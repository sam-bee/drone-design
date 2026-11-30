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
	@mkdir -p compiled
	@set -e; stage=$$(mktemp -d compiled/.export-XXXXXX); \
	trap 'rm -rf "$$stage"' EXIT; \
	docker compose run --rm --pull never --user "$$(id -u):$$(id -g)" cad -o "$$stage/model.stl" formal/parts/cube.scad; \
	mv "$$stage/model.stl" compiled/model.stl

build:
	$(BAKE) cad web

up down design build: | .env

.env: | .env.example
	cp -n .env.example $@

test: design
	docker compose run --rm --pull never --entrypoint awk cad -f cad/test-cube.awk compiled/model.stl

.PHONY: playwright
playwright: up
	$(BAKE) playwright
	docker compose run --rm --pull never --user "$$(id -u):$$(id -g)" playwright
