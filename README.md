# Drone design

The workbench shows a stationary 20 mm cube. The [design notes](designs/parts/cube.md) describe its shape and placement.

1. [cube.scad](formal/parts/cube.scad) defines the cube in millimetres.
2. `make design` runs OpenSCAD in the `cad` container and exports [model.stl](compiled/model.stl), the triangles that form its surface.
3. The `web` container serves that file. The [Three.js viewer](web/src/main.ts) draws it in the browser using the same millimetres.

## Run the workbench

Make creates a local `.env` from [.env.example](.env.example) on first use. To choose a different host port, run `make .env`, set `DRONE_DESIGN_WEB_PORT`, and run `make up`. For example, setting it to `8091` makes the viewer available at `http://127.0.0.1:8091`.

On Linux with Docker Compose, Buildx and Make, run `make up` to start the viewer, CAD and developer tools. Open [the default viewer URL](http://127.0.0.1:8090) to see the checked-in cube. Drag to orbit, scroll to zoom, and use **Frame model** to reset the view. Run `make down` to stop all three containers.

After a PR merges, run `make rebuild` (or `make rebiuld`) from the machine's `master` checkout. It pulls the latest changes with `git pull --ff-only`, rebuilds the CAD mesh and web image, and recreates the viewer container. Reload the browser to see the update.

To change the cube, edit `side_mm` in the OpenSCAD file, run `make design`, and reload the page. `make test` rebuilds the mesh and checks that its eight corners match the 20 mm cube described in the design notes.

The [flight physics requirements](docs/simulator/requirements.md) describe future simulator work.

## Pull request reviews

DeepSeek reviews a pull request only when a repository collaborator comments `/review` in the PR conversation. Use `/ask "What changes for the user?"` for a focused question about the diff.

Edit the [code review checklist](.agents/skills/code-review/SKILL.md) to change what DeepSeek checks. Reviews use the checklist and `AGENTS.md` from the default branch.
