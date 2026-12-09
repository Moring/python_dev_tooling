"""Validate the effective Compose configuration, including environment overrides."""

import json
import sys

config = json.load(sys.stdin)
if set(config['services']) != {'prod'}:
    sys.exit('The distributed stack must contain exactly one prod service')
for name, service in config["services"].items():
    for port in service.get("ports", []):
        if port.get("host_ip") != "127.0.0.1":
            sys.exit(f"{name}: published port is not bound to IPv4 loopback: {port}")
    if service.get("network_mode") == "host" or service.get("privileged"):
        sys.exit(f"{name}: host networking and privileged mode are not supported")
for name in ("prod",):
    service = config["services"][name]
    if service["build"]["platforms"] != [service["platform"]]:
        sys.exit(f"{name}: build must target only its native runtime platform")
    mounts = {volume["target"]: volume for volume in service["volumes"]}
    for target in ("/workspace/projects", "/home/dev/state"):
        if mounts[target]["type"] != "bind":
            sys.exit(f"{name}: {target} must persist in a host directory")
print("Effective Compose configuration: loopback ports, one native platform, persistent host projects and state")
