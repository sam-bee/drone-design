# Drone design

This project is a workbench for designing a multirotor drone. A quadcopter and a hexacopter are both possibilities. The current example is a stationary 20 mm cube you can use to try the CAD workflow. The [flight physics requirements](docs/simulator/requirements.md) describe the planned simulator.

## Run the workbench

On Linux with Make and Docker Compose installed, start the workbench from the repository root.

```sh
make up
```

Open [the viewer at 127.0.0.1:8090](http://127.0.0.1:8090) to see the checked-in cube. Drag to orbit, scroll to zoom, or select **Frame model** to reset the view. Run `make down` to stop the workbench.

To use a different port, run `make .env`, edit `DRONE_DESIGN_WEB_PORT` in `.env`, then run `make up` and open the viewer on that port. If you change the viewer code or pull an update to it, run `make rebuild` and reload the page.

### GPU requirements

The current workbench runs without CUDA. To view a model, use a browser with WebGL 2 enabled. The planned CUDA flight simulator targets the NVIDIA GeForce RTX 4090, RTX 5050 and RTX 5070 Ti. See the [CUDA hardware requirements](docs/simulator/requirements.md#cuda-hardware-requirements) for the build targets.

## Project workflow

1. The designer describes a part’s shape, dimensions and placement in Markdown. The [cube design note](designs/parts/cube.md) gives its side length and says where its base should sit.
2. An agent interprets the note and updates the matching OpenSCAD source. The designer reviews the diff and any dimensions the agent chose. For the cube, the result is [cube.scad](formal/parts/cube.scad).
3. `make design` runs OpenSCAD on the accepted source and exports a triangle mesh in millimetres. Reload the viewer to inspect the updated [model.stl](compiled/model.stl).

## Containers

| Service | What it does |
| --- | --- |
| `web` | Nginx serves the STL and the TypeScript viewer. Three.js draws the model in the browser. |
| `cad` | Runs OpenSCAD on Debian to export the mesh. It also runs the geometry check used by `make test`. |
| `dev-tools` | Provides an Alpine shell with Playwright CLI and Chromium for inspecting the viewer, plus the Makefile and Compose checks used in CI. |

## Contributing

### Change the design

Edit the part’s design note, then ask an agent to interpret the change. For the cube, you could use this prompt.

> Interpret my changes to `designs/parts/cube.md`. Update the matching OpenSCAD file, show me the diff, and point out any dimensions you chose.

Review the proposed OpenSCAD change against the note. The [design interpretation guide](designs/AGENTS.md) specifies millimetres for dimensions and +Z as the up direction.

Run `make test` to rebuild the STL and check the cube’s eight corners, then reload the viewer. If you change the cube’s dimensions or placement, update the [geometry check](cad/test-cube.awk) to match. To switch to a different part, change the OpenSCAD input and geometry check in the [Makefile](Makefile).

### Pull request reviews

A repository collaborator can comment `/review` on an open pull request to request a DeepSeek review, or `/ask "What changes for the user?"` to ask a focused question about the diff. The repository’s [GitHub Actions workflow](.github/workflows/deepseek-review.yml) runs PR-Agent with DeepSeek.

The review instructions come from the default branch (currently `master`). To change what the reviewer checks, edit the [review checklist](.agents/skills/code-review/SKILL.md) or the [repository instructions](AGENTS.md).
