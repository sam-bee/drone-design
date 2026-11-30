// The design format uses millimetres throughout. Only the published scene uses metres.
package main

import (
	"encoding/json"
	"fmt"
	"math"
	"os"
	"path/filepath"
	"reflect"
	"regexp"
	"strings"
)

type vec [3]float64

func (v vec) metres() vec { return vec{v[0] / 1000, v[1] / 1000, v[2] / 1000} }

func (v vec) rotated(deg vec) vec {
	x, y, z := v[0], v[1], v[2]
	sx, cx := math.Sincos(deg[0] * math.Pi / 180)
	sy, cy := math.Sincos(deg[1] * math.Pi / 180)
	sz, cz := math.Sincos(deg[2] * math.Pi / 180)
	x, y = cz*x-sz*y, sz*x+cz*y
	x, z = cy*x+sy*z, -sy*x+cy*z
	y, z = cx*y-sx*z, sx*y+cx*z
	return vec{x, y, z}
}

func coordinates(data json.RawMessage, dimensions map[string]float64) (vec, error) {
	var coords []json.RawMessage
	if err := json.Unmarshal(data, &coords); err != nil || len(coords) != 3 {
		return vec{}, fmt.Errorf("expected three coordinates")
	}
	var v vec
	for i, raw := range coords {
		if dimensions != nil && raw[0] == '"' {
			var key string
			if err := json.Unmarshal(raw, &key); err != nil {
				return vec{}, err
			}
			value, ok := dimensions[key]
			if !ok {
				return vec{}, fmt.Errorf("unknown dimension %q", key)
			}
			v[i] = value
		} else if string(raw) == "null" || json.Unmarshal(raw, &v[i]) != nil {
			return vec{}, fmt.Errorf("coordinate %d must be a finite number", i)
		}
	}
	return v, nil
}

func (v *vec) UnmarshalJSON(data []byte) error {
	value, err := coordinates(data, nil)
	*v = value
	return err
}

// A field is required unless its JSON tag says omitempty. Reject null and misspelled
// fields explicitly; encoding/json otherwise silently accepts them in several cases.
func decodeObject(data []byte, dst any) error {
	var fields map[string]json.RawMessage
	if err := json.Unmarshal(data, &fields); err != nil {
		return err
	}
	if fields == nil {
		return fmt.Errorf("expected an object")
	}
	spec := reflect.TypeOf(dst).Elem()
	for field := range spec.Fields() {
		key, option, _ := strings.Cut(field.Tag.Get("json"), ",")
		raw, exists := fields[key]
		if !exists && option != "omitempty" {
			return fmt.Errorf("missing field %q", key)
		}
		if string(raw) == "null" {
			return fmt.Errorf("field %q cannot be null", key)
		}
		delete(fields, key)
	}
	for key := range fields {
		return fmt.Errorf("unknown field %q", key)
	}
	return json.Unmarshal(data, dst)
}

type partSpec struct {
	ID         string                     `json:"id"`
	Name       string                     `json:"name"`
	Type       string                     `json:"type"`
	CAD        string                     `json:"cad"`
	Parameters map[string]*float64        `json:"parameters_mm"`
	Anchors    map[string]json.RawMessage `json:"anchors_mm,omitempty"`
}

type assemblySpec struct {
	Type      string            `json:"type"`
	Name      string            `json:"name"`
	Instances []json.RawMessage `json:"instances"`
}

type instanceSpec struct {
	ID       string          `json:"id"`
	Part     string          `json:"part"`
	Name     *string         `json:"name,omitempty"`
	Position *vec            `json:"position_mm,omitempty"`
	Rotation *vec            `json:"rotation_deg,omitempty"`
	Attach   json.RawMessage `json:"attach,omitempty"`
	Spin     json.RawMessage `json:"spin,omitempty"`
}

type attachment struct {
	Parent    string  `json:"parent"`
	Anchor    string  `json:"anchor"`
	OwnAnchor string  `json:"own_anchor"`
	Gap       float64 `json:"gap_mm"`
}

type spinSpec struct {
	Axis  vec     `json:"axis"`
	Pivot vec     `json:"pivot_mm"`
	Speed float64 `json:"speed_rad_s"`
}

type part struct {
	id, name, mesh string
	anchors        map[string]vec
}

var identifier = regexp.MustCompile(`^[A-Za-z_][A-Za-z0-9_-]*$`)
var parameterName = regexp.MustCompile(`^[A-Za-z_][A-Za-z0-9_]*$`)

func relativeTo(source, reference string) string {
	if filepath.IsAbs(reference) {
		return reference
	}
	return filepath.Join(filepath.Dir(source), reference)
}

func loadPart(path, staging string, data []byte) (part, error) {
	if data == nil {
		var err error
		data, err = os.ReadFile(path)
		if err != nil {
			return part{}, err
		}
	}
	var spec partSpec
	if err := decodeObject(data, &spec); err != nil {
		return part{}, err
	}
	if spec.Type != "part" || !identifier.MatchString(spec.ID) || strings.TrimSpace(spec.Name) == "" || strings.TrimSpace(spec.CAD) == "" {
		return part{}, fmt.Errorf("expected a part with a valid id, name and CAD script")
	}
	parameters := make(map[string]float64, len(spec.Parameters))
	for key, value := range spec.Parameters {
		if !parameterName.MatchString(key) || value == nil {
			return part{}, fmt.Errorf("invalid OpenSCAD parameter %q", key)
		}
		parameters[key] = *value
	}
	anchors := make(map[string]vec, len(spec.Anchors))
	for key, raw := range spec.Anchors {
		v, err := coordinates(raw, parameters)
		if err != nil {
			return part{}, fmt.Errorf("anchor %q: %w", key, err)
		}
		anchors[key] = v
	}
	mesh, err := renderMesh(relativeTo(path, spec.CAD), spec.ID, parameters, staging)
	return part{spec.ID, spec.Name, mesh, anchors}, err
}

func (p part) anchor(key string) (vec, error) {
	v, ok := p.anchors[key]
	if strings.TrimSpace(key) == "" || !ok {
		return vec{}, fmt.Errorf("unknown anchor %q on part %q", key, p.id)
	}
	return v, nil
}
