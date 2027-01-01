"""MCP server, bridge binding and tool invocation helpers."""

from __future__ import annotations

import os
from pathlib import Path
from typing import Any, overload

from fastmcp import FastMCP
from fastmcp.exceptions import ToolError
from fastmcp.skills.provider import SkillsDirectoryProvider
from pydantic import BaseModel, ValidationError

from .bridge import Bridge, BridgeError
from .types import Envelope, LuaResult

server = FastMCP(
    "Automatron MCP",
    instructions=(
        "Call `list_prompts` and `list_skills` first: prompts and "
        "skills are not always exposed directly to the agent harness, "
        "and those tools are how an agent discovers them."
    ),
)

# Captured once at ``register_skills`` time, so the discovery tools
# read files from disk on each call and edits show up without a
# restart. ``None`` when ``MCP_SKILLS_DIR`` is unset or missing.
_SKILLS_DIR: Path | None = None


def register_skills() -> None:
    """
    Serve the skills in ``MCP_SKILLS_DIR`` over the Skills extension.

    ``MCP_SKILLS_DIR`` is a directory of skill folders, each with a
    ``SKILL.md``; unset or missing, no skills are served.
    """
    global _SKILLS_DIR  # noqa: PLW0603
    skills_dir = os.environ.get("MCP_SKILLS_DIR")
    if skills_dir is not None and Path(skills_dir).is_dir():
        _SKILLS_DIR = Path(skills_dir)
        server.add_provider(SkillsDirectoryProvider(skills_dir))


def skills_dir() -> Path | None:
    """
    Return the skills directory captured by ``register_skills``.

    Returns
    -------
    Path | None
        The ``MCP_SKILLS_DIR`` directory, or ``None`` when unset or
        missing.

    """
    return _SKILLS_DIR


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


@overload
async def invoke[ResultT: BaseModel](
    operation: str,
    # dict[str, Any] stays: typing is handled by tools invoking the bridge.
    params: dict[str, Any] | None = None,
    model: None = None,
) -> dict[str, Any]: ...


@overload
async def invoke[ResultT: BaseModel](
    operation: str,
    # dict[str, Any]: typing is handled by tools invoking the bridge.
    params: dict[str, Any] | None = None,
    model: type[ResultT] = ...,
) -> ResultT: ...


async def invoke[ResultT: BaseModel](
    operation: str,
    # dict[str, Any]: typing is handled by tools invoking the bridge.
    params: dict[str, Any] | None = None,
    model: type[ResultT] | None = None,
) -> ResultT | dict[str, Any]:
    """
    Invoke one mod operation and return its ``result``.

    Parameters
    ----------
    operation : str
        The mod operation to invoke.
    params : dict[str, Any] | None, optional
        Parameters forwarded to the mod.
    model : type[ResultT] | None, optional
        Pydantic model for the envelope's ``result``. When given, the
        whole envelope is validated and only the result is returned;
        when omitted, the raw envelope dict is returned.

    Returns
    -------
    ResultT | dict[str, Any]
        The validated ``result`` model, or the raw envelope dict
        when no model is given.

    Raises
    ------
    ToolError
        If the bridge is unconfigured, the mod call fails, or the
        response does not match the model.

    """
    bridge = _transport()
    try:
        envelope = await bridge.call(operation, params)
    except (BridgeError, OSError) as exc:
        raise ToolError(str(exc)) from exc
    if model is None:
        return envelope
    try:
        parsed: Envelope[ResultT] = Envelope[model].model_validate(envelope)  # type: ignore[ty:invalid-type-form]
    except ValidationError as exc:
        msg = f"Mod response for {operation} did not match {model.__name__}: {exc}"
        raise ToolError(msg) from exc
    if parsed.result is None:
        msg = "Mod returned no result"
        raise ToolError(msg)
    return parsed.result


async def invoke_lua(code: str) -> LuaResult:
    """
    Run Lua through the bridge.

    Parameters
    ----------
    code : str
        The Lua to run.

    Returns
    -------
    LuaResult
        The command's response text.

    """
    bridge = _transport()
    text = await bridge.lua(code)
    # Factorio rejects the first Lua console command on a save (achievements
    # still enabled) and asks for it to be repeated, running nothing. Detect
    # it from the output -- an achievement warning, or an empty response --
    # rather than assuming the command ran. Do not re-run it here: repeating
    # disables achievements, which only the user may approve.
    if not text.strip() or "achievement" in text.casefold():
        return LuaResult(
            text=(
                "STOP: ACHIEVEMENTS STILL ENABLED. Factorio rejected this "
                "command and ran nothing. Repeating it WILL disable "
                "achievements on this save. Do NOT re-run this command, "
                "do NOT run any other Lua/console command, and do NOT "
                "teleport or move any player until the user explicitly "
                "says it is okay to disable achievements. Ask the user "
                "first and wait for their answer. "
                f"Response: {text!r}"
            )
        )
    return LuaResult(text=text)


def locals_to_params(values: dict[str, Any]) -> dict[str, Any]:
    """
    Drop framework locals from a tool's ``locals()``.

    Pydantic models are dumped recursively so ``Bridge.call`` can
    ``json.dumps`` the result. ``dict[str, Any]`` stays here: typing is
    handled by tools invoking the bridge.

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
        name: _dump(value)
        for name, value in values.items()
        if name not in {"invoke", "server", "bridge"}
    }


def _dump(value: Any) -> Any:  # noqa: ANN401
    if isinstance(value, BaseModel):
        return value.model_dump()
    if isinstance(value, list):
        return [_dump(item) for item in value]
    if isinstance(value, dict):
        return {key: _dump(item) for key, item in value.items()}
    return value
