.PHONY: up down design build test

up:
	docker compose build web
	docker compose up -d --no-build --pull never --remove-orphans web

down:
	docker compose down --remove-orphans

design:
	docker compose build cad
	@mkdir -p compiled
	@set -e; stage=$$(mktemp -d compiled/.export-XXXXXX); \
	trap 'rm -rf "$$stage"' EXIT; \
	docker compose run --rm --pull never --user "$$(id -u):$$(id -g)" cad -o "$$stage/model.stl" formal/parts/cube.scad; \
	mv "$$stage/model.stl" compiled/model.stl

build:
	docker compose build cad web

up down design build dev-tools: | .env

.env: | .env.example
	cp -n .env.example .env

test: design
	docker compose run --rm --pull never --entrypoint awk cad -f cad/test-cube.awk compiled/model.stl

.PHONY: dev-tools playwright
playwright: up

dev-tools playwright:
	docker compose run --build --rm --user "$$(id -u):$$(id -g)" dev-tools
