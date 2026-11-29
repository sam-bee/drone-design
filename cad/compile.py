"""Compile an accepted part or assembly into a metre-scale scene bundle."""

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import re
import struct
import subprocess
import tempfile


def read_spec(path):
    try:
        with path.open() as stream:
            spec = json.load(stream)
    except (OSError, ValueError) as exc:
        raise ValueError(f"{path}: {exc}") from exc
    if not isinstance(spec, dict):
        raise ValueError(f"{path}: expected a JSON object")
    return spec


def fields(obj, required, optional, label):
    if not isinstance(obj, dict):
        raise ValueError(f"{label}: expected an object")
    missing = set(required) - obj.keys()
    extra = obj.keys() - set(required) - set(optional)
    if missing or extra:
        raise ValueError(f"{label}: missing fields {sorted(missing)}, unknown fields {sorted(extra)}")


def string(value, label):
    if not isinstance(value, str) or not value.strip():
        raise ValueError(f"{label}: expected a non-empty string")
    return value


def identifier(value, label):
    if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_-]*", string(value, label)):
        raise ValueError(f"{label}: expected an identifier such as rotor or left-rotor")
    return value


def number(value, label):
    if type(value) not in (float, int) or not math.isfinite(value):
        raise ValueError(f"{label}: expected a finite number")
    return value


def vector(value, label, parameters=None):
    if not isinstance(value, list) or len(value) != 3:
        raise ValueError(f"{label}: expected three coordinates")
    result = []
    for coord in value:
        if parameters is not None and isinstance(coord, str):
            if coord not in parameters:
                raise ValueError(f"{label}: unknown dimension {coord!r}")
            coord = parameters[coord]
        result.append(number(coord, label))
    return result


def metres(coords):
    return [mm / 1000 for mm in coords]


def rotate(coords, rotation_deg):
    """Map a part-local vector to the assembly frame using intrinsic XYZ angles."""
    x, y, z = coords
    rx, ry, rz = map(math.radians, rotation_deg)
    x, y = math.cos(rz)*x - math.sin(rz)*y, math.sin(rz)*x + math.cos(rz)*y
    x, z = math.cos(ry)*x + math.sin(ry)*z, -math.sin(ry)*x + math.cos(ry)*z
    y, z = math.cos(rx)*y - math.sin(rx)*z, math.sin(rx)*y + math.cos(rx)*z
    return [x, y, z]


def render_mesh(script, parameters, dest):
    command = ["openscad", "--hardwarnings", "--export-format", "binstl", "-o", str(dest)]
    for key, value in parameters.items():
        if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", key):
            raise ValueError(f"{script}: invalid OpenSCAD parameter {key!r}")
        command.extend(["-D", f"{key}={number(value, key)}"])
    run = subprocess.run(command + [str(script)], capture_output=True, text=True)
    if run.returncode or "ERROR:" in run.stderr or "WARNING:" in run.stderr or not dest.is_file():
        raise ValueError(f"{script}: OpenSCAD export failed\n{run.stderr.strip()}")

    mesh = bytearray(dest.read_bytes())
    count = struct.unpack_from("<I", mesh, 80)[0] if len(mesh) >= 84 else 0
    if not count or len(mesh) != 84 + count * 50:
        raise ValueError(f"{script}: expected a nonempty binary STL")
    # Each triangle stores a unit normal, nine vertex coordinates, then two attribute bytes.
    for offset in range(84 + 12, len(mesh), 50):
        vertices = struct.unpack_from("<9f", mesh, offset)
        struct.pack_into("<9f", mesh, offset, *metres(vertices))
    dest.write_bytes(mesh)
    return hashlib.sha256(mesh).hexdigest()[:12]


def load_part(path, temp, spec=None):
    if spec is None:
        spec = read_spec(path)
    fields(spec, ("id", "name", "type", "cad", "parameters_mm"), ("anchors_mm",), str(path))
    if spec["type"] != "part":
        raise ValueError(f"{path}: instance must reference a part")
    part_id = identifier(spec["id"], f"{path} id")
    name = string(spec["name"], f"{path} name")
    parameters = spec["parameters_mm"]
    anchors = spec.get("anchors_mm", {})
    if not isinstance(parameters, dict) or not isinstance(anchors, dict):
        raise ValueError(f"{path}: parameters_mm and anchors_mm must be objects")
    anchors = {key: vector(val, f"{path} anchor {key}", parameters) for key, val in anchors.items()}
    script = path.parent / string(spec["cad"], f"{path} cad")
    candidate = temp / "export.stl"
    digest = render_mesh(script, parameters, candidate)
    mesh = f"meshes/{part_id}-{digest}.stl"
    candidate.replace(temp / mesh)
    return {"id": part_id, "name": name, "anchors": anchors, "mesh": mesh}


def resolve_anchor(part, key):
    key = string(key, "anchor name")
    if key not in part["anchors"]:
        raise ValueError(f"unknown anchor {key!r} on part {part['id']!r}")
    return part["anchors"][key]


def placement(instance, part, placed):
    if "attach" not in instance:
        return (vector(instance.get("position_mm", [0, 0, 0]), "position_mm"),
                vector(instance.get("rotation_deg", [0, 0, 0]), "rotation_deg"))
    if "position_mm" in instance:
        raise ValueError("choose one placement field: attach or position_mm")
    attach = instance["attach"]
    fields(attach, ("parent", "anchor", "own_anchor", "gap_mm"), (), "attach")
    parent_id = identifier(attach["parent"], "attach.parent")
    if parent_id not in placed:
        raise ValueError(f"attach.parent {parent_id!r} must refer to an earlier instance")
    parent, parent_pos, parent_rot = placed[parent_id]
    parent_anchor = list(resolve_anchor(parent, attach["anchor"]))
    parent_anchor[2] += number(attach["gap_mm"], "attach.gap_mm")
    rotation = vector(instance.get("rotation_deg", parent_rot), "rotation_deg")
    target = rotate(parent_anchor, parent_rot)
    own = rotate(resolve_anchor(part, attach["own_anchor"]), rotation)
    return [p + t - o for p, t, o in zip(parent_pos, target, own)], rotation


def spin_state(spin):
    fields(spin, ("axis", "pivot_mm", "speed_rad_s"), (), "spin")
    axis = vector(spin["axis"], "spin.axis")
    if not math.isclose(math.hypot(*axis), 1.0, rel_tol=1e-6):
        raise ValueError("spin.axis: expected a unit vector in the local frame")
    return {"axis": axis, "pivot_m": metres(vector(spin["pivot_mm"], "spin.pivot_mm")),
            "speed_rad_s": number(spin["speed_rad_s"], "spin.speed_rad_s")}


def compile_design(source, output):
    source = source.resolve()
    spec = read_spec(source)
    name = string(spec.get("name"), f"{source} name")
    if spec.get("type") == "part":
        instances = [{"id": spec.get("id"), "part": source.name}]
    elif spec.get("type") == "assembly":
        fields(spec, ("type", "name", "instances"), (), str(source))
        instances = spec["instances"]
        if not isinstance(instances, list) or not instances:
            raise ValueError(f"{source}: assembly needs at least one instance")
    else:
        raise ValueError(f"{source}: type must be part or assembly")

    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output) as staging:
        temp = Path(staging)
        (temp / "meshes").mkdir()
        parts, placed, nodes = {}, {}, []
        spinning_id = None
        for index, instance in enumerate(instances):
            label = f"{source}: instances[{index}]"
            fields(instance, ("id", "part"), ("name", "position_mm", "rotation_deg", "attach", "spin"), label)
            node_id = identifier(instance["id"], label)
            if node_id in placed:
                raise ValueError(f"{label}: duplicate instance id {node_id!r}")
            part_path = (source.parent / string(instance["part"], label)).resolve()
            if part_path not in parts:
                parts[part_path] = load_part(part_path, temp, spec if part_path == source else None)
            part = parts[part_path]
            position, rotation = placement(instance, part, placed)
            node = {"id": node_id, "name": string(instance.get("name", part["name"]), label),
                    "mesh": part["mesh"], "position_m": metres(position), "rotation_deg": rotation}
            if "spin" in instance:
                if spinning_id is not None:
                    raise ValueError(f"{source}: the simulator supports one spinning instance. "
                                     f"Remove spin from either {spinning_id!r} or {node_id!r}.")
                node["spin"] = spin_state(instance["spin"])
                spinning_id = node_id
            nodes.append(node)
            placed[node_id] = (part, position, rotation)

        manifest = temp / "model.json"
        manifest.write_text(json.dumps({"name": name, "nodes": nodes}, indent=2, allow_nan=False) + "\n")
        # Publish complete files, with the entry point last. Readers can finish loading older bundles.
        (output / "meshes").mkdir(exist_ok=True)
        for mesh in (temp / "meshes").iterdir():
            os.replace(mesh, output / "meshes" / mesh.name)
        os.replace(manifest, output / "model.json")
    print(f"Compiled {name!r}: {len(nodes)} instance(s), {len(parts)} part(s) -> {output / 'model.json'}")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("source", type=Path, nargs="?", default=Path("formal/rotor-bench.json"))
    cli.add_argument("output", type=Path, nargs="?", default=Path("compiled"))
    args = cli.parse_args()
    try:
        compile_design(args.source, args.output)
    except (OSError, ValueError, OverflowError) as error:
        cli.exit(1, f"Design error: {error}\n")
