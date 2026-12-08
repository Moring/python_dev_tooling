import json
import os
import unittest
import urllib.error
import urllib.request

import websocket


class ServicesTest(unittest.TestCase):
    def test_caddy_proxies_each_browser_service(self):
        for port, path, expected in (
            (8080, "/", b"ttyd"),
            (8081, "/healthz", b"status"),
        ):
            with self.subTest(port=port):
                with urllib.request.urlopen(f"http://127.0.0.1:{port}{path}", timeout=15) as response:
                    self.assertEqual(response.status, 200)
                    self.assertIn(expected, response.read())

    def test_proxy_rejects_external_hostnames(self):
        request = urllib.request.Request("http://127.0.0.1:8080/", headers={"Host": "external.example"})
        with self.assertRaises(urllib.error.HTTPError) as caught:
            urllib.request.urlopen(request, timeout=5)
        self.assertEqual(caught.exception.code, 403)
        caught.exception.close()

    def test_terminal_websocket_shows_tasks_and_accepts_commands(self):
        os.environ["NO_PROXY"] = "127.0.0.1,localhost"
        connection = websocket.create_connection(
            "ws://127.0.0.1:8080/ws", origin="http://127.0.0.1:8080",
            subprotocols=["tty"], timeout=15,
        )
        try:
            connection.send(json.dumps({"AuthToken": "", "columns": 120, "rows": 40}))
            output = b""
            for _ in range(60):
                frame = connection.recv()
                output += frame.encode() if isinstance(frame, str) else frame
                if b"task nvim opens the editor" in output:
                    break
            self.assertIn(b"Available tasks", output)
            self.assertIn(b"project:new", output)
            self.assertIn(b"task nvim opens the editor", output)
            connection.send_binary(b"0task --list && printf 'BROWSER_%s\\n' READY\r")
            output = b""
            for _ in range(60):
                frame = connection.recv()
                output += frame.encode() if isinstance(frame, str) else frame
                if b"BROWSER_READY" in output:
                    break
            self.assertIn(b"Available tasks", output)
            self.assertIn(b"BROWSER_READY", output)
        finally:
            connection.close()
