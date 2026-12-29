"""
Manual probe of the running MCP server over Streamable HTTP.

Runs ``initialize``, ``tools/list``, then ``tools/call`` for ``health``
and ``automatron_ping`` and prints the results.
"""

from __future__ import annotations

import json
import urllib.request
from typing import Any

from automatron_mcp.auth import client_token_from_env


def _post(
    url: str, body: dict[str, Any], token: str | None = None
) -> tuple[int, dict[str, str], str]:
    if token is None:
        token = client_token_from_env()
    req = urllib.request.Request(  # noqa: S310  # http(s) only
        url,
        data=json.dumps(body).encode(),
        headers={
            "Content-Type": "application/json",
            "Accept": "application/json, text/event-stream",
            "Authorization": f"Bearer {token}",
        },
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=30) as resp:  # noqa: S310  # http(s) only
        status: int = int(resp.status)
        headers = resp.headers
        raw = str(resp.read().decode())
    return status, {k.lower(): v for k, v in headers.items()}, raw


def _parse(raw: str) -> dict[str, Any]:
    for line in raw.splitlines():
        if line.startswith("data:"):
            return json.loads(line[5:].strip())
    return json.loads(raw)


def main(url: str = "http://127.0.0.1:8000/mcp", token: str | None = None) -> None:
    """
    Probe the MCP server as a Cyclopts subcommand.

    Parameters
    ----------
    url : str
        The MCP Streamable HTTP endpoint.
    token : str | None, optional
        Bearer token; ``MCP_AUTH_TOKEN`` or the local-dev default.

    """
    status, headers, raw = _post(
        url,
        {
            "jsonrpc": "2.0",
            "id": 1,
            "method": "initialize",
            "params": {
                "protocolVersion": "2025-06-18",
                "capabilities": {},
                "clientInfo": {"name": "automatron-probe", "version": "1"},
            },
        },
        token=token,
    )
    print(
        "initialize:",
        status,
        headers.get("mcp-session-id"),
        headers.get("mcp-protocol-version"),
    )
    print(json.dumps(_parse(raw), indent=2)[:600])

    status, _, raw = _post(
        url,
        {"jsonrpc": "2.0", "id": 2, "method": "tools/list", "params": {}},
        token=token,
    )
    tools = _parse(raw)["result"]["tools"]
    print(f"\ntools/list: {status} -> {len(tools)} tools")
    for tool in tools:
        print(f"  - {tool['name']}")

    for name in ("health", "automatron_ping"):
        status, _, raw = _post(
            url,
            {
                "jsonrpc": "2.0",
                "id": 3,
                "method": "tools/call",
                "params": {"name": name, "arguments": {}},
            },
            token=token,
        )
        print(f"\ntools/call {name}: {status}")
        print(json.dumps(_parse(raw), indent=2)[:2000])
