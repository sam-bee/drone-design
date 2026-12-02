---
name: code-review
description: Review workbench pull requests for regressions in the container build, Compose networking, and viewer behavior.
---

# Workbench code review

Review the changed lines against the repository rules in `AGENTS.md`. For each finding, cite the line that introduces the problem and describe a concrete way a developer or user would encounter it.

- Skip CAD model sources (`.scad`) and exported meshes (`.stl`). Review the build, tests, and viewer code that handles those files for software regressions.
- When Compose port mappings change, check the host address in both short and long syntax. Flag a published port if the change makes a local service reachable on external interfaces.
- When Make targets or build scripts change, trace where each compiler or asset build runs. Flag a new host dependency if the documented Make command now requires a tool that belongs in a project container.
- When the viewer or server changes, check whether selecting a different design would still display its exported STL. Flag assumptions about example names, dimensions, or mesh geometry in shared code.
