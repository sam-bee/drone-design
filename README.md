# Drone design

A small CAD and CUDA workbench. OpenSCAD builds the geometry from reviewed design files. The included bench has a stationary mount and a two-blade rotor. Three.js draws both parts and rotates the rotor to the angle reported by CUDA.

## Run the bench

The bench runs on Linux with Docker Compose, Buildx, Make, and an NVIDIA driver with GPU access configured for Docker. The simulator targets the development machine's RTX 5050 Laptop GPU (compute capability 12.0). The toolchain is in the containers.

The CAD compiler and simulator server are written in Go. Their Dockerfiles compile the binaries in a Go builder image. The CAD runtime includes OpenSCAD, and the simulator runtime loads the CUDA rotor library. Run `make test` to exercise the CAD compiler against the formal designs in a container.

Run `make up`, then open [the workbench](http://127.0.0.1:9080). Drag to orbit and scroll to zoom. The example has compiled meshes checked in, so you can open it on the first run. Use `make down` to stop the workbench.

## Change a design

1. Edit a file in [designs/parts/](designs/parts/) to describe a shape, dimension, or mounting feature. Edit [designs/assemblies/](designs/assemblies/) to change which parts are present, how they fit, or which part turns.
2. Give Codex, Gemini, or another coding agent this request, substituting the path you edited. **“Read `designs/AGENTS.md` and interpret my changes to `designs/assemblies/rotor-bench.md`. Show me the formal design diff.”** The agent can follow references to other parts.
3. Review the changes in [formal/](formal/). Run `make design` to compile the bench and reload the browser. If the simulator is running, the command restarts it with the new design.

Try changing the rotor clearance from 2 mm to 3 mm. The formal edit should change one clearance. After compilation the rotor should sit 1 mm higher and still turn about the shaft.

To view just the rotor, run `make design DESIGN=formal/parts/rotor.json` and reload the browser. Run `make design` again to return to the assembled bench.

## Work on the simulation

The first model prescribes an angular speed. Open [sim/rotor.cu](sim/rotor.cu) to work on the GPU update. The browser reads the latest angle from `/state`; stopping the `sim` service freezes the rotor while the camera stays usable. Run `make up` after editing CUDA or frontend source to rebuild the images.
