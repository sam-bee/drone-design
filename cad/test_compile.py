"""End-to-end checks for the geometry and placement shared by CUDA and Three.js."""

import json
import math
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


def crossing(a, b, station):
    """Cut an edge at its first coordinate and return the remaining coordinates."""
    if (a[0] <= station) == (b[0] <= station):
        return None
    fraction = (station - a[0]) / (b[0] - a[0])
    return tuple(start + fraction * (end - start) for start, end in zip(a[1:], b[1:]))


def section_segments(vertices, x):
    """Intersect the STL facets with a radial station, returning edges in the YZ plane."""
    for i in range(0, len(vertices), 3):
        triangle = vertices[i:i + 3]
        cuts = (crossing(a, b, x) for a, b in zip(triangle, triangle[1:] + triangle[:1]))
        ends = [point for point in cuts if point is not None]
        if ends:
            yield ends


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
        radius = max(math.hypot(x, y) for x, y, _ in stl_vertices(self.out / rotor["mesh"]))
        self.assertAlmostEqual(2 * radius, 0.080, delta=0.00005)
        specs = load(self.source)
        specs["instances"].append({"id": "spare", "part": "parts/rotor.json", "position_mm": [100, 0, 0]})
        self.source.write_text(json.dumps(specs))
        _, attached, spare = self.compile(self.source)
        self.assertEqual(attached["mesh"], spare["mesh"])
        self.assertEqual(spare["position_m"], [0.1, 0, 0])
        self.assertNotIn("spin", spare)

    def test_hub_bore_and_shoulder_clearance(self):
        mount, rotor = self.compile(self.source)
        vertices = list(stl_vertices(self.out / rotor["mesh"]))
        # At X=0, only the bored hub intersects the section.
        hub = list(section_segments(vertices, 0))
        for (y1, _), (y2, _) in hub:
            self.assertGreater(y1 * y2, 0, "A facet crosses the through-bore")
        hub_radii = [abs(y) for edge in hub for y, _ in edge]
        hub_heights = [z for edge in hub for _, z in edge]
        self.assertAlmostEqual(min(hub_radii), 0.0015, places=6)
        self.assertAlmostEqual(max(hub_radii), 0.005, places=6)
        self.assertAlmostEqual(min(hub_heights), 0.0, places=6)
        self.assertAlmostEqual(max(hub_heights), 0.002, places=6)
        mount_vertices = stl_vertices(self.out / mount["mesh"])
        shoulder_z = max(z for x, y, z in mount_vertices if math.hypot(x, y) > 0.002)
        underside_z = min(z for _, _, z in vertices)
        gap = rotor["position_m"][2] + underside_z - (mount["position_m"][2] + shoulder_z)
        self.assertAlmostEqual(gap, 0.002, places=6)

    def test_blade_sections_are_pitched_for_ccw_rotation_and_twist_toward_the_tip(self):
        rotor, = self.compile(self.formal / "parts/rotor.json")
        vertices = list(stl_vertices(self.out / rotor["mesh"]))
        for side in (-1, 1):
            pitches = []
            for station in (0.014, 0.030):
                with self.subTest(side=side, station_m=station):
                    # CCW motion points toward +Y on the +X blade and -Y on the -X blade.
                    edges = list(section_segments(vertices, side * station))
                    along_motion = [side * y for edge in edges for y, _ in edge]
                    start = min(along_motion)
                    width = max(along_motion) - start
                    mid_heights, thicknesses = [], []
                    for fraction in (0.10, 0.65, 0.90):  # From the trailing edge toward the nose.
                        cuts = (crossing(a, b, side * (start + fraction * width)) for a, b in edges)
                        heights = [point[0] for point in cuts if point is not None]
                        mid_heights.append((max(heights) + min(heights)) / 2)
                        thicknesses.append(max(heights) - min(heights))
                    pitch = math.atan2(mid_heights[-1] - mid_heights[0], 0.80 * width)
                    pitches.append(pitch)
                    self.assertGreater(pitch, 0, "Leading edge must sit above trailing edge")
                    reference_z = mid_heights[0] + (0.65 - 0.10) / 0.80 * (mid_heights[2] - mid_heights[0])
                    self.assertGreater(mid_heights[1], reference_z, "Section camber must curve toward +Z")
                    self.assertGreater(thicknesses[1], thicknesses[0], "Aerofoil must thin toward the trailing edge")
            self.assertGreater(pitches[0], pitches[1], "Pitch must decrease toward the tip")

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
