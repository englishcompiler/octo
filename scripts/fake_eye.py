#!/usr/bin/env python3
"""A scripted eye, for checking how the tentacles click by sight without a model.

It speaks the chat-completions protocol octo's `tentacle_see` slot expects and answers each
request with the next line of a script: a JSON list of plain replies, such as the place of a
control and then the verdict on a close-up of it.

    ["{\"x\": 155, \"y\": 324}", "yes"]

It never looks at the picture it is sent. `scripts/desk_check.sh` uses it with the `keypad`
scene of `scripts/fake_desk.py`.

    fake_eye.py PORT SCRIPT.json
"""
import json
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

port, script_path = int(sys.argv[1]), sys.argv[2]
with open(script_path) as f:
    REPLIES = json.load(f)
asked = [0]


class Eye(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def send(self, obj):
        body = json.dumps(obj).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        self.send({"object": "list", "data": [{"id": "seer", "context_length": 8192}]})

    def do_POST(self):
        self.rfile.read(int(self.headers.get("Content-Length") or 0))
        text = REPLIES[asked[0]] if asked[0] < len(REPLIES) else "the script has no more replies"
        asked[0] += 1
        self.send({"id": "x", "object": "chat.completion", "model": "seer",
                   "choices": [{"index": 0, "message": {"role": "assistant", "content": text}, "finish_reason": "stop"}],
                   "usage": {"prompt_tokens": 1, "completion_tokens": 1}})


HTTPServer(("127.0.0.1", port), Eye).serve_forever()
