"""CLI entry point: build the bridge from the environment and run the server."""

from __future__ import annotations

import os
import threading
from pathlib import Path

from .bridge import Bridge
from .server import create_server


def main() -> None:
    password = os.environ.get("FACTORIO_RCON_PASSWORD", "")
    password_file = os.environ.get("FACTORIO_RCON_PASSWORD_FILE")
    if not password and password_file:
        password = Path(password_file).read_text(encoding="utf-8-sig").strip()
    bridge = Bridge(
        password,
        os.environ.get("FACTORIO_RCON_HOST", "127.0.0.1"),
        int(os.environ.get("FACTORIO_RCON_PORT", "27075")),
    )
    stop = threading.Event()

    def heartbeat() -> None:
        while not stop.wait(2):
            try:
                bridge.call("ping")
            except (OSError, RuntimeError):
                pass

    threading.Thread(target=heartbeat, daemon=True).start()
    try:
        create_server(bridge).run()
    finally:
        stop.set()


if __name__ == "__main__":
    main()
