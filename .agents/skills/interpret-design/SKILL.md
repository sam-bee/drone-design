---
name: interpret-design
description: Translate this workbench’s Markdown part notes into reviewable OpenSCAD changes when the operator asks to “interpret my design” or interpret edits under designs/parts/.
---

# Interpret a design

1. Read the part note the operator named in `designs/parts/` and the corresponding source in `formal/parts/`. If they gave no path, use the changed notes and conversation to identify the part. Ask which part they mean if the scope is still unclear. Preserve the operator’s wording unless they also requested a prose edit.
2. Make the smallest OpenSCAD change that satisfies the note. Use millimetres and +Z up. Preserve dimensions and placement the change does not affect. If conflicting measurements would produce different shapes, ask which measurement to use.
3. If a geometry check asserts a dimension or placement the note changed, update that expectation from the note. Show the OpenSCAD diff for review and identify any dimensions or placement you chose. If the source already matches the note, say so.
4. The `Makefile` selects the part and its geometry check. When exporting an accepted design, confirm that the selected part is the one the operator wants to view. Run `make design` from the repository root, or `make test` to export and run the check in one pass. Both use the CAD container. Reload the viewer to see `compiled/model.stl`.
