# Drone design

A small CAD and CUDA workbench. OpenSCAD builds the geometry from reviewed design files. The default bench has two outward-facing propellers at opposite ends of a stationary shaft. Three.js draws each propeller at the angle reported by CUDA. Measured about the shaft’s +X axis, the left propeller turns at −2 rad/s and the right at +1 rad/s.

## Run the bench

The bench runs on Linux with Docker Compose, Buildx, Make, and an NVIDIA driver with GPU access configured for Docker. The simulator targets the development machine's RTX 5050 Laptop GPU (compute capability 12.0). The toolchain is in the containers.

The CAD compiler and simulator server are written in Go. Their Dockerfiles compile the binaries in a Go builder image. The CAD runtime includes OpenSCAD, and the simulator runtime loads the CUDA rotor library. Run `make test` to check the formal designs and exercise independent motion on the GPU.

Run `make up`, then open [the workbench](http://127.0.0.1:9080). Drag to orbit and scroll to zoom. The example has compiled meshes checked in, so you can open it on the first run. Use `make down` to stop the workbench.

## Change a design

1. Edit a file in [designs/parts/](designs/parts/) to describe a shape, dimension, or mounting feature. Edit [designs/assemblies/](designs/assemblies/) to change which parts are present, how they fit, or which part turns.
2. Give Codex, Gemini, or another coding agent this request, substituting the path you edited. **“Read `designs/AGENTS.md` and interpret my changes to `designs/assemblies/opposed-propellers.md`. Show me the formal design diff.”** The agent can follow references to other parts.
3. Review the changes in [formal/](formal/). Run `make design` to compile the design selected by the CAD service in `compose.yaml`, or pass `DESIGN=path/to/design.json` to select another file. Reload the browser to view it. If the simulator is running, the command restarts it with the new design.

The original single-rotor example is available with `make design DESIGN=formal/rotor-bench.json`. In that design, try changing the rotor clearance from 2 mm to 3 mm. The formal edit should change one clearance. After compilation the rotor should sit 1 mm higher and still turn about the shaft.

To view just the rotor, run `make design DESIGN=formal/parts/rotor.json` and reload the browser. Run `make design` again to return to the assembled bench.

## Work on the simulation

Each spinning part has its own prescribed speed and angle. One CUDA kernel advances all angles over the same elapsed interval. The browser reads `/state` once per update and matches angles to parts by ID. The endpoint returns `null` for a static model, the original state object for one moving part, and an array of those objects for multiple moving parts. See [the GPU update](sim/motion.cu). Run `make up` after editing CUDA or frontend source to rebuild the images.
