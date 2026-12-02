.PHONY: up down design build test rebuild

up:
	docker compose up -d --build --pull never --remove-orphans

rebuild:
	docker compose up -d --build --pull never --remove-orphans --force-recreate web

down:
	docker compose down --remove-orphans

design: up
	@mkdir -p compiled
	@set -e; design=hexacopter; stage=$$(mktemp -d compiled/.export-XXXXXX); \
	trap 'rm -rf "$$stage"' EXIT; \
	if [ -f "designs/parts/$$design.labels.json" ]; then \
		cp "designs/parts/$$design.labels.json" "$$stage/model.labels.json"; \
	fi; \
	docker compose exec -T --user "$$(id -u):$$(id -g)" cad openscad --hardwarnings --export-format asciistl -o "$$stage/model.stl" "formal/parts/$$design.scad"; \
	docker compose exec -T --user "$$(id -u):$$(id -g)" cad flock compiled sh -ec ' \
		rm -f compiled/model.labels.json; \
		mv "$$1/model.stl" compiled/model.stl; \
		if [ -f "$$1/model.labels.json" ]; then mv "$$1/model.labels.json" compiled/; fi' sh "$$stage"

build:
	docker compose build

up down build rebuild: | .env

.env: | .env.example
	cp -n .env.example .env

test: design
	docker compose exec -T cad awk -f cad/test-hexacopter.awk compiled/model.stl
