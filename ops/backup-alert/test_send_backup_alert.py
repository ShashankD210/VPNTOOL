#!/usr/bin/env python3
import http.server
import os
import subprocess
import threading
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("send-backup-alert.py")


class Receiver(http.server.BaseHTTPRequestHandler):
    received = []

    def do_POST(self):
        length = int(self.headers.get("Content-Length", "0"))
        self.__class__.received.append((self.path, self.rfile.read(length), self.headers.get("Content-Type")))
        self.send_response(204)
        self.end_headers()

    def log_message(self, *_args):
        pass


class AlertAdapterTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = http.server.HTTPServer(("127.0.0.1", 0), Receiver)
        cls.thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.thread.start()
        cls.url = f"http://127.0.0.1:{cls.server.server_port}/hook"

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()

    def run_adapter(self, url):
        env = os.environ.copy()
        env["BACKUP_ALERT_WEBHOOK_URL"] = url
        return subprocess.run(
            [os.environ.get("PYTHON", "python3"), str(SCRIPT), "vpn-backup.service"],
            env=env, capture_output=True, text=True, timeout=10,
        )

    def test_requires_https_endpoint(self):
        result = self.run_adapter(self.url)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("HTTPS webhook is not configured", result.stderr)

    def test_sends_minimal_event_over_https_only(self):
        # Replace urlopen in-process to exercise payload construction without
        # requiring external network access or a real webhook credential.
        import importlib.util
        import json
        from unittest.mock import patch

        spec = importlib.util.spec_from_file_location("backup_alert", SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)

        class Response:
            status = 204
            def __enter__(self): return self
            def __exit__(self, *_args): return False

        captured = {}
        def fake_urlopen(request, timeout):
            captured["url"] = request.full_url
            captured["body"] = json.loads(request.data)
            captured["timeout"] = timeout
            return Response()

        with patch.dict(os.environ, {"BACKUP_ALERT_WEBHOOK_URL": "https://alerts.example.invalid/hook"}):
            with patch.object(module.urllib.request, "urlopen", fake_urlopen):
                with patch("sys.argv", [str(SCRIPT), "vpn-backup.service"]):
                    self.assertEqual(module.main(), 0)
        self.assertEqual(captured["url"], "https://alerts.example.invalid/hook")
        self.assertEqual(captured["body"]["event"], "vpntool_backup_failed")
        self.assertEqual(captured["body"]["failed_unit"], "vpn-backup.service")
        self.assertNotIn("backup_path", captured["body"])
        self.assertEqual(captured["timeout"], 10.0)


if __name__ == "__main__":
    unittest.main()
