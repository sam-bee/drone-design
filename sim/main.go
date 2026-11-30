package main

/*
#cgo LDFLAGS: -L/app -lrotor -Wl,-rpath,/app
const char* step(double speed_rad_s, double dt_s, double* angle_rad);
*/
import "C"

import (
	"encoding/json"
	"fmt"
	"log"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"sync/atomic"
	"time"
)

const socket = "/run/rotor/state.sock"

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

func run() error {
	data, err := os.ReadFile("/compiled/model.json")
	if err != nil {
		return err
	}
	var model struct {
		Nodes []modelNode `json:"nodes"`
	}
	if err := json.Unmarshal(data, &model); err != nil {
		return err
	}
	if model.Nodes == nil {
		return fmt.Errorf("model is missing its nodes array")
	}

	var spinning *modelNode
	var speed float64
	for i := range model.Nodes {
		node := &model.Nodes[i]
		if node.Spin == nil {
			continue
		}
		if spinning != nil {
			return fmt.Errorf("the simulator supports one rotating component per design")
		}
		if node.ID == "" || node.Spin.Speed == nil {
			return fmt.Errorf("rotating component requires id and speed_rad_s")
		}
		spinning, speed = node, *node.Spin.Speed
	}

	started := time.Now()
	previous := started
	var current atomic.Pointer[state]
	sample := func(now time.Time) error {
		var angle C.double
		if msg := C.step(C.double(speed), C.double(now.Sub(previous).Seconds()), &angle); msg != nil {
			return fmt.Errorf("CUDA rotor step failed: %s", C.GoString(msg))
		}
		previous = now
		if spinning != nil {
			current.Store(&state{spinning.ID, now.Sub(started).Seconds(), float64(angle)})
		}
		return nil
	}
	if err := sample(started); err != nil {
		return err
	}
	if err := os.MkdirAll(filepath.Dir(socket), 0755); err != nil {
		return err
	}
	if info, err := os.Lstat(socket); err == nil && info.Mode()&os.ModeSocket != 0 {
		if err := os.Remove(socket); err != nil {
			return err
		}
	}
	listener, err := net.Listen("unix", socket)
	if err != nil {
		return err
	}
	defer listener.Close()
	if err := os.Chmod(socket, 0666); err != nil {
		return err
	}
	handler := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodGet || r.URL.RequestURI() != "/state" {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Cache-Control", "no-store")
		if err := json.NewEncoder(w).Encode(current.Load()); err != nil {
			log.Print(err)
		}
	})
	log.Printf("CUDA simulator ready at %s", socket)
	server := &http.Server{Handler: handler}
	defer server.Close()
	if spinning == nil {
		return server.Serve(listener)
	}
	stopped := make(chan error, 1)
	go func() { stopped <- server.Serve(listener) }()
	ticker := time.NewTicker(time.Second / 30)
	defer ticker.Stop()
	for {
		select {
		case <-ticker.C:
			if err := sample(time.Now()); err != nil {
				return err
			}
		case err := <-stopped:
			return err
		}
	}
}

func main() {
	if err := run(); err != nil {
		log.Fatal(err)
	}
}
