"""Only running services are checked; deliberate service stops remain healthy."""

import subprocess
import urllib.request

PORTS = {"terminal": 7681, "code": 3000, "caddy": 8080}


def main() -> None:
    result = subprocess.run(
        ["supervisorctl", "-c", "/opt/workbench/config/supervisord.conf", "status"],
        capture_output=True, text=True, check=False,
    )
    if not result.stdout.strip():
        raise SystemExit(result.stderr or "Supervisor unavailable")
    for line in result.stdout.splitlines():
        name, state, *_ = line.split()
        if state == "STOPPED":
            continue
        if state != "RUNNING":
            raise SystemExit(f"{name}: {state}")
        if name == "caddy":
            # Upstreams can intentionally be stopped; the proxy itself must answer.
            import socket
            with socket.create_connection(("127.0.0.1", PORTS[name]), timeout=2):
                pass
            continue
        path = "/healthz" if name == "code" else "/"
        with urllib.request.urlopen(f"http://127.0.0.1:{PORTS[name]}{path}", timeout=2) as response:
            if response.status != 200:
                raise SystemExit(f"{name}: HTTP {response.status}")


if __name__ == "__main__":
    main()
