"""Optional client for an independently managed Ollama endpoint."""

import argparse
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from urllib.parse import urlsplit
from pathlib import Path

PRESETS = {
    "8": "qwen2.5-coder:1.5b",
    "16": "qwen2.5-coder:7b",
    "32": "qwen3-coder:30b",
    "64": "qwen3-coder-next:q4_K_M",
}
STATE = Path.home() / "state" / "model"


def server_url() -> str:
    url = os.environ.get("OLLAMA_URL", "").strip().rstrip("/")
    if not url:
        raise ValueError("No model server configured. Set OLLAMA_URL in .env and run task up; Ollama is managed separately.")
    parsed = urlsplit(url)
    if parsed.scheme not in {"http", "https"} or not parsed.hostname:
        raise ValueError("OLLAMA_URL must be an http:// or https:// base URL")
    return url


def model_for(ram: str, override: str = "") -> str:
    model = override or PRESETS[ram]
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9._:/-]*", model):
        raise ValueError("Invalid model tag")
    if "cloud" in model.lower():
        raise ValueError("Use a local model tag; cloud models are disabled here")
    return model


def request(path: str, data: dict | None = None, timeout: int = 30):
    body = None if data is None else json.dumps(data).encode()
    req = urllib.request.Request(server_url() + path, data=body, headers={"Content-Type": "application/json"})
    return urllib.request.urlopen(req, timeout=timeout)


def wait_ready() -> None:
    for _ in range(60):
        try:
            with request("/api/version", timeout=2):
                return
        except (urllib.error.URLError, TimeoutError):
            time.sleep(1)
    raise SystemExit("The external Ollama endpoint is unavailable. Check OLLAMA_URL and the separately managed server.")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["pull", "select", "list", "chat", "test", "presets"])
    parser.add_argument("--ram", choices=PRESETS, default="16")
    parser.add_argument("--model", default="")
    parser.add_argument("--prompt", default="Write a Python function that adds two integers. Return only code.")
    args = parser.parse_args()
    if args.action == "presets":
        for ram, model in PRESETS.items():
            print(f"{ram:>2} GB: {model}")
        return
    model = model_for(args.ram, args.model)
    if args.action in {"chat", "test"} and not args.model and STATE.exists():
        model = model_for(args.ram, STATE.read_text().strip())
    wait_ready()
    if args.action == "list":
        with request("/api/tags") as response:
            print(json.dumps(json.load(response), indent=2))
    elif args.action in {"pull", "select"}:
        if args.action == "pull":
            with request("/api/pull", {"model": model, "stream": True}, timeout=3600) as response:
                for line in response:
                    item = json.loads(line)
                    if "error" in item:
                        raise SystemExit(item["error"])
                    print(item.get("status", ""), item.get("completed", ""), flush=True)
        with request("/api/tags") as response:
            installed = {m["name"] for m in json.load(response)["models"]}
        if model not in installed:
            raise SystemExit(f"{model} is not installed. Run task model:pull RAM={args.ram} MODEL={model}")
        STATE.parent.mkdir(parents=True, exist_ok=True)
        temporary = STATE.with_suffix(".tmp")
        temporary.write_text(model + "\n")
        temporary.replace(STATE)
        print(f"Selected {model}. Open a new Neovim session to use it.")
    else:
        payload = {
            "model": model, "messages": [{"role": "user", "content": args.prompt}],
            "stream": True, "options": {
                "num_gpu": 0, "num_ctx": 4096,
                "num_thread": int(os.environ.get("OLLAMA_NUM_THREADS", "4")),
                "num_predict": 128 if args.action == "test" else 2048,
            },
        }
        output = ""
        with request("/api/chat", payload, timeout=3600) as response:
            for line in response:
                item = json.loads(line)
                if "error" in item:
                    raise SystemExit(item["error"])
                token = item.get("message", {}).get("content", "")
                output += token
                print(token, end="", flush=True)
        print()
        if not output.strip():
            raise SystemExit("Model returned no text")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, urllib.error.URLError, TimeoutError) as error:
        sys.exit(str(error))
