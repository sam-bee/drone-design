# Drone design

This project is a workbench for designing a multirotor drone. The current model is a hexacopter with six independently animated rotors, based on the six EMAX RS1606-3300KV motors on hand. See the [motor inventory](docs/hardware/motors.md). The [flight physics requirements](docs/simulator/requirements.md) describe the planned simulator.

![Monocoque hexacopter in the design workbench with component callouts, centre-of-gravity weight vector, and rotor animation controls](docs/viewer/component-labels.png)

## Run the workbench

On Linux with Make and Docker Compose installed, start the workbench from the repository root.

```sh
make up
```

`make up` exports the model before starting the viewer. Open [the viewer at 127.0.0.1:8090](http://127.0.0.1:8090) to see the hexacopter. Drag to orbit, scroll to zoom, or select **Default angle** to reset the view. Run `make down` to stop the workbench.

Use **Dark mode** in the header to switch themes. The viewer follows your device’s theme until you choose one, then remembers your choice in this browser.

Use the **Labels** panel beside the viewport to show or hide overlays on the model. **Component names** shows callouts anchored to individual components (with their masses where known). **Weight** shows the assembled drone’s centre of gravity and a downward weight vector labelled in newtons. Both overlays start off. [See the labeled view](docs/viewer/component-labels.png).

Select **Play rotors** to start the simulation. Each rotor starts at 30 RPM so you can follow a blade by eye while the aircraft rests on the ground. Raise the rotors above hover (~17,130 RPM) to watch the 6-DOF rigid-body response, **Pause rotors** to hold the state, or **Reset** to return to the resting pose. The [hexacopter design note](designs/parts/hexacopter.md#rotor-directions) identifies the spin direction at each arm.

To use a different port, run `make .env`, edit `DRONE_DESIGN_WEB_PORT` in `.env`, then run `make up` and open the viewer on that port. If you change the viewer code or pull an update to it, run `make rebuild` and reload the page.

### GPU requirements

The simulator container (`sim`) runs on CUDA and targets the NVIDIA GeForce RTX 4090, RTX 5050 and RTX 5070 Ti (`sm_89` and `sm_120`). See the [CUDA hardware requirements](docs/simulator/requirements.md#cuda-hardware-requirements) for the build targets. On hosts with multiple GPUs, run `make .env` and set `DRONE_DESIGN_GPU_DEVICE` to the index or UUID of the compute GPU (`nvidia-smi -L`) so graphics-only GPUs are left untouched. To view a model, use a browser with WebGL 2 enabled.

## Project workflow

1. The designer describes the shape, dimensions and placement in Markdown. The [hexacopter design note](designs/parts/hexacopter.md) gives the arm layout, motor and propeller sizes, and landing foot placement.
2. The [interpret-design skill](.agents/skills/interpret-design/SKILL.md) guides the agent through the OpenSCAD change. The designer reviews the diff and any dimensions the agent chose. The current design is in [hexacopter.scad](formal/parts/hexacopter.scad).
3. `make design` runs OpenSCAD on the accepted source and exports a triangle mesh in millimetres. Reload the viewer to inspect the updated model. The generated `compiled/model.stl` and its companion files are ignored by Git.

An optional `designs/parts/<design>.labels.json` file supplies the viewer's callouts as an array of objects with `name`, `detail`, and `anchor` fields. Each `anchor` is an `[x, y, z]` position in the STL's millimetre coordinates. `make design` exports this file as `compiled/model.labels.json` alongside the mesh. Component names and descriptions come from the design metadata, so the viewer can display labels for different designs.

For a design with a `formal/parts/<design>.animation.scad` file, the same command also exports a fixed body, a reusable rotor mesh and a placement manifest. The manifest supplies each rotor’s name, shaft centre in millimetres, starting angle about +Z, spin direction viewed from above and blade mirroring. Designs that supply only the complete STL open in the static viewer.

For a design with a `formal/parts/<design>.mass.scad` file, `make design` also computes component centroids, 3D-printed airframe volume and mass, total weight in newtons, the assembled centre of gravity, the 3×3 inertia tensor about the CG, and ground contact points into `compiled/model.mass.json`. Both the viewer (**Weight** overlay) and the `sim` container load this file when present.

## Containers

| Service | What it does |
| --- | --- |
| `web` | Nginx serves the STL, the TypeScript viewer, and proxies `/ws` to `sim`. Three.js draws the model in the browser. |
| `sim` | C++/CUDA back-end running on the configured GPU. Steps 6-DOF rigid-body dynamics, rotor thrust/torque and ground contact on-device, streams state over WebSockets, and includes Nsight Compute (`ncu`) and Nsight Systems (`nsys`) writing profiles to `benchmarks/`. |
| `cad` | Runs OpenSCAD on Debian to export the mesh. It also runs the geometry check used by `make test`. |
| `dev-tools` | Provides an Alpine shell with Playwright CLI and Chromium for inspecting the viewer, plus the Makefile and Compose checks used in CI. |

## Contributing

### Change the design

Edit the part’s design note, then ask **“Interpret my design.”** You can also name the skill and part explicitly.

> Use the `interpret-design` skill to update the OpenSCAD model from my changes to `designs/parts/hexacopter.md`.

After reviewing the diff, run `make test` to rebuild the STL and check the hexacopter’s motor positions, propeller tips, span, and base height. Reload the viewer to see the result. To switch designs, change the OpenSCAD input and geometry check in the [Makefile](Makefile).

### Pull request reviews

A repository collaborator can comment `/review` on an open pull request to request a DeepSeek review, or `/ask "What changes for the user?"` to ask a focused question about the diff. The repository’s [GitHub Actions workflow](.github/workflows/deepseek-review.yml) runs PR-Agent with DeepSeek.

The review instructions come from the default branch (currently `master`). To change what the reviewer checks, edit the [review checklist](.agents/skills/code-review/SKILL.md) or the [repository instructions](AGENTS.md).
