# Interpret a design

The files in `parts/` and `assemblies/` are the operator's design notes. The operator can use ordinary Markdown, links, sketches of intent, and measurements. A request to “interpret” means to translate those notes into reviewable files under `formal/`. Leave the operator's wording intact unless they also ask to edit it.

1. Read the requested notes and follow their part references. Compare them with the corresponding current files in `formal/`. For a changed part, also check which assemblies use its named features. Keep existing instance and feature IDs so the CAD compiler and viewer continue to refer to the same objects.
2. A standalone part has a JSON file under `formal/parts/` naming its OpenSCAD geometry, dimensions and local anchors. Geometry is drawn in millimetres, in a right-handed, Z-up frame. Pass dimensions to the CAD script by name. An anchor coordinate may refer to a dimension by name, so a mounting face moves with the part. A new shape can have its own small `.scad` file.
3. An assembly under `formal/` references its part files using relative paths. Preserve fits and clearances as named attachments. For a moving instance, keep its pivot and axis in local coordinates and its signed speed in radians per second. The CAD format supports spin metadata on one instance. The viewer displays its resting pose. A single part can also be opened by itself.
4. Preserve units and distinguish measurements from estimates. Use judgement where the notes explicitly delegate a choice. If dimensions conflict or a required fit is underspecified, point to the passages and ask about that decision. Leave unknown physical properties open until the model needs them.
5. Show the operator the smallest formal diff that implements the request. Identify any choices you made. `make design` builds the accepted files and publishes the result to the viewer. Compiled manifests and meshes are generated from those files.

## Worked example

The bench notes place the rotor's underside 2 mm above the mount's top face. In `formal/parts/mount.json`, the `shaft_seat` anchor's height follows `base_height_mm`. The assembly describes the fit using this fragment:

```json
"attach": {
  "parent": "mount",
  "anchor": "shaft_seat",
  "own_anchor": "underside",
  "gap_mm": 2
}
```

If the operator changes “2 mm clearance” to “3 mm clearance”, change `gap_mm` to `3`. The existing 8 mm mount places the rotor underside at 11 mm after compilation. A later change to mount height will carry the rotor with it.
