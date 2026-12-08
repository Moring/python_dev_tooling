"""Validate the effective Compose configuration, including environment overrides."""

import json
import sys

config = json.load(sys.stdin)
for name, service in config["services"].items():
    for port in service.get("ports", []):
        if port.get("host_ip") != "127.0.0.1":
            sys.exit(f"{name}: published port is not bound to IPv4 loopback: {port}")
    if service.get("network_mode") == "host" or service.get("privileged"):
        sys.exit(f"{name}: host networking and privileged mode are not supported")
if any(volume["type"] == "bind" for volume in config["services"]["prod"].get("volumes", [])):
    sys.exit("prod must not depend on host bind mounts")
print("Effective Compose configuration: loopback-only ports; no prod bind mounts")
