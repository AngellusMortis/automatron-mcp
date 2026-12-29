"""E2E: disabling a scope setting hides its tools and prompts.

Each test toggles one setting off through the Bridge (not `execute_lua`,
which disappears with the admin scope), waits for the heartbeat to
re-probe, and asserts the MCP tool and prompt lists shrink to exactly
the other scopes. `read` tools and the three connection tools always
stay.
"""

from __future__ import annotations

import asyncio
import os
from typing import TYPE_CHECKING

import pytest

from automatron_mcp.bridge import Bridge
from automatron_mcp.registry import REGISTRY, Scope

if TYPE_CHECKING:
    from tests.integration.conftest import Session

# Importing the tool and prompt packages populates REGISTRY; the e2e
# fixture already does that by running the server, but this process
# needs it for the expected names.
import automatron_mcp.prompts  # noqa: F401  # populate the registry
import automatron_mcp.tools  # noqa: F401  # populate the registry

ALL_SCOPES = set(Scope)
ALWAYS_ON = {"automatron_ping", "server_status", "health"}

# The heartbeat re-probes every 2 seconds; wait past one interval.
HEARTBEAT_WAIT = 3.0


def _bridge() -> Bridge:
    return Bridge(
        os.environ.get("FACTORIO_RCON_PASSWORD", "test-password"),
        os.environ.get("FACTORIO_RCON_HOST", "127.0.0.1"),
        int(os.environ.get("FACTORIO_RCON_PORT", "27015")),
    )


async def _set_setting(scope: Scope, *, value: bool) -> None:
    # A setting can only be changed by the mod that made it, so RCON
    # console commands cannot set it: the set_scope_enabled operation
    # runs the assignment from mod context. Close the socket: devmode
    # turns an unclosed StreamWriter into a ResourceWarning error.
    bridge = _bridge()
    try:
        await bridge.call("set_scope_enabled", {"scope": scope.value, "enabled": value})
    finally:
        await bridge._close()  # noqa: SLF001


def _scope_names(scope: Scope, *, kind: str) -> set[str]:
    return {
        name
        for name, entry in REGISTRY.items()
        if entry.scope is scope and entry.kind == kind
    }


@pytest.mark.parametrize("scope", [Scope.ADMIN, Scope.PLAYER, Scope.WRITE, Scope.AGENT])
def test_disabling_a_scope_hides_its_tools_and_prompts(
    mcp: Session, scope: Scope
) -> None:
    """Toggling one scope off hides exactly that scope's tools/prompts."""
    try:
        asyncio.run(_set_setting(scope, value=False))
        mcp.pause(HEARTBEAT_WAIT)
        names = {tool.name for tool in mcp.list_tools()}
        prompts = {prompt.name for prompt in mcp.list_prompts()}
        # the disabled scope is gone, completely
        assert not _scope_names(scope, kind="tool") & names
        assert not _scope_names(scope, kind="prompt") & prompts
        # every other scope stays, including all of read
        for other in ALL_SCOPES - {scope}:
            assert _scope_names(other, kind="tool") <= names, other
            assert _scope_names(other, kind="prompt") <= prompts, other
        assert names >= ALWAYS_ON
        # re-enabling restores it
        asyncio.run(_set_setting(scope, value=True))
        mcp.pause(HEARTBEAT_WAIT)
        assert _scope_names(scope, kind="tool") <= {
            tool.name for tool in mcp.list_tools()
        }
    finally:
        # The autouse reset_world fixture calls execute_lua (admin scope),
        # so leaving any scope off would break every later test. Wait for
        # the heartbeat to re-add the tools before the next test runs.
        asyncio.run(_set_setting(scope, value=True))
        mcp.pause(HEARTBEAT_WAIT)


def test_disabled_admin_hides_execute_lua(mcp: Session) -> None:
    """Admin off hides execute_lua itself, so teardown must use the Bridge."""
    try:
        asyncio.run(_set_setting(Scope.ADMIN, value=False))
        mcp.pause(HEARTBEAT_WAIT)
        names = {tool.name for tool in mcp.list_tools()}
        assert "execute_lua" not in names
        assert "set_game_speed" not in names
        assert "automatron_ping" in names  # always_enabled stays
    finally:
        asyncio.run(_set_setting(Scope.ADMIN, value=True))
        mcp.pause(HEARTBEAT_WAIT)
