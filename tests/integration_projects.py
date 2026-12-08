import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from project import create


class ProjectWorkflowTest(unittest.TestCase):
    def test_scaffold_syncs_and_passes_its_own_quality_checks(self):
        template = Path(__file__).resolve().parents[1] / "templates" / "python"
        with tempfile.TemporaryDirectory(dir="/workspace/projects") as directory:
            project = create("acceptance-demo", Path(directory), template)
            commands = [
                ["uv", "sync"],
                ["uv", "sync", "--locked"],
                ["uv", "run", "--no-sync", "ruff", "check", "."],
                ["uv", "run", "--no-sync", "ruff", "format", "--check", "."],
                ["uv", "run", "--no-sync", "mypy", "src"],
                ["uv", "run", "--no-sync", "pytest"],
                ["uv", "build"],
            ]
            for command in commands:
                with self.subTest(command=command):
                    result = subprocess.run(command, cwd=project, text=True, capture_output=True, timeout=180)
                    self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertTrue((project / "uv.lock").is_file())
            self.assertTrue((project / ".venv/bin/python").is_file())
            self.assertTrue(list((project / "dist").glob("*.whl")))
