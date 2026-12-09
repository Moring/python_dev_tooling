"""Opt-in client for external Ollama and OpenAI-compatible Chat Completions APIs."""

import argparse
import json
import os
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path
from urllib.parse import urlsplit

PRESETS = {
    "8": "qwen2.5-coder:1.5b", "16": "qwen2.5-coder:7b",
    "32": "qwen3-coder:30b", "64": "qwen3-coder-next:q4_K_M",
}
STATE = Path.home() / "state" / "model"
FEATURE = Path("/opt/workbench/ai-enabled")


def ai_enabled() -> bool:
    return FEATURE.is_file() and FEATURE.read_text().strip() == "true"


def provider() -> str:
    value = os.environ.get("AI_PROVIDER", "ollama")
    if value in {"api", "openai"}:
        return "api"
    if value != "ollama":
        raise ValueError("AI_PROVIDER must be ollama or api")
    return value


def server_url() -> str:
    variable = "OLLAMA_URL" if provider() == "ollama" else "AI_BASE_URL"
    url = os.environ.get(variable, "").strip().rstrip("/")
    if not url:
        raise ValueError(f"No model server configured. Set {variable} in .env and run task ai:up; the server is managed separately.")
    parsed = urlsplit(url)
    if parsed.scheme not in {"http", "https"} or not parsed.hostname:
        raise ValueError(f"{variable} must be an http:// or https:// base URL")
    return url


def api_key() -> str:
    filename = os.environ.get("AI_API_KEY_FILE", "")
    if filename:
        path = Path(filename)
        if not path.is_file() or path.stat().st_size > 65536:
            raise ValueError("AI_API_KEY_FILE must be a readable key file smaller than 64 KiB")
        return path.read_text().strip()
    return os.environ.get("AI_API_KEY", "")


def valid_model(model: str) -> str:
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9._:/-]*", model):
        raise ValueError("Invalid model tag")
    return model


def model_for(ram: str, override: str = "") -> str:
    model = valid_model(override or PRESETS[ram])
    if "cloud" in model.lower():
        raise ValueError("Use a local Ollama model tag; choose AI_PROVIDER=api for remote APIs")
    return model


def request(path: str, data: dict | None = None, timeout: int = 30):
    if not ai_enabled():
        raise ValueError("AI is excluded from this image. Opt in with task ai:up.")
    body = None if data is None else json.dumps(data).encode()
    headers = {"Content-Type": "application/json"}
    if provider() == "api" and api_key():
        headers["Authorization"] = "Bearer " + api_key()
    req = urllib.request.Request(server_url() + path, data=body, headers=headers)
    return urllib.request.urlopen(req, timeout=timeout)


def choose_model(ram: str, override: str) -> str:
    chosen = override or os.environ.get("AI_MODEL", "")
    if not chosen and provider() == "api":
        raise ValueError("Set AI_MODEL for the remote API")
    if not chosen and STATE.exists():
        chosen = STATE.read_text().strip()
    return valid_model(chosen) if provider() == "api" else model_for(ram, chosen)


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
    if not ai_enabled():
        raise ValueError("AI is excluded from this image. Opt in with task ai:up.")
    server_url()
    remote_api = provider() == "api"
    if args.action == "list":
        with request("/models" if remote_api else "/api/tags") as response:
            print(json.dumps(json.load(response), indent=2))
        return
    model = choose_model(args.ram, args.model)
    if args.action in {"pull", "select"}:
        if args.action == "pull":
            if remote_api:
                raise ValueError("Remote APIs manage their own models; use model:select or AI_MODEL")
            with request("/api/pull", {"model": model, "stream": True}, timeout=3600) as response:
                for line in response:
                    item = json.loads(line)
                    if "error" in item:
                        raise ValueError(item["error"])
                    print(item.get("status", ""), item.get("completed", ""), flush=True)
        if not remote_api:
            with request("/api/tags") as response:
                installed = {m["name"] for m in json.load(response)["models"]}
            if model not in installed:
                raise ValueError(f"{model} is not installed on the external Ollama server")
        STATE.parent.mkdir(parents=True, exist_ok=True)
        temporary = STATE.with_suffix(".tmp")
        temporary.write_text(model + "\n")
        temporary.replace(STATE)
        print(f"Selected {model}. Open a new Neovim session to use it.")
        return
    payload = {"model": model, "messages": [{"role": "user", "content": args.prompt}], "stream": True}
    if remote_api:
        payload["max_tokens"] = 128 if args.action == "test" else 2048
    else:
        payload["options"] = {
            "num_gpu": 0, "num_ctx": 4096,
            "num_thread": int(os.environ.get("OLLAMA_NUM_THREADS", "4")),
            "num_predict": 128 if args.action == "test" else 2048,
        }
    output = ""
    with request("/chat/completions" if remote_api else "/api/chat", payload, timeout=3600) as response:
        for line in response:
            text = line.decode().strip()
            if not text or text.startswith(":"):
                continue
            if remote_api:
                if not text.startswith("data:"):
                    continue
                text = text[5:].strip()
                if text == "[DONE]":
                    break
            item = json.loads(text)
            if "error" in item:
                raise ValueError(str(item["error"]))
            if remote_api:
                choices = item.get("choices", [])
                token = choices[0].get("delta", {}).get("content", "") if choices else ""
            else:
                token = item.get("message", {}).get("content", "")
            output += token or ""
            print(token or "", end="", flush=True)
    print()
    if not output.strip():
        raise ValueError("Model returned no text")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, urllib.error.URLError) as error:
        sys.exit(str(error))
