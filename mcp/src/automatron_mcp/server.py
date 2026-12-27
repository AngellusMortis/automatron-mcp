"""MCP server, bridge binding and tool invocation helpers."""

from __future__ import annotations

import asyncio
import json
from typing import Any

from mcp.server import MCPServer
from mcp.server.mcpserver.exceptions import ToolError

from .bridge import Bridge, BridgeError

server = MCPServer("Automatron MCP")


class _State:
    bridge: Bridge | None = None


_state = _State()


def configure(bridge: Bridge) -> None:
    """
    Bind the bridge used by every tool.

    Parameters
    ----------
    bridge : Bridge
        Transport to the mod's request protocol.

    """
    _state.bridge = bridge


def _transport() -> Bridge:
    """
    Return the configured bridge.

    Returns
    -------
    Bridge
        The transport configured by ``configure``.

    Raises
    ------
    ToolError
        If no bridge has been configured.

    """
    if _state.bridge is None:
        msg = "Bridge is not configured"
        raise ToolError(msg)
    return _state.bridge


async def invoke(operation: str, params: dict[str, Any] | None = None) -> str:
    """
    Invoke one mod operation and return its response as JSON.

    Parameters
    ----------
    operation : str
        The mod operation to invoke.
    params : dict[str, Any] | None, optional
        Parameters forwarded to the mod.

    Returns
    -------
    str
        The response envelope as JSON.

    Raises
    ------
    ToolError
        If the bridge is unconfigured or the mod call fails.

    """
    bridge = _transport()
    try:
        result = await asyncio.to_thread(bridge.call, operation, params)
    except (BridgeError, OSError) as exc:
        raise ToolError(str(exc)) from exc
    return json.dumps(result, ensure_ascii=False)


async def invoke_lua(code: str) -> str:
    """
    Run Lua through the bridge.

    Parameters
    ----------
    code : str
        The Lua to run.

    Returns
    -------
    str
        The command's response text.

    """
    bridge = _transport()
    return await asyncio.to_thread(bridge.lua, code)


def locals_to_params(values: dict[str, Any]) -> dict[str, Any]:
    """
    Drop framework locals from a tool's ``locals()``.

    Parameters
    ----------
    values : dict[str, Any]
        The tool function's ``locals()``.

    Returns
    -------
    dict[str, Any]
        The parameters to forward to the mod.

    """
    return {
        name: value
        for name, value in values.items()
        if name not in {"invoke", "server", "bridge"}
    }
