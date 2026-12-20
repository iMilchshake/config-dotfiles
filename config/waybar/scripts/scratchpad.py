#!/usr/bin/env python3
"""Scratchpad window count for waybar"""

import json
import os
import socket
import subprocess

PREFIX = "special:scratchpad-"
ICON = "\uf2d2"
EVENTS = {
    "activespecial",
    "openwindow",
    "closewindow",
    "movewindow",
    "moveworkspace",
    "destroyworkspace",
}


def hyprctl(command):
    result = subprocess.run(["hyprctl", "-j", command], capture_output=True, check=True)
    return json.loads(result.stdout)


def status():
    count = sum(c["workspace"]["name"].startswith(PREFIX) for c in hyprctl("clients"))
    if not count:
        return {"text": ""}
    output = os.environ.get("WAYBAR_OUTPUT_NAME")
    is_open = any(
        m["specialWorkspace"]["name"].startswith(PREFIX)
        for m in hyprctl("monitors")
        if output in (None, m["name"])
    )
    return {"text": f"{ICON} {count}", "class": "open" if is_open else "closed"}


def main():
    path = os.path.join(
        os.environ["XDG_RUNTIME_DIR"],
        "hypr",
        os.environ["HYPRLAND_INSTANCE_SIGNATURE"],
        ".socket2.sock",
    )
    with socket.socket(socket.AF_UNIX) as sock:
        sock.connect(path)
        last = status()
        print(json.dumps(last), flush=True)
        for line in sock.makefile(encoding="utf-8", errors="replace"):
            if line.split(">>", 1)[0] not in EVENTS:
                continue
            current = status()
            if current != last:
                print(json.dumps(current), flush=True)
                last = current


if __name__ == "__main__":
    main()
