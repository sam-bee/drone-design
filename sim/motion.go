package main

/*
#cgo LDFLAGS: -L/app -lmotion -Wl,-rpath,/app
#include "motion.h"
*/
import "C"

import (
	"fmt"
	"slices"
	"unsafe"
)

type modelNode struct {
	ID   string `json:"id"`
	Spin *struct {
		Speed *float64 `json:"speed_rad_s"`
	} `json:"spin"`
}

type state struct {
	ID    string  `json:"id"`
	Time  float64 `json:"time_s"`
	Angle float64 `json:"angle_rad"`
}

type simulation struct {
	nodes   []modelNode
	motions []C.Motion
}

func newSimulation(nodes []modelNode) (simulation, error) {
	moving := slices.DeleteFunc(nodes, func(n modelNode) bool { return n.Spin == nil })
	for _, n := range moving {
		if n.ID == "" || n.Spin.Speed == nil {
			return simulation{}, fmt.Errorf("rotating component requires id and speed_rad_s")
		}
	}

	var device *C.Motion
	if msg := C.allocate_motion(&device, C.size_t(len(moving))); msg != nil {
		return simulation{}, fmt.Errorf("allocate CUDA motion: %s", C.GoString(msg))
	}
	motions := unsafe.Slice(device, len(moving))
	for i, n := range moving {
		motions[i] = C.Motion{speed: C.double(*n.Spin.Speed)}
	}
	return simulation{moving, motions}, nil
}

func (s simulation) close() {
	C.free_motion(unsafe.SliceData(s.motions))
}

func (s simulation) step(dt, elapsed float64) ([]state, error) {
	if msg := C.step(unsafe.SliceData(s.motions), C.size_t(len(s.motions)), C.double(dt)); msg != nil {
		return nil, fmt.Errorf("CUDA motion step failed: %s", C.GoString(msg))
	}
	var states []state
	for i, n := range s.nodes {
		states = append(states, state{n.ID, elapsed, float64(s.motions[i].angle)})
	}
	return states, nil
}
