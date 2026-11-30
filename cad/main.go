package main

import (
	"encoding/json"
	"flag"
	"fmt"
	"math"
	"os"
	"path/filepath"
	"strings"
)

type spinState struct {
	Axis  vec     `json:"axis"`
	Pivot vec     `json:"pivot_m"`
	Speed float64 `json:"speed_rad_s"`
}

type node struct {
	ID       string     `json:"id"`
	Name     string     `json:"name"`
	Mesh     string     `json:"mesh"`
	Position vec        `json:"position_m"`
	Rotation vec        `json:"rotation_deg"`
	Spin     *spinState `json:"spin,omitempty"`
}

type scene struct {
	Name  string `json:"name"`
	Nodes []node `json:"nodes"`
}

type placement struct {
	part               part
	position, rotation vec
}

func place(p part, spec instanceSpec, placed map[string]placement) (placement, error) {
	result := placement{part: p}
	if spec.Rotation != nil {
		result.rotation = *spec.Rotation
	}
	if spec.Attach == nil {
		if spec.Position != nil {
			result.position = *spec.Position
		}
		return result, nil
	}
	if spec.Position != nil {
		return result, fmt.Errorf("choose either attach or position_mm")
	}
	var attach attachment
	if err := decodeObject(spec.Attach, &attach); err != nil {
		return result, fmt.Errorf("attach: %w", err)
	}
	parent, ok := placed[attach.Parent]
	if !ok {
		return result, fmt.Errorf("attach.parent %q must refer to an earlier instance", attach.Parent)
	}
	if spec.Rotation == nil {
		result.rotation = parent.rotation
	}
	target, err := parent.part.anchor(attach.Anchor)
	if err != nil {
		return result, err
	}
	own, err := p.anchor(attach.OwnAnchor)
	if err != nil {
		return result, err
	}
	target[2] += attach.Gap
	target = target.rotated(parent.rotation)
	own = own.rotated(result.rotation)
	for i := range result.position {
		result.position[i] = parent.position[i] + target[i] - own[i]
	}
	return result, nil
}

func instances(data []byte, source string) (string, []instanceSpec, error) {
	var header struct{ Type, Name, ID string }
	if err := json.Unmarshal(data, &header); err != nil {
		return "", nil, err
	}
	if strings.TrimSpace(header.Name) == "" {
		return "", nil, fmt.Errorf("expected a nonempty design name")
	}
	switch header.Type {
	case "part":
		return header.Name, []instanceSpec{{ID: header.ID, Part: source}}, nil
	case "assembly":
		var a assemblySpec
		if err := decodeObject(data, &a); err != nil {
			return "", nil, err
		}
		if len(a.Instances) == 0 {
			return "", nil, fmt.Errorf("assembly needs at least one instance")
		}
		specs := make([]instanceSpec, len(a.Instances))
		for i, raw := range a.Instances {
			if err := decodeObject(raw, &specs[i]); err != nil {
				return "", nil, fmt.Errorf("instances[%d]: %w", i, err)
			}
		}
		return a.Name, specs, nil
	default:
		return "", nil, fmt.Errorf("type must be part or assembly")
	}
}

func buildScene(source, staging string) (scene, error) {
	data, err := os.ReadFile(source)
	if err != nil {
		return scene{}, err
	}
	name, specs, err := instances(data, source)
	if err != nil {
		return scene{}, err
	}
	model := scene{Name: name}
	parts := make(map[string]part)
	placed := make(map[string]placement)
	spinning := ""
	for _, spec := range specs {
		if !identifier.MatchString(spec.ID) || strings.TrimSpace(spec.Part) == "" {
			return scene{}, fmt.Errorf("invalid instance id or part path: %q", spec.ID)
		}
		if _, ok := placed[spec.ID]; ok {
			return scene{}, fmt.Errorf("duplicate instance id %q", spec.ID)
		}
		path, err := filepath.EvalSymlinks(relativeTo(source, spec.Part))
		if err != nil {
			return scene{}, err
		}
		p, ok := parts[path]
		if !ok {
			var contents []byte
			if path == source {
				contents = data
			}
			p, err = loadPart(path, staging, contents)
			if err != nil {
				return scene{}, fmt.Errorf("%s: %w", path, err)
			}
			parts[path] = p
		}
		pose, err := place(p, spec, placed)
		if err != nil {
			return scene{}, fmt.Errorf("%s: %w", spec.ID, err)
		}
		n := node{ID: spec.ID, Name: p.name, Mesh: p.mesh, Position: pose.position.metres(), Rotation: pose.rotation}
		if spec.Name != nil {
			if strings.TrimSpace(*spec.Name) == "" {
				return scene{}, fmt.Errorf("%s: expected a nonempty name", spec.ID)
			}
			n.Name = *spec.Name
		}
		if spec.Spin != nil {
			if spinning != "" {
				return scene{}, fmt.Errorf("remove spin from either %q or %q", spinning, spec.ID)
			}
			var spin spinSpec
			if err := decodeObject(spec.Spin, &spin); err != nil {
				return scene{}, fmt.Errorf("spin: %w", err)
			}
			length := math.Hypot(math.Hypot(spin.Axis[0], spin.Axis[1]), spin.Axis[2])
			if math.IsInf(length, 0) || math.Abs(length-1) > 1e-6*math.Max(1, length) {
				return scene{}, fmt.Errorf("spin.axis: expected a unit vector")
			}
			n.Spin = &spinState{spin.Axis, spin.Pivot.metres(), spin.Speed}
			spinning = spec.ID
		}
		placed[spec.ID] = pose
		model.Nodes = append(model.Nodes, n)
	}
	return model, nil
}

func compileDesign(source, output string) error {
	source, err := filepath.Abs(source)
	if err != nil {
		return err
	}
	source, err = filepath.EvalSymlinks(source)
	if err != nil {
		return err
	}
	if err := os.MkdirAll(output, 0755); err != nil {
		return err
	}
	staging, err := os.MkdirTemp(output, ".design-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(staging)
	meshDir := filepath.Join(staging, "meshes")
	if err := os.Mkdir(meshDir, 0755); err != nil {
		return err
	}
	model, err := buildScene(source, staging)
	if err != nil {
		return fmt.Errorf("%s: %w", source, err)
	}
	data, err := json.MarshalIndent(model, "", "  ")
	if err != nil {
		return err
	}
	manifest := filepath.Join(staging, "model.json")
	if err := os.WriteFile(manifest, append(data, '\n'), 0644); err != nil {
		return err
	}
	if err := os.MkdirAll(filepath.Join(output, "meshes"), 0755); err != nil {
		return err
	}
	meshes, err := os.ReadDir(meshDir)
	if err != nil {
		return err
	}
	// Publish the manifest last. Readers of an older manifest can still finish loading its meshes.
	for _, mesh := range meshes {
		if err := os.Rename(filepath.Join(meshDir, mesh.Name()), filepath.Join(output, "meshes", mesh.Name())); err != nil {
			return err
		}
	}
	dest := filepath.Join(output, "model.json")
	if err := os.Rename(manifest, dest); err != nil {
		return err
	}
	fmt.Printf("Compiled %q: %d instance(s) -> %s\n", model.Name, len(model.Nodes), dest)
	return nil
}

func main() {
	flag.Usage = func() { fmt.Fprintln(flag.CommandLine.Output(), "Usage: compile-design [source [output]]") }
	flag.Parse()
	source, output := "formal/rotor-bench.json", "compiled"
	if flag.NArg() > 2 {
		flag.Usage()
		os.Exit(2)
	}
	if flag.NArg() >= 1 {
		source = flag.Arg(0)
	}
	if flag.NArg() == 2 {
		output = flag.Arg(1)
	}
	if err := compileDesign(source, output); err != nil {
		fmt.Fprintln(os.Stderr, "Design error:", err)
		os.Exit(1)
	}
}
