import ctypes
import json
import time
from http.server import BaseHTTPRequestHandler
from pathlib import Path
from socketserver import UnixStreamServer


STATE_SOCKET = Path("/run/rotor/state.sock")


class StateHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/state":
            self.send_error(404)
            return
        body = json.dumps(self.server.state, allow_nan=False).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_request(self, code="-", size="-"):
        # Polling for every animation frame would flood the Compose logs.
        pass

    def address_string(self):
        return "local"


class Simulator(UnixStreamServer):
    def __init__(self, nodes):
        rotors = [node for node in nodes if node.get("spin") is not None]
        if len(rotors) > 1:
            raise ValueError("The simulator supports one rotating component per design.")
        self.rotor = next(iter(rotors), None)
        self.speed = self.rotor["spin"]["speed_rad_s"] if self.rotor else 0.0
        self.step = ctypes.CDLL("/app/rotor.so").step
        self.step.argtypes = [ctypes.c_double, ctypes.c_double, ctypes.POINTER(ctypes.c_double)]
        self.step.restype = ctypes.c_char_p
        self.angle = ctypes.c_double()
        self.state = None
        self.started = self.previous = time.monotonic()
        self.sample(self.started)  # Exercise the kernel before opening the socket.
        STATE_SOCKET.parent.mkdir(parents=True, exist_ok=True)
        if STATE_SOCKET.is_socket():
            STATE_SOCKET.unlink()  # A terminated container can leave its socket behind.
        super().__init__(str(STATE_SOCKET), StateHandler)
        STATE_SOCKET.chmod(0o666)  # The web container connects as its own user.

    def sample(self, now):
        error = self.step(self.speed, now - self.previous, ctypes.byref(self.angle))
        if error:
            raise RuntimeError(f"CUDA rotor step failed: {error.decode()}")
        self.previous = now
        if self.rotor:
            self.state = {
                "id": self.rotor["id"],
                "time_s": now - self.started,
                "angle_rad": self.angle.value,
            }

    def service_actions(self):
        if self.rotor:
            self.sample(time.monotonic())


if __name__ == "__main__":
    model = json.loads(Path("/compiled/model.json").read_text())
    with Simulator(model["nodes"]) as server:
        print(f"CUDA simulator ready at {STATE_SOCKET}", flush=True)
        try:
            server.serve_forever(poll_interval=1 / 30)
        finally:
            STATE_SOCKET.unlink(missing_ok=True)
