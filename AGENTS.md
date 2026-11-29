# Drone Design - Instructions to Agents

## Project Structure

This is a docker compose project. Nothing should be running on bare metal, and that includes compilation of CUDA and
building of front-end assets.

## Design interpretation

When an operator asks you to **interpret a design**, read [designs/AGENTS.md](designs/AGENTS.md)
first. It explains how to translate the operator's Markdown into an update to the formal design.

## Version Control

The initial work on the project should be committed directly to `master`. After this, please use feature branches. Use
PR's, and seek code review from the operator unless otherwise directed.

Commits should be short and atomic where practical. Commit messages should typically be short, and should be of the
following format:

```
[Because/So that/To/For [reason for change], [nature of change in imperative tense]
```

For larger commits, bullet points may be better to communicate everything that has been changed.

## Test Automation

The primary purposes of tests are:
- to document what the code is doing
- to safeguard core functionality from breaking during refactoring.

If a test doesn't do one of these things, we probably don't need it.

## CUDA Guidelines

CUDA code in particular does not need to be 'flexible'. Do not add support for other CUDA CC levels beyond what is being
used. Do not add support for variable VRAM availability unless specifically directed by the operator. We do not need
large numbers of CLI flags or config settings that aren't yet being used or varied.

## Docker Guidelines

Docker compose port binding **must** use loopback IP address constraints. (E.g. `127.0.0.1:9080:9080`.)

In general, most of the output should be in version control. Agents may use a Postgresql database and Docker volume
mount, if desired, but this should not be where the specs for the drone are stored. A database would be more appropriate
for RL work, for example.

A makefile should be used to provide a control surface for tasks such as compiling CUDA, building front-end assets etc.
on the relevant containers.

## LLM Behaviour Mitigation

There are some (mostly reactive) notes here, to guide how agents do development.

### Use of on-host implementations

This is a CUDA project. Agents should **not** be creating a parallel on-host C++ implementation of anything that doesn't
actually need to run on-host. We are **not** writing a project that works if a GPU is unavailable. Use of C++, or
on-host tests of C++, should be reserved for code that is primarily supposed to be running on-host. On-device CUDA
kernels do not need raw C++ equivalents, and we do not need tests to ensure that kernels work on-host.

### Makefiles

Makefiles do not need large numbers of unnecessary variables at the top. They need one command that works.

### Reproducibility

We do not, in general, need deterministic reproducibility for simulations or for the compilation of design specs to CAD
designs. No effort should be expended in trying to make simulation runs precisely reproducible.

## Containers and Tools

- `cad` compiles designs on demand using OpenSCAD. Use `make design`.
- `sim` builds and runs the CUDA rotor model with NVIDIA GPU passthrough.
- `web` builds the Three.js frontend. Nginx listens on `127.0.0.1:9080` in the Linux host
  network namespace and proxies `/state` to `sim` over a private Unix socket. The simulator
  has its own isolated network namespace.
