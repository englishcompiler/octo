#!/usr/bin/env python3
"""A scripted brain, for checking the body's rules without a model.

It speaks the chat-completions protocol octo's brain slot expects, and answers each request
with the next tool call from a script. The script is JSON, in one of two shapes.

A list is one task's steps, taken in order:

    [{"tool": "tentacle_act", "args": {"action": "open \"Browser\""}},
     {"tool": "answer", "args": {"text": "done"}}]

An object holds several tasks, for a chat. The steps used are those of the task whose `when`
words are in the latest request that names any of them:

    {"tasks": [{"when": "list the files", "steps": [{"tool": "answer", "args": {"text": "listed"}}]}]}

Everything a limb answered is written to a log, one line of plain text per result (a line
break inside a result is shown as " / "), so a check can read what the brain was told.
`scripts/desk_check.sh` and `scripts/ear_check.sh` use it.

    fake_brain.py PORT SCRIPT.json LOG.txt        FAKE_BRAIN_DELAY=1.5 makes every answer slow
"""
import json
import os
import sys
import time
from http.server import BaseHTTPRequestHandler, HTTPServer

port, script_path, log_path = int(sys.argv[1]), sys.argv[2], sys.argv[3]
with open(script_path) as f:
    SCRIPT = json.load(f)
DELAY = float(os.environ.get("FAKE_BRAIN_DELAY", "0"))


def steps_for(msgs):
    """The steps to follow, and how many of them this conversation has already taken."""
    calls = lambda part: sum(len(m.get("tool_calls") or []) for m in part if m.get("role") == "assistant")
    if isinstance(SCRIPT, list):
        return SCRIPT, calls(msgs)
    for i in range(len(msgs) - 1, -1, -1):
        if msgs[i].get("role") != "user":
            continue
        said = str(msgs[i].get("content") or "").lower()
        for task in SCRIPT.get("tasks", []):
            if task["when"].lower() in said:
                return task["steps"], calls(msgs[i + 1:])
    return [], 0


class Brain(BaseHTTPRequestHandler):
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
        self.send({"object": "list", "data": [{"id": "scripted", "context_length": 32000}]})

    def do_POST(self):
        size = int(self.headers.get("Content-Length") or 0)
        req = json.loads(self.rfile.read(size) or b"{}")
        msgs = req.get("messages", [])
        steps, made = steps_for(msgs)
        if DELAY:
            time.sleep(DELAY)
        results = [m.get("content", "") for m in msgs if m.get("role") == "tool"]
        with open(log_path, "w") as f:
            for r in results:
                # One result per line, as plain text: a line break inside a result is shown as " / ".
                f.write(" / ".join(str(r).splitlines()) + "\n")
        step = steps[made] if made < len(steps) else {"tool": "answer", "args": {"text": "the script has no more steps"}}
        call = {"id": "call_%d" % made, "type": "function",
                "function": {"name": step["tool"], "arguments": json.dumps(step.get("args", {}))}}
        msg = {"role": "assistant", "content": None, "tool_calls": [call]}
        self.send({"id": "x", "object": "chat.completion", "model": "scripted",
                   "choices": [{"index": 0, "message": msg, "finish_reason": "tool_calls"}],
                   "usage": {"prompt_tokens": 1, "completion_tokens": 1}})


HTTPServer(("127.0.0.1", port), Brain).serve_forever()
