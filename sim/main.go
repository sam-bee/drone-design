package main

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

const socket = "/run/simulator/state.sock"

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

	sim, err := newSimulation(model.Nodes)
	if err != nil {
		return err
	}
	defer sim.close()
	started := time.Now()
	previous := started
	var current atomic.Value
	sample := func(now time.Time) error {
		states, err := sim.step(now.Sub(previous).Seconds(), now.Sub(started).Seconds())
		if err == nil {
			current.Store(states)
			previous = now
		}
		return err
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
		states := current.Load().([]state)
		var response any = states
		if len(states) == 1 {
			response = states[0] // Preserve the original single-part response.
		}
		if err := json.NewEncoder(w).Encode(response); err != nil {
			log.Print(err)
		}
	})
	log.Printf("CUDA simulator ready at %s", socket)
	server := &http.Server{Handler: handler}
	defer server.Close()
	if len(sim.nodes) == 0 {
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
