"""
Manual camera tester: drive ``request_camera_shot`` over Streamable HTTP.

The mod only queues the shot on a volunteer's client, so the PNG lands in
that client's ``script-output/automatron_camera/latest.png`` — this script
cannot fetch it. It verifies the statuses (``no-viewer``, ``queued``,
``cooldown``, ``invalid``) and prints the tick of every call, so the
human's clicks in the panel are the only input it cannot automate.
"""

from __future__ import annotations

import json
import time

from automatron_mcp.cli.executor import Session


def run(
    url: str, interval: float, preset: str | None, token: str | None = None
) -> None:
    """
    Call ``request_camera_shot`` every ``interval`` seconds.

    Parameters
    ----------
    url : str
        The MCP Streamable HTTP endpoint.
    interval : float
        Seconds between shots.
    preset : str | None
        Preset to request; ``None`` uses the volunteer's saved settings.
    token : str | None
        Bearer token; ``MCP_AUTH_TOKEN`` or the local-dev default.

    """
    session = Session(url, token=token)
    print("camera tester online", session.session_id, flush=True)
    while True:
        try:
            args: dict[str, str] = {}
            if preset is not None:
                args["preset"] = preset
            result = session.call("request_camera_shot", args)
            print(
                f"shot status={result.get('status')} tick={result.get('tick')}",
                flush=True,
            )
        except (OSError, RuntimeError, json.JSONDecodeError) as exc:
            print("reconnecting:", exc, flush=True)
            session._connect()  # noqa: SLF001
        time.sleep(interval)


def main(
    url: str = "http://127.0.0.1:8000/mcp",
    interval: float = 10.0,
    preset: str | None = None,
    token: str | None = None,
) -> None:
    """
    Run the camera tester as a Cyclopts subcommand.

    Parameters
    ----------
    url : str
        The MCP Streamable HTTP endpoint.
    interval : float
        Seconds between shots.
    preset : str | None
        Preset to request; unset uses the volunteer's saved settings.
    token : str | None, optional
        Bearer token; ``MCP_AUTH_TOKEN`` or the local-dev default.

    """
    run(url=url, interval=interval, preset=preset, token=token)
