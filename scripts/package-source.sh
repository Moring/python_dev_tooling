#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p dist
tar --exclude=AGENTS.md --exclude=.env --exclude=__pycache__ \
  -czf dist/python-workbench-source.tar.gz \
  Dockerfile compose.yaml Taskfile.yml dev README.md requirements-tools.txt \
  .env.example .dockerignore .gitignore config nvim scripts templates tests
printf 'Created dist/python-workbench-source.tar.gz (source only).\n'
