package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/binary"
	"fmt"
	"math"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
)

func renderMesh(script, id string, parameters map[string]float64, staging string) (string, error) {
	export := filepath.Join(staging, "export.stl")
	args := []string{"--hardwarnings", "--export-format", "binstl", "-o", export}
	for key, value := range parameters {
		args = append(args, "-D", key+"="+strconv.FormatFloat(value, 'g', -1, 64))
	}
	log, err := exec.Command("openscad", append(args, script)...).CombinedOutput()
	if err != nil {
		return "", fmt.Errorf("OpenSCAD export of %s: %w\n%s", script, err, log)
	}
	if bytes.Contains(log, []byte("ERROR:")) || bytes.Contains(log, []byte("WARNING:")) {
		return "", fmt.Errorf("OpenSCAD export of %s: %s", script, log)
	}
	defer os.Remove(export)
	data, err := os.ReadFile(export)
	if err != nil {
		return "", err
	}
	if len(data) < 84 {
		return "", fmt.Errorf("%s: truncated STL header", script)
	}
	count := int64(binary.LittleEndian.Uint32(data[80:84]))
	if count == 0 || int64(len(data)) != 84+count*50 {
		return "", fmt.Errorf("%s: expected a nonempty binary STL", script)
	}
	// Scale the nine vertex coordinates, leaving facet normals and attribute bytes intact.
	for facet := 84; facet < len(data); facet += 50 {
		for i := facet + 12; i < facet+48; i += 4 {
			mm := math.Float32frombits(binary.LittleEndian.Uint32(data[i:]))
			binary.LittleEndian.PutUint32(data[i:], math.Float32bits(float32(float64(mm)/1000)))
		}
	}
	digest := sha256.Sum256(data)
	path := fmt.Sprintf("meshes/%s-%x.stl", id, digest[:6])
	return path, os.WriteFile(filepath.Join(staging, path), data, 0644)
}
