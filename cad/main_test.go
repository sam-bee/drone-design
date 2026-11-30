package main

import (
	"bytes"
	"encoding/binary"
	"encoding/json"
	"math"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
)

type bench struct{ source, rotor, mount, output string }

func fixture(t *testing.T) bench {
	t.Helper()
	root := t.TempDir()
	formal := filepath.Join(root, "formal")
	if err := os.CopyFS(formal, os.DirFS("../formal")); err != nil {
		t.Fatal(err)
	}
	return bench{filepath.Join(formal, "rotor-bench.json"), filepath.Join(formal, "parts/rotor.json"), filepath.Join(formal, "parts/mount.json"), filepath.Join(root, "compiled")}
}

func read(t *testing.T, path string) []byte {
	t.Helper()
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	return data
}

func edit(t *testing.T, path string, change func(map[string]any)) {
	t.Helper()
	var spec map[string]any
	if err := json.Unmarshal(read(t, path), &spec); err != nil {
		t.Fatal(err)
	}
	change(spec)
	data, err := json.Marshal(spec)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(path, data, 0644); err != nil {
		t.Fatal(err)
	}
}

func (b bench) compile(t *testing.T, source string) []node {
	t.Helper()
	if err := compileDesign(source, b.output); err != nil {
		t.Fatal(err)
	}
	var model scene
	if err := json.Unmarshal(read(t, filepath.Join(b.output, "model.json")), &model); err != nil {
		t.Fatal(err)
	}
	return model.Nodes
}

func (b bench) vertices(t *testing.T, n node) []vec {
	t.Helper()
	data := read(t, filepath.Join(b.output, n.Mesh))
	if len(data) < 84 || len(data) != 84+50*int(binary.LittleEndian.Uint32(data[80:])) {
		t.Fatal("invalid binary STL")
	}
	var vertices []vec
	for facet := 84; facet < len(data); facet += 50 {
		for start := facet + 12; start < facet+48; start += 12 {
			var v vec
			for i := range v {
				v[i] = float64(math.Float32frombits(binary.LittleEndian.Uint32(data[start+4*i:])))
			}
			vertices = append(vertices, v)
		}
	}
	return vertices
}

func near(t *testing.T, got, want, tolerance float64) {
	t.Helper()
	if !(math.Abs(got-want) <= tolerance) {
		t.Fatalf("got %g, want %g (tolerance %g)", got, want, tolerance)
	}
}

func TestClearanceFollowsRotatedMount(t *testing.T) {
	b := fixture(t)
	edit(t, b.mount, func(spec map[string]any) { spec["parameters_mm"].(map[string]any)["base_height_mm"] = 12 })
	edit(t, b.source, func(spec map[string]any) {
		mount := spec["instances"].([]any)[0].(map[string]any)
		mount["position_mm"], mount["rotation_deg"] = vec{10, 20, 30}, vec{90, 0, 0}
	})
	nodes := b.compile(t, b.source)
	rotor := nodes[1]
	if rotor.Rotation != (vec{90, 0, 0}) || rotor.Spin == nil || *rotor.Spin != (spinState{Axis: vec{0, 0, 1}, Speed: 1}) {
		t.Fatalf("unexpected rotor: %+v", rotor)
	}
	for i, want := range (vec{0.01, 0.006, 0.03}) {
		near(t, rotor.Position[i], want, 1e-7)
	}
	var base, shaft float64
	for _, v := range b.vertices(t, nodes[0]) {
		shaft = math.Max(shaft, v[2])
		if math.Hypot(v[0], v[1]) > 0.01 {
			base = math.Max(base, v[2])
		}
	}
	near(t, base, 0.012, 1e-7)
	near(t, shaft, 0.017, 1e-7)
}

func TestOpposedPropellers(t *testing.T) {
	b := fixture(t)
	nodes := b.compile(t, filepath.Join(filepath.Dir(b.source), "opposed-propellers.json"))
	if len(nodes) != 3 || nodes[0].ID != "shaft" || nodes[0].Spin != nil {
		t.Fatalf("expected a stationary shaft and two propellers, got %+v", nodes)
	}
	for i, want := range []struct {
		id       string
		x, speed float64
	}{{"left", 0.002, -2}, {"right", 0.058, 1}} {
		n := nodes[i+1]
		if n.ID != want.id || n.Spin == nil {
			t.Fatalf("missing spinning propeller %q: %+v", want.id, n)
		}
		near(t, n.Position[0], want.x, 1e-9)
		axis := n.Spin.Axis.rotated(n.Rotation)
		near(t, axis[0]*n.Spin.Speed, want.speed, 1e-9)
	}
}

func TestStandaloneAndRepeatedParts(t *testing.T) {
	b := fixture(t)
	rotor := b.compile(t, b.rotor)[0]
	if rotor.Position != (vec{}) {
		t.Fatal(rotor.Position)
	}
	var radius float64
	for _, v := range b.vertices(t, rotor) {
		radius = math.Max(radius, math.Hypot(v[0], v[1]))
	}
	near(t, 2*radius, 0.080, 0.00005)
	edit(t, b.source, func(spec map[string]any) {
		spec["instances"] = append(spec["instances"].([]any), map[string]any{"id": "spare", "part": "parts/rotor.json", "position_mm": vec{100, 0, 0}})
	})
	nodes := b.compile(t, b.source)
	if nodes[1].Mesh != nodes[2].Mesh || nodes[2].Position != (vec{0.1, 0, 0}) || nodes[2].Spin != nil {
		t.Fatal(nodes)
	}
}

type point struct{ y, z float64 }
type edge [2]point

func crossing(a, b, station float64) (float64, bool) {
	if (a <= station) == (b <= station) {
		return 0, false
	}
	return (station - a) / (b - a), true
}

// Intersect each STL triangle with the plane x = station.
func section(vertices []vec, station float64) []edge {
	var edges []edge
	for i := 0; i < len(vertices); i += 3 {
		var hits []point
		for j := range 3 {
			a, b := vertices[i+j], vertices[i+(j+1)%3]
			if f, ok := crossing(a[0], b[0], station); ok {
				hits = append(hits, point{a[1] + f*(b[1]-a[1]), a[2] + f*(b[2]-a[2])})
			}
		}
		if len(hits) == 2 {
			edges = append(edges, edge{hits[0], hits[1]})
		}
	}
	return edges
}

func TestBoreAndShoulderClearance(t *testing.T) {
	b := fixture(t)
	nodes := b.compile(t, b.source)
	vertices := b.vertices(t, nodes[1])
	var radii, heights []float64
	for _, e := range section(vertices, 0) {
		if e[0].y*e[1].y <= 0 {
			t.Fatal("facet crosses the through-bore")
		}
		for _, p := range e {
			radii = append(radii, math.Abs(p.y))
			heights = append(heights, p.z)
		}
	}
	if len(radii) == 0 {
		t.Fatal("missing hub section")
	}
	near(t, slices.Min(radii), 0.0015, 5e-7)
	near(t, slices.Max(radii), 0.005, 5e-7)
	near(t, slices.Min(heights), 0, 5e-7)
	near(t, slices.Max(heights), 0.002, 5e-7)
	shoulder, underside := math.Inf(-1), math.Inf(1)
	for _, v := range b.vertices(t, nodes[0]) {
		if math.Hypot(v[0], v[1]) > 0.002 {
			shoulder = math.Max(shoulder, v[2])
		}
	}
	for _, v := range vertices {
		underside = math.Min(underside, v[2])
	}
	near(t, nodes[1].Position[2]+underside-nodes[0].Position[2]-shoulder, 0.002, 5e-7)
}

func sectionPitch(t *testing.T, edges []edge, side float64) float64 {
	t.Helper()
	var ys []float64
	for _, e := range edges {
		for _, p := range e {
			ys = append(ys, side*p.y)
		}
	}
	if len(ys) == 0 {
		t.Fatal("missing blade section")
	}
	start := slices.Min(ys)
	width := slices.Max(ys) - start
	var mid, thickness [3]float64
	for i, f := range []float64{0.10, 0.65, 0.90} {
		var heights []float64
		for _, e := range edges {
			a, b := e[0], e[1]
			if u, ok := crossing(a.y, b.y, side*(start+f*width)); ok {
				heights = append(heights, a.z+u*(b.z-a.z))
			}
		}
		if len(heights) == 0 {
			t.Fatal("missing aerofoil surface")
		}
		lo, hi := slices.Min(heights), slices.Max(heights)
		mid[i], thickness[i] = (hi+lo)/2, hi-lo
	}
	if mid[2] <= mid[0] {
		t.Fatal("leading edge must sit above trailing edge")
	}
	if mid[1] <= mid[0]+(0.65-0.10)/0.80*(mid[2]-mid[0]) {
		t.Fatal("section camber must curve toward +Z")
	}
	if thickness[1] <= thickness[0] {
		t.Fatal("section must thin toward the trailing edge")
	}
	return math.Atan2(mid[2]-mid[0], 0.80*width)
}

func TestBladePitchDecreasesTowardTip(t *testing.T) {
	b := fixture(t)
	vertices := b.vertices(t, b.compile(t, b.rotor)[0])
	for _, side := range []float64{-1, 1} {
		root := sectionPitch(t, section(vertices, side*0.014), side)
		tip := sectionPitch(t, section(vertices, side*0.030), side)
		if root <= tip {
			t.Errorf("side %g: root pitch %g <= tip pitch %g", side, root, tip)
		}
	}
}

func TestInvalidDesignPreservesManifest(t *testing.T) {
	for _, tc := range []struct {
		name, message string
		change        func([]any)
	}{
		{"bad anchor", `unknown anchor "missing_shaft"`, func(items []any) { items[1].(map[string]any)["attach"].(map[string]any)["anchor"] = "missing_shaft" }},
		{"bad spin axis", "spin.axis: expected a unit vector", func(items []any) { items[1].(map[string]any)["spin"].(map[string]any)["axis"] = vec{} }},
	} {
		t.Run(tc.name, func(t *testing.T) {
			b := fixture(t)
			b.compile(t, b.source)
			manifest := filepath.Join(b.output, "model.json")
			previous := read(t, manifest)
			edit(t, b.source, func(spec map[string]any) { tc.change(spec["instances"].([]any)) })
			err := compileDesign(b.source, b.output)
			if err == nil || !strings.Contains(err.Error(), tc.message) {
				t.Fatalf("expected %q, got %v", tc.message, err)
			}
			if !bytes.Equal(previous, read(t, manifest)) {
				t.Fatal("failed compile replaced manifest")
			}
		})
	}
}

func TestStrictInstanceFields(t *testing.T) {
	// Go's default JSON decoder would accept these malformed design inputs.
	for _, data := range []string{
		`{"id":"r","part":"r.json","Position_mm":[0,0,0]}`,
		`{"id":"r","part":"r.json","position_mm":[0,0,0,0]}`,
		`{"id":"r","part":"r.json","position_mm":[0,null,0]}`,
		`{"id":"r","part":"r.json","spin":null}`,
		`{"id":"r"}`,
	} {
		if err := decodeObject([]byte(data), &instanceSpec{}); err == nil {
			t.Errorf("accepted malformed instance %s", data)
		}
	}
}
