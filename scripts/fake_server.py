#!/usr/bin/env python3
"""A stand-in model server, for checking how octo wakes its body without a real model.

Like llama.cpp's server it answers its list of models at once, says "loading" at /health for
LOAD seconds, and only then answers chat requests (always with the one word "ok"). Its output
is a few "loading weights N%" lines, which octo shows while it waits. `scripts/boot_check.sh`
uses it.

    fake_server.py serve PORT LOAD_SECONDS
"""
import json, sys, time
from http.server import BaseHTTPRequestHandler, HTTPServer
port, load = int(sys.argv[2]), float(sys.argv[3])
t0 = time.time()
print("loading weights 0%", flush=True)
class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def send(self, code, obj):
        b = json.dumps(obj).encode(); self.send_response(code); self.send_header("Content-Type", "application/json"); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
    def do_GET(self):
        ready = time.time() - t0 >= load
        if self.path.endswith("/health"):
            if not ready: print("loading weights %d%%" % min(99, int(100 * (time.time() - t0) / load)), flush=True)
            return self.send(200 if ready else 503, {"status": "ok"} if ready else {"error": {"message": "Loading model"}})
        self.send(200, {"object": "list", "data": [{"id": "standin"}]})
    def do_POST(self):
        self.rfile.read(int(self.headers.get("Content-Length") or 0))
        self.send(200, {"choices": [{"message": {"role": "assistant", "content": "ok"}}], "usage": {"prompt_tokens": 1, "completion_tokens": 1}})
HTTPServer(("127.0.0.1", port), H).serve_forever()
