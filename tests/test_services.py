import os
import subprocess
import tempfile
import unittest
from pathlib import Path


class ServiceStatusTest(unittest.TestCase):
    def test_intentionally_stopped_service_is_a_successful_status_query(self):
        self.check_status("code STOPPED Not started", 3, 0)

    def test_failed_service_remains_a_failed_status_query(self):
        self.check_status("code FATAL Exited too quickly", 3, 3)

    def check_status(self, output: str, supervisor_result: int, expected: int):
        with tempfile.TemporaryDirectory() as directory:
            executable = Path(directory) / "supervisorctl"
            executable.write_text(f"#!/bin/sh\nprintf '%s\\n' '{output}'\nexit {supervisor_result}\n")
            executable.chmod(0o755)
            environment = dict(os.environ, PATH=directory + ":" + os.environ["PATH"])
            script = Path(__file__).resolve().parents[1] / "scripts/workbench.sh"
            result = subprocess.run(
                ["bash", str(script), "service", "status"],
                env=environment, capture_output=True, text=True, check=False,
            )
            self.assertEqual(result.returncode, expected, result.stdout + result.stderr)
            self.assertIn(output, result.stdout)
