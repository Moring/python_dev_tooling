import sys
import tempfile
import tomllib
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from project import create, project_path


class ProjectsTest(unittest.TestCase):
    def test_generated_project_has_valid_metadata_and_isolated_layout(self):
        template = Path(__file__).resolve().parents[1] / "templates" / "python"
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            project = create("demo-api", root, template)
            metadata = tomllib.loads((project / "pyproject.toml").read_text())
            self.assertEqual(metadata["project"]["name"], "demo-api")
            self.assertEqual(metadata["tool"]["hatch"]["build"]["targets"]["wheel"]["packages"], ["src/demo_api"])
            self.assertTrue((project / "src/demo_api/__init__.py").is_file())
            self.assertIn("from demo_api import hello", (project / "tests/test_hello.py").read_text())
            self.assertTrue((project / ".pre-commit-config.yaml").is_file())
            with self.assertRaises(ValueError):
                create("demo-api", root, template)

    def test_names_cannot_escape_project_root(self):
        for name in ("../outside", "/tmp/other", "", "two words", "a/b", "a;id"):
            with self.subTest(name=name), self.assertRaises(ValueError):
                project_path(name, Path("/workspace/projects"))

    def test_symlink_destination_is_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "linked").symlink_to("/tmp", target_is_directory=True)
            with self.assertRaises(ValueError):
                project_path("linked", root)
