"""Create isolated src-layout Python projects."""

import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path


def project_path(name: str, root: Path) -> Path:
    if not re.fullmatch(r"[a-z][a-z0-9_-]*", name):
        raise ValueError("Use a lowercase project name, e.g. payments-api")
    destination = root / name
    if destination.is_symlink():
        raise ValueError("Project directories must not be symlinks")
    return destination


def create(name: str, root: Path, template: Path) -> Path:
    destination = project_path(name, root)
    if destination.exists():
        raise ValueError(f"Already exists: {destination}")
    package = name.replace("-", "_")
    python_version = f"{sys.version_info.major}.{sys.version_info.minor}"
    shutil.copytree(template, destination)
    (destination / "src" / "package_name").rename(destination / "src" / package)
    for path in destination.rglob("*"):
        if path.is_file():
            content = path.read_text()
            path.write_text(content.replace("__PROJECT__", name).replace("__PACKAGE__", package).replace("__PYTHON__", python_version))
    return destination


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("name")
    args = parser.parse_args()
    root = Path("/workspace/projects")
    destination = project_path(args.name, root)
    create(args.name, root, Path("/opt/workbench/templates/python"))
    subprocess.run(["uv", "sync"], cwd=destination, check=True)
    print(f"Ready: {destination}; task nvim PROJECT={args.name}")


if __name__ == "__main__":
    try:
        main()
    except ValueError as error:
        sys.exit(str(error))
