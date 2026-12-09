"""Probe host-mounted projects and configuration across container recreation."""

import hashlib
import json
import sys
import uuid
from pathlib import Path

STATE = Path.home() / 'state'
PROJECTS = Path('/workspace/projects')
CONFIGS = [STATE / path for path in (
    'config/nvim/init.lua', 'config/bash/bashrc', 'tmux/tmux.conf',
    'code-server/User/settings.json',
)]


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write() -> None:
    name = '.workbench-persist-' + uuid.uuid4().hex
    project = PROJECTS / name
    project.mkdir()
    markers = [project / 'probe.py', STATE / 'config' / name, STATE / 'code-server/extensions' / name]
    for path in markers:
        path.write_text('persistent workbench probe\n')
    payload = {str(path): digest(path) for path in CONFIGS + markers}
    print(json.dumps({'files': payload, 'markers': [str(path) for path in markers], 'project': str(project)}))


def verify() -> None:
    payload = json.load(sys.stdin)
    for filename, expected in payload['files'].items():
        path = Path(filename)
        if not path.is_file() or digest(path) != expected:
            raise SystemExit(f'Persistence check failed: {path}')
    project = Path(payload['project'])
    if project.parent != PROJECTS or not project.name.startswith('.workbench-persist-'):
        raise SystemExit('Invalid probe project path')
    for filename in payload['markers']:
        path = Path(filename)
        if path.parent not in {project, STATE / 'config', STATE / 'code-server/extensions'}:
            raise SystemExit('Invalid probe marker path')
        path.unlink()
    project.rmdir()
    print('Project code, Neovim/Bash/tmux/code-server settings and extension state survived recreation')


if __name__ == '__main__':
    if sys.argv[1:] == ['write']:
        write()
    elif sys.argv[1:] == ['verify']:
        verify()
    else:
        raise SystemExit('Use write or verify')
