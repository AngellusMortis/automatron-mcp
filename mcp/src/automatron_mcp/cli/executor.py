"""
Manual conversation executor: poll, claim and reply as one agent.

One Streamable HTTP session for the whole run: a single ``initialize``
plus ``Mcp-Session-Id`` reused for every request. Only a dropped
session re-initializes. Claim and reply are separated by ``--wait`` so
a message stays ``thinking`` (pending) long enough to test the queue
length.
"""

from __future__ import annotations

import json
import time
import urllib.request
from typing import Annotated, Any

from cyclopts import Parameter

from automatron_mcp.auth import client_token_from_env


def _auth_headers(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


class Session:
    """One persistent MCP session over Streamable HTTP."""

    def __init__(self, url: str, token: str | None = None) -> None:
        self.url = url
        self.token = token if token is not None else client_token_from_env()
        self.session_id: str | None = None
        self._next_id = 0
        self._connect()

    def _connect(self) -> None:
        self._next_id += 1
        req = urllib.request.Request(  # noqa: S310  # http(s) only
            self.url,
            data=json.dumps(
                {
                    "jsonrpc": "2.0",
                    "id": self._next_id,
                    "method": "initialize",
                    "params": {
                        "protocolVersion": "2025-06-18",
                        "capabilities": {},
                        "clientInfo": {"name": "automatron-executor", "version": "1"},
                    },
                }
            ).encode(),
            headers={
                "Content-Type": "application/json",
                "Accept": "application/json, text/event-stream",
                **_auth_headers(self.token),
            },
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=30) as resp:  # noqa: S310  # http(s) only
            self.session_id = resp.headers.get("Mcp-Session-Id")
        self._send(
            {"jsonrpc": "2.0", "method": "notifications/initialized", "params": {}}
        )

    def _send(self, body: dict[str, Any]) -> dict[str, Any]:
        req = urllib.request.Request(  # noqa: S310  # http(s) only
            self.url,
            data=json.dumps(body).encode(),
            headers={
                "Content-Type": "application/json",
                "Accept": "application/json, text/event-stream",
                **_auth_headers(self.token),
                **(
                    {"Mcp-Session-Id": self.session_id}
                    if self.session_id is not None
                    else {}
                ),
            },
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=30) as resp:  # noqa: S310  # http(s) only
            raw = resp.read().decode()
        if not raw.strip():  # 202 Accepted notification: no body
            return {}
        for line in raw.splitlines():
            if line.startswith("data:"):
                return json.loads(line[5:].strip())
        return json.loads(raw)

    def call(self, name: str, args: dict[str, Any]) -> dict[str, Any]:
        """Call one tool on the persistent session."""
        self._next_id += 1
        result = self._send(
            {
                "jsonrpc": "2.0",
                "id": self._next_id,
                "method": "tools/call",
                "params": {"name": name, "arguments": args},
            }
        )
        if "error" in result:
            raise RuntimeError(result["error"])
        return result["result"]["structuredContent"]


def run(
    *,
    url: str,
    agent: str,
    wait: float,
    interval: float,
    reply_text: str,
) -> None:
    """
    Poll, claim and reply as ``agent`` until interrupted.

    Parameters
    ----------
    url : str
        The MCP Streamable HTTP endpoint.
    agent : str
        The agent name to poll and claim messages for.
    wait : float
        Seconds to hold a claimed message before replying.
    interval : float
        Seconds between polls.
    reply_text : str
        The reply text sent for every claimed message.

    """
    session = Session(url)
    print(
        f"executor online as {agent} session {session.session_id} "
        f"interval={interval:g}s wait={wait:g}s",
        flush=True,
    )
    while True:
        try:
            poll = session.call("conversation_poll", {"agent": agent})
            for msg in poll.get("messages", []):
                claimed = session.call("conversation_claim", {"id": msg["id"]})
                engineer = claimed.get("context", {}).get("engineer", {})
                print(
                    f"claimed #{msg['id']}: {claimed.get('text')!r} "
                    f"(engineer at {engineer.get('position')})",
                    flush=True,
                )
                print(f"holding #{msg['id']} for {wait:g}s before reply", flush=True)
                # Keep polling while holding: the mod marks the agent
                # offline after 10s without a poll, so a bare sleep
                # would show it offline before the reply lands.
                held = 0.0
                while held < wait:
                    step = min(interval, wait - held)
                    time.sleep(step)
                    held += step
                    session.call("conversation_poll", {"agent": agent})
                session.call(
                    "conversation_reply", {"id": msg["id"], "text": reply_text}
                )
                print(f"replied #{msg['id']}", flush=True)
        except (OSError, RuntimeError, json.JSONDecodeError) as exc:
            print("reconnecting:", exc, flush=True)
            session._connect()  # noqa: SLF001
        time.sleep(interval)


def main(
    url: str = "http://127.0.0.1:8000/mcp",
    agent: str = "zed",
    wait: Annotated[float, Parameter(name=["-w", "--wait"])] = 2.0,
    interval: Annotated[float, Parameter(name=["-i", "--interval"])] = 2.0,
    reply: str = "Seen it. Working on it.",
) -> None:
    """
    Run the executor as a Cyclopts subcommand.

    Parameters
    ----------
    url : str
        The MCP Streamable HTTP endpoint.
    agent : str
        The agent name to poll and claim messages for.
    wait : float
        Seconds to hold a claimed message before replying (``-w``). The
        executor keeps polling during the hold so the agent stays online.
    interval : float
        Seconds between polls (``-i``).
    reply : str
        Reply text for every claimed message.

    """
    run(url=url, agent=agent, wait=wait, interval=interval, reply_text=reply)
