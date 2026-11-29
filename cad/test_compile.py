"""End-to-end checks for the geometry and placement shared by CUDA and Three.js."""

import json
from pathlib import Path
import shutil
import struct
import tempfile
import unittest

from compile import compile_design


def load(path):
    return json.loads(path.read_text())


def stl_vertices(path):
    data = path.read_bytes()
    count, = struct.unpack_from("<I", data, 80)
    for i in range(count):
        for vertex in range(3):
            yield struct.unpack_from("<3f", data, 96 + 50*i + 12*vertex)


class BenchDesign(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        root = Path(work.name)
        self.formal = root / "formal"
        shutil.copytree(Path(__file__).resolve().parents[1] / "formal", self.formal)
        self.source = self.formal / "rotor-bench.json"
        self.out = root / "compiled"

    def compile(self, source):
        compile_design(source, self.out)
        return load(self.out / "model.json")["nodes"]

    def test_shaft_clearance_tracks_base_dimension_and_rotated_mount(self):
        part_file = self.formal / "parts/mount.json"
        mount = load(part_file)
        mount["parameters_mm"]["base_height_mm"] = 12
        part_file.write_text(json.dumps(mount))
        specs = load(self.source)
        specs["instances"][0].update(position_mm=[10, 20, 30], rotation_deg=[90, 0, 0])
        self.source.write_text(json.dumps(specs))
        mount, rotor = self.compile(self.source)
        self.assertEqual(rotor["rotation_deg"], [90, 0, 0])
        for actual, want in zip(rotor["position_m"], [0.01, 0.006, 0.03]):
            self.assertAlmostEqual(actual, want)
        vertices = list(stl_vertices(self.out / mount["mesh"]))
        base_z = max(z for x, y, z in vertices if x*x + y*y > 0.01**2)
        self.assertAlmostEqual(base_z, 0.012)
        self.assertAlmostEqual(max(z for _, _, z in vertices), 0.017)
        self.assertEqual(rotor["spin"], {"axis": [0, 0, 1], "pivot_m": [0, 0, 0], "speed_rad_s": 1})

    def test_standalone_and_repeated_parts_reference_local_metre_scale_mesh(self):
        rotor, = self.compile(self.formal / "parts/rotor.json")
        self.assertEqual(rotor["position_m"], [0, 0, 0])
        vertices = list(stl_vertices(self.out / rotor["mesh"]))
        self.assertAlmostEqual(max(x for x, _, _ in vertices) - min(x for x, _, _ in vertices), 0.08)
        self.assertAlmostEqual(max(z for _, _, z in vertices), 0.002)
        specs = load(self.source)
        specs["instances"].append({"id": "spare", "part": "parts/rotor.json", "position_mm": [100, 0, 0]})
        self.source.write_text(json.dumps(specs))
        _, attached, spare = self.compile(self.source)
        self.assertEqual(attached["mesh"], spare["mesh"])
        self.assertEqual(spare["position_m"], [0.1, 0, 0])
        self.assertNotIn("spin", spare)

    def test_invalid_clearance_reference_preserves_last_good_design(self):
        self.compile(self.source)
        previous = (self.out / "model.json").read_bytes()
        specs = load(self.source)
        specs["instances"][1]["attach"]["anchor"] = "missing_shaft"
        self.source.write_text(json.dumps(specs))
        with self.assertRaisesRegex(ValueError, "unknown anchor 'missing_shaft'"):
            self.compile(self.source)
        self.assertEqual((self.out / "model.json").read_bytes(), previous)

    def test_two_spinning_instances_preserve_last_good_design(self):
        self.compile(self.source)
        previous = (self.out / "model.json").read_bytes()
        specs = load(self.source)
        specs["instances"][0]["spin"] = specs["instances"][1]["spin"]
        self.source.write_text(json.dumps(specs))
        with self.assertRaisesRegex(ValueError, "Remove spin from either 'mount' or 'rotor'"):
            self.compile(self.source)
        self.assertEqual((self.out / "model.json").read_bytes(), previous)
