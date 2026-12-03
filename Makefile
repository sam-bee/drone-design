.PHONY: up down design build test rebuild export-design

up: export-design
	docker compose up -d --build --pull never --remove-orphans
	docker compose restart sim

rebuild: export-design
	docker compose up -d --build --pull never --remove-orphans --force-recreate web sim

down:
	docker compose down --remove-orphans

design: up

export-design: | .env compiled
	docker compose run --rm --build --pull never --no-deps -T --user "$$(id -u):$$(id -g)" cad sh cad/export-design.sh hexacopter

compiled:
	mkdir -p compiled

build:
	docker compose build

down build: | .env

.env: | .env.example
	cp -n .env.example .env

test: design
	docker compose exec -T cad awk -f cad/test-hexacopter.awk compiled/model.stl
	docker compose exec -T dev-tools node cad/test-rotor-exports.js
	docker compose exec -T dev-tools node cad/test-mass-export.js
	docker compose exec -T sim /usr/local/bin/test-physics-engine
	docker compose exec -T dev-tools node dev-tools/test-sim-ws.js
