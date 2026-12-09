"""Install official release assets for the image's native architecture."""

import gzip
import hashlib
import json
import platform
import shutil
import sys
import tarfile
import tempfile
import urllib.request
import zipfile
from pathlib import Path


def install(repo: str, version: str) -> None:
    machine = platform.machine()
    arch = {"x86_64": "amd64", "aarch64": "arm64"}.get(machine)
    if arch is None:
        raise SystemExit(f"Unsupported architecture: {machine}; use amd64 or arm64")
    endpoint = "latest" if version == "latest" else f"tags/{version}"
    request = urllib.request.Request(
        f"https://api.github.com/repos/{repo}/releases/{endpoint}",
        headers={"User-Agent": "python-workbench", "Accept": "application/vnd.github+json"},
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        release = json.load(response)
    tag = release["tag_name"]
    names = {
        "neovim/neovim": f"nvim-linux-{'x86_64' if arch == 'amd64' else 'arm64'}.tar.gz",
        "coder/code-server": f"code-server-{tag.removeprefix('v')}-linux-{arch}.tar.gz",
        "go-task/task": f"task_linux_{arch}.tar.gz",
        "tree-sitter/tree-sitter": f"tree-sitter-linux-{'x64' if arch == 'amd64' else 'arm64'}.gz",
        "tsl0922/ttyd": f"ttyd.{'x86_64' if arch == 'amd64' else 'aarch64'}",
        "derailed/k9s": f"k9s_Linux_{arch}.tar.gz",
        "jesseduffield/lazydocker": f"lazydocker_{tag.removeprefix('v')}_Linux_{'x86_64' if arch == 'amd64' else 'arm64'}.tar.gz",
        "jesseduffield/lazygit": f"lazygit_{tag.removeprefix('v')}_linux_{'x86_64' if arch == 'amd64' else 'arm64'}.tar.gz",
        "sxyazi/yazi": f"yazi-{'x86_64' if arch == 'amd64' else 'aarch64'}-unknown-linux-musl.zip",
    }
    asset = next((a for a in release["assets"] if a["name"] == names[repo]), None)
    if not asset:
        raise SystemExit(f"Missing asset {names[repo]} in {repo}@{tag}")
    with tempfile.TemporaryDirectory() as temp:
        archive = Path(temp) / asset["name"]
        with urllib.request.urlopen(asset["browser_download_url"], timeout=120) as source:
            with archive.open("wb") as target:
                shutil.copyfileobj(source, target)
        with archive.open("rb") as source:
            digest = hashlib.file_digest(source, "sha256").hexdigest()
        expected = asset.get("digest")
        if expected and expected != f"sha256:{digest}":
            raise SystemExit(f"Checksum mismatch for {asset['name']}")
        if repo == "tsl0922/ttyd":
            binary = Path("/usr/local/bin/ttyd")
            shutil.copy2(archive, binary)
            binary.chmod(0o755)
        elif repo == "tree-sitter/tree-sitter":
            binary = Path("/usr/local/bin/tree-sitter")
            with gzip.open(archive, "rb") as source, binary.open("wb") as target:
                shutil.copyfileobj(source, target)
            binary.chmod(0o755)
        else:
            unpacked = Path(temp) / "unpacked"
            unpacked.mkdir()
            if archive.suffix == ".zip":
                with zipfile.ZipFile(archive) as bundle:
                    for member in bundle.namelist():
                        if not (unpacked / member).resolve().is_relative_to(unpacked.resolve()):
                            raise SystemExit("Unsafe release archive path")
                    bundle.extractall(unpacked)
            else:
                with tarfile.open(archive) as tar:
                    tar.extractall(unpacked, filter="data")
            binaries = {
                "go-task/task": ["task"], "derailed/k9s": ["k9s"],
                "jesseduffield/lazydocker": ["lazydocker"],
                "jesseduffield/lazygit": ["lazygit"], "sxyazi/yazi": ["yazi", "ya"],
            }
            if repo in binaries:
                for name in binaries[repo]:
                    source = next(p for p in unpacked.rglob(name) if p.is_file())
                    target = Path("/usr/local/bin") / name
                    shutil.copy2(source, target)
                    target.chmod(0o755)
            else:
                folder = next(p for p in unpacked.iterdir() if p.is_dir())
                destination = Path("/opt") / ("neovim" if repo == "neovim/neovim" else "code-server")
                shutil.move(str(folder), destination)
                binary = "nvim" if repo == "neovim/neovim" else "code-server"
                Path(f"/usr/local/bin/{binary}").symlink_to(destination / "bin" / binary)
        manifest = Path("/opt/workbench/releases.jsonl")
        manifest.parent.mkdir(parents=True, exist_ok=True)
        with manifest.open("a") as target:
            target.write(json.dumps({"repo": repo, "tag": tag, "asset": asset["name"], "sha256": digest}) + "\n")
    print(f"Installed {repo}@{tag}")


if __name__ == "__main__":
    install(*sys.argv[1:])
