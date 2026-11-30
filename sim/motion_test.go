package main

import (
	"encoding/json"
	"slices"
	"testing"
)

func TestIndependentMotion(t *testing.T) {
	var nodes []modelNode
	err := json.Unmarshal([]byte(`[
		{"id":"c","spin":{"speed_rad_s":4}},
		{"id":"fixed"},
		{"id":"a","spin":{"speed_rad_s":-0.5}},
		{"id":"b","spin":{"speed_rad_s":3}}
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
		want := []state{{"c", elapsed, 4 * elapsed}, {"a", elapsed, -0.5 * elapsed}, {"b", elapsed, 3 * elapsed}}
		if err != nil || !slices.Equal(got, want) {
			t.Fatalf("at %g s got %+v, %v; want %+v", elapsed, got, err, want)
		}
	}
}
