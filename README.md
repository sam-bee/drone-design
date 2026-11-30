# Drone design

A static CAD workbench. OpenSCAD builds the geometry, and a small JavaScript compiler publishes meshes and their placements. The Three.js viewer opens on a 20 mm cube.

## Run the bench

On Linux with Docker Compose, Buildx and Make, run `make up` and open [the workbench](http://127.0.0.1:9080). The cube mesh is checked in. Drag to orbit, scroll to zoom, and use **Frame model** to reset the view. Run `make down` to stop the viewer.

## Change a design

1. Edit the design notes under [parts](designs/parts/) or [assemblies](designs/assemblies/).
2. Ask a coding agent to read [the design instructions](designs/AGENTS.md), interpret the edited notes, and show the formal design diff.
3. Review the [formal design](formal/), run `make design`, and reload the viewer.

The default design is the [cube](formal/parts/cube.json). To inspect the earlier rotor assembly at rest, run `make design DESIGN=formal/rotor-bench.json`. Run `make design` again to restore the cube. Run `make test` for the CAD checks.

The [aerodynamics and flight physics requirements](docs/simulator/requirements.md) describe proposed experiments and validation cases for a future simulator.
