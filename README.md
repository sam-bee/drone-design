# Drone design

The workbench shows a stationary 20 mm cube. The [design notes](designs/parts/cube.md) describe its shape and placement.

1. [cube.scad](formal/parts/cube.scad) defines the cube in millimetres.
2. `make design` runs OpenSCAD in the `cad` container and exports [model.stl](compiled/model.stl), the triangles that form its surface.
3. The `web` container serves that file. The [Three.js viewer](web/src/main.ts) draws it in the browser using the same millimetres.

## Run the workbench

Make creates a local `.env` from [.env.example](.env.example) on first use. To choose a different host port, run `make .env`, set `DRONE_DESIGN_WEB_PORT`, and run `make up`. For example, setting it to `8091` makes the viewer available at `http://127.0.0.1:8091`.

On Linux with Docker Compose, Buildx and Make, run `make up` and open [the default viewer URL](http://127.0.0.1:8090). The STL is checked in, so you can open the cube immediately. Drag to orbit, scroll to zoom, and use **Frame model** to reset the view. Run `make down` to stop it.

To change the cube, edit `side_mm` in the OpenSCAD file, run `make design`, and reload the page. `make test` rebuilds the mesh and checks that its eight corners match the 20 mm cube described in the design notes.

The [flight physics requirements](docs/simulator/requirements.md) describe future simulator work.

## Pull request reviews

DeepSeek reviews pull requests from this repository when they open ready for review or move out of draft. On any open PR, a repository collaborator can comment `/review` to rerun the review or `/ask "What changes for the user?"` to ask about the diff.

Edit the [code review checklist](.agents/skills/code-review/SKILL.md) to change what DeepSeek checks. Reviews use the checklist and `AGENTS.md` from the default branch.
