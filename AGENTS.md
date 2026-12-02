# Drone Design - Instructions to Agents

Read `./README.md` for an introduction to the project and its main purpose.

## Project Structure

This is a docker compose project. Nothing should be running on bare metal, and that includes compilation of CUDA and
building of front-end assets.

## Design interpretation

When an operator asks you to **interpret a design**, use the [interpret-design skill](.agents/skills/interpret-design/SKILL.md).

Keep example-specific names and dimensions in the design files, their acceptance tests, and the configuration that
selects a design. Give the workbench a stable application title and let the viewer load the exported STL.

## Version Control

Please use feature branches and pull requests, and seek code review from the operator, unless otherwise directed.
Open pull requests as ready for review by default. Use a draft pull request only when the operator specifically asks for
a draft.

Commits should be short and atomic where practical. Commit messages should typically be short, and should be of the
following format:

```
[Because/So that/To/For [reason for change], [nature of change in imperative tense]
```

For larger commits, bullet points may be better to communicate everything that has been changed. A PR may have several
atomic commits making related changes in order to achieve a larger feature. These should generally be independently
reviewable. It is explicitly allowed to change the version control history of a feature branch to achieve this neatness.
It is usually better to amend a commit than it is to create a new one with contradictory changes when making alterations
in response to pull request feedback.

The commit history of `master` is protected to be linear on Github.

Branch names do not need to be prepended with things like `feature/` or `docs/`. Just use a simple branch name.

## Test Automation

The primary purposes of tests are:
- to document what the code is doing
- to safeguard core functionality from breaking during refactoring.

If a test doesn't do one of these things, we probably don't need it.

## CUDA Guidelines

Use the [CUDA hardware requirements](docs/simulator/requirements.md#cuda-hardware-requirements) for supported GPUs and
build targets.

We do not need arge numbers of CLI flags or config settings that aren't yet being used or varied.

## Docker Guidelines

In general, most of the design output should be in version control. Agents may use a Postgresql database and Docker volume
mount, if desired, but this should not be where the specs for the drone are stored. A database would be more appropriate
for RL work, for example.

The `Makefile` should be used to provide a control surface for tasks such as compiling CUDA, building front-end assets etc.
on the relevant containers.

## LLM Behaviour Mitigation

There are some (mostly reactive) notes here, to guide how agents do development.

### Use of on-host implementations

For future CUDA simulation work, agents should **not** be creating a parallel on-host C++ implementation of anything
that doesn't actually need to run on-host. We are **not** writing a project that works if a GPU is unavailable. Use of
C++, or on-host tests of C++, should be reserved for code that is primarily supposed to be running on-host. On-device
CUDA kernels do not need raw C++ equivalents, and we do not need tests to ensure that kernels work on-host.

### Makefiles

Build process linting will prevent you from spamming the `Makefile` with variables. Just hard-code values and keep it
simple/inflexible.

### Reproducibility

We do not, in general, need deterministic reproducibility for simulations or for the interpretation of design specs to
CAD designs. No effort should be expended in trying to make simulation runs precisely reproducible. RL runs do not need
reproducible seeds.

### Separate Worktrees

You do not need a separate worktree if you have been asked to change something. Use the checkout provided.

### Tight coupling of HTML and back-end code to a dummy design

Having a dummy object as a placeholder in the design does not mean that the web interface HTML or the back-end code
should be tightly coupled to this one object.

### Backup branches

We do not need a backup branch to preserve a copy of a feature before it was rebased.

## Containers and Tools

- `cad` compiles designs on demand using OpenSCAD. Use `make design`.
- `web` serves the viewer and compiled model on container port `8090`. Compose publishes it on `127.0.0.1` at
  `DRONE_DESIGN_WEB_PORT` from `.env` (default `8090`).
- `make up` starts `cad`, `web` and `dev-tools`. Open the Alpine developer shell with
  `docker compose exec --user "$(id -u):$(id -g)" dev-tools sh`. It provides Playwright CLI, Chromium, jq and Mike Farah's yq.
  Run `lint-makefile Makefile` and `lint-compose` there to run the same checks as CI.
- For the [Playwright CLI skill](.agents/skills/playwright-cli/SKILL.md), run
  `playwright-cli open "http://127.0.0.1:${DRONE_DESIGN_WEB_PORT}"` in that shell. Keep using the same shell for the session.
  The container uses the Linux host network to reach the viewer. Files saved under `/workspace` appear in your checkout.
