.PHONY: up down design build test rebuild rebiuld

up:
	docker compose up -d --build --pull never --remove-orphans

rebuild:
	git pull --ff-only
	$(MAKE) design
	docker compose up -d --build --pull never --remove-orphans --force-recreate web

rebiuld: rebuild

down:
	docker compose down --remove-orphans

design: up
	@mkdir -p compiled
	@set -e; stage=$$(mktemp -d compiled/.export-XXXXXX); \
	trap 'rm -rf "$$stage"' EXIT; \
	docker compose exec -T --user "$$(id -u):$$(id -g)" cad openscad --hardwarnings --export-format asciistl -o "$$stage/model.stl" formal/parts/cube.scad; \
	mv "$$stage/model.stl" compiled/model.stl

build:
	docker compose build

up down build rebuild: | .env

.env: | .env.example
	cp -n .env.example .env

test: design
	docker compose exec -T cad awk -f cad/test-cube.awk compiled/model.stl
