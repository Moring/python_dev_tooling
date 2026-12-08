"""Exercise the real debugpy adapter, including a breakpoint and local variables."""

import json
import queue
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from pathlib import Path


class DebuggerTest(unittest.TestCase):
    def test_breakpoint_stops_and_exposes_local_value(self):
        with tempfile.TemporaryDirectory() as directory:
            program = Path(directory) / "debug_me.py"
            program.write_text("value = 41\nvalue += 1\nprint(value)\n")
            process = subprocess.Popen(
                [sys.executable, "-m", "debugpy.adapter"],
                stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
            )
            messages = queue.Queue()

            def read_messages():
                while True:
                    headers = {}
                    while True:
                        line = process.stdout.readline()
                        if not line:
                            return
                        if line == b"\r\n":
                            break
                        key, value = line.decode().split(":", 1)
                        headers[key.lower()] = value.strip()
                    messages.put(json.loads(process.stdout.read(int(headers["content-length"]))))

            reader = threading.Thread(target=read_messages, daemon=True)
            reader.start()
            sequence = 0

            def send(command, arguments=None):
                nonlocal sequence
                sequence += 1
                message = json.dumps({"seq": sequence, "type": "request", "command": command, "arguments": arguments or {}}).encode()
                process.stdin.write(f"Content-Length: {len(message)}\r\n\r\n".encode() + message)
                process.stdin.flush()
                return sequence

            def wait_for(predicate):
                deadline = time.monotonic() + 30
                while time.monotonic() < deadline:
                    message = messages.get(timeout=max(0.1, deadline - time.monotonic()))
                    if message.get("type") == "response" and not message.get("success"):
                        self.fail(str(message))
                    if predicate(message):
                        return message
                self.fail("Debug adapter timed out")

            def response(sequence_number):
                return wait_for(lambda m: m.get("request_seq") == sequence_number)

            try:
                response(send("initialize", {"adapterID": "python", "pathFormat": "path", "linesStartAt1": True, "columnsStartAt1": True}))
                send("launch", {"name": "test", "type": "python", "request": "launch", "program": str(program), "python": sys.executable, "console": "internalConsole"})
                wait_for(lambda m: m.get("event") == "initialized")
                breakpoint = response(send("setBreakpoints", {"source": {"path": str(program)}, "breakpoints": [{"line": 2}]}))
                self.assertTrue(breakpoint["body"]["breakpoints"][0]["verified"])
                send("configurationDone")
                stopped = wait_for(lambda m: m.get("event") == "stopped")
                self.assertEqual(stopped["body"]["reason"], "breakpoint")
                stack = response(send("stackTrace", {"threadId": stopped["body"]["threadId"]}))
                frame = stack["body"]["stackFrames"][0]
                self.assertEqual(frame["line"], 2)
                value = response(send("evaluate", {"expression": "value", "frameId": frame["id"], "context": "watch"}))
                self.assertEqual(value["body"]["result"], "41")
                response(send("disconnect", {"terminateDebuggee": True}))
            finally:
                process.stdin.close()
                process.terminate()
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)
                reader.join(timeout=5)
                process.stdout.close()
