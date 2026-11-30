package main

import (
	"encoding/json"
	"slices"
	"testing"
)

func TestIndependentMotion(t *testing.T) {
	var nodes []modelNode
	err := json.Unmarshal([]byte(`[
		{"id":"left","spin":{"speed_rad_s":-2}},
		{"id":"shaft"},
		{"id":"right","spin":{"speed_rad_s":1}}
	]`), &nodes)
	if err != nil {
		t.Fatal(err)
	}
	sim, err := newSimulation(nodes)
	if err != nil {
		t.Fatal(err)
	}
	defer sim.close()
	for _, elapsed := range []float64{0.5, 1} {
		got, err := sim.step(0.5, elapsed)
		want := []state{{"left", elapsed, -2 * elapsed}, {"right", elapsed, elapsed}}
		if err != nil || !slices.Equal(got, want) {
			t.Fatalf("at %g s got %+v, %v; want %+v", elapsed, got, err, want)
		}
	}
}
