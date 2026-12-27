"""MCP entry point. Game mechanics and persistent state live in the companion mod."""

from __future__ import annotations

import asyncio
import json
from collections.abc import Awaitable, Callable
from typing import Any, Literal

from mcp.server import MCPServer
from mcp.server.mcpserver.exceptions import ToolError

from .bridge import Bridge, BridgeError

Invoke = Callable[..., Awaitable[str]]


def _make_invoke(bridge: Bridge) -> Invoke:
    """
    Build the ``invoke`` helper every tool uses.

    Parameters
    ----------
    bridge : Bridge
        Transport to the mod's request protocol.

    Returns
    -------
    Callable
        An async function invoking one mod operation as JSON.

    """

    async def invoke(operation: str, params: dict[str, Any] | None = None) -> str:
        try:
            result = await asyncio.to_thread(bridge.call, operation, params)
        except (BridgeError, OSError) as exc:
            raise ToolError(str(exc)) from exc
        return json.dumps(result, ensure_ascii=False)

    return invoke


def _register_tools_0(server: MCPServer, invoke: Invoke) -> None:
    """
    Register tools 1 through 8.

    Parameters
    ----------
    server : MCPServer
        The server to register tools on.
    invoke : Callable
        The shared ``invoke`` helper from ``_make_invoke``.

    """

    @server.tool()
    async def automatron_ping() -> str:
        """
        Check the connection, game version and supported operations.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("ping")

    @server.tool()
    async def get_world() -> str:
        """
        List surfaces, sandbox surfaces, players, forces and simulation state.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("world")

    @server.tool()
    async def get_agent_status() -> str:
        """
        Read the independent AI character's actual inventory, position and action.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("agent_status")

    @server.tool()
    async def observe(
        surface: str = "nauvis",
        area: dict[str, Any] | None = None,
        position: dict[str, float] | None = None,
        radius: float = 32,
        names: list[str] | None = None,
        types: list[str] | None = None,
        *,
        detailed: bool = False,
        offset: int = 0,
        limit: int = 100,
    ) -> str:
        """
        Read any entity prototypes in an area.

        Pagination is independent of entity type.

        area: {left_top:{x,y},right_bottom:{x,y}}. Detailed results
        include fluid, inventory, recipe, power and rail-connection
        data when supported by the entity.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("observe", locals_to_params(locals()))

    @server.tool()
    async def inspect_entity(
        unit_number: int | None = None,
        name: str | None = None,
        position: dict[str, float] | None = None,
        surface: str = "nauvis",
    ) -> str:
        """
        Inspect an entity, including inventory indices and.

        connected rails.

        No reach required.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("inspect_entity", locals_to_params(locals()))

    @server.tool()
    async def move_to(
        x: float,
        y: float,
        surface: str | None = None,
        within: float = 0.5,
        timeout_seconds: float = 120,
    ) -> str:
        """
        Walk with the engine pathfinder. Returns an action ID.

        Never teleports.

        Returns
        -------
        str
            The tool result as JSON.

        """
        timeout = timeout_seconds
        return await invoke("move_to", locals_to_params(locals()))

    @server.tool()
    async def mine_entity(
        unit_number: int | None = None,
        name: str | None = None,
        position: dict[str, float] | None = None,
        surface: str | None = None,
        count: int = 1,
        timeout_seconds: float = 120,
    ) -> str:
        """
        Mine resources or recover structures using real mining.

        time and interaction reach.

        Returns
        -------
        str
            The tool result as JSON.

        """
        timeout = timeout_seconds
        return await invoke("mine_entity", locals_to_params(locals()))

    @server.tool()
    async def deconstruct_entity(
        unit_number: int | None = None,
        name: str | None = None,
        position: dict[str, float] | None = None,
        surface: str | None = None,
        count: int = 1,
        timeout_seconds: float = 120,
    ) -> str:
        """
        Mark an entity for deconstruction, then mine it for real.

        Works on minable wrecks such as crash-site-spaceship that carry the
        not-deconstructable flag.

        Returns
        -------
        str
            The tool result as JSON.

        """
        timeout = timeout_seconds
        return await invoke("deconstruct_entity", locals_to_params(locals()))

    @server.tool()
    async def craft(recipe: str, count: int = 1, quality: str | None = None) -> str:
        """
        Queue hand crafting using real ingredients and game time.

        Returns an action ID.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("craft", locals_to_params(locals()))


def _register_tools_1(server: MCPServer, invoke: Invoke) -> None:
    """
    Register tools 9 through 16.

    Parameters
    ----------
    server : MCPServer
        The server to register tools on.
    invoke : Callable
        The shared ``invoke`` helper from ``_make_invoke``.

    """

    @server.tool()
    async def get_action_status(action_id: str | None = None) -> str:
        """
        Read completion, cancellation or failure of the current.

        or most recent action.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("action_status", {"action_id": action_id})

    @server.tool()
    async def cancel_action() -> str:
        """
        Stop the AI character and cancel its current action,.

        returning crafting ingredients.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("cancel_action")

    @server.tool()
    async def place_entity(
        item: str,
        position: dict[str, float],
        direction: int = 0,
        quality: str = "normal",
        underground_type: Literal["input", "output"] | None = None,
    ) -> str:
        """
        Build any item.place_result prototype from the AI.

        inventory within normal reach.

        There is no entity whitelist. The engine checks collisions
        and placement rules. For complete layouts, tiles, wires
        and settings, use native blueprint plans.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("place_entity", locals_to_params(locals()))

    @server.tool()
    async def transfer_items(
        item: str,
        count: int,
        direction: Literal["to_entity", "from_entity"],
        unit_number: int | None = None,
        name: str | None = None,
        position: dict[str, float] | None = None,
        surface: str | None = None,
        inventory: str | int | None = None,
        quality: str = "normal",
    ) -> str:
        """
        Transfer real items to/from a nearby entity.

        Discover inventory indices with inspect_entity. inventory
        accepts a numeric index or a defines.inventory name. No
        per-entity role whitelist.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("transfer_items", locals_to_params(locals()))

    @server.tool()
    async def configure_entity(
        unit_number: int | None = None,
        name: str | None = None,
        position: dict[str, float] | None = None,
        surface: str | None = None,
        recipe: str | None = None,
        *,
        rotate: bool = False,
        direction: int | None = None,
        station_name: str | None = None,
        control_parameters: dict[str, Any] | None = None,
    ) -> str:
        """
        Configure a nearby machine, station or control behavior.

        using native entity methods.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("configure_entity", locals_to_params(locals()))

    @server.tool()
    async def list_prototypes(
        kind: Literal["entity", "item", "recipe", "technology", "tile"] = "entity",
        query: str | None = None,
        offset: int = 0,
        limit: int = 100,
    ) -> str:
        """
        Discover installed base, expansion and mod prototypes.

        by name.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("prototypes", locals_to_params(locals()))

    @server.tool()
    async def list_recipes(
        query: str | None = None,
        *,
        include_locked: bool = False,
        offset: int = 0,
        limit: int = 50,
    ) -> str:
        """
        Read real recipe ingredients, products, category, energy.

        and research availability.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("recipes", locals_to_params(locals()))

    @server.tool()
    async def research(start: str | None = None, force: str = "player") -> str:
        """
        Read research and available technologies; optionally.

        queue a technology normally.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("research", locals_to_params(locals()))

    @server.tool()
    async def production_stats(
        item: str,
        force: str | None = None,
        surface: str | None = None,
    ) -> str:
        """
        Read per-surface production and consumption flow counts for an item.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("production_stats", locals_to_params(locals()))


def _register_tools_2(server: MCPServer, invoke: Invoke) -> None:
    """
    Register tools 17 through 24.

    Parameters
    ----------
    server : MCPServer
        The server to register tools on.
    invoke : Callable
        The shared ``invoke`` helper from ``_make_invoke``.

    """

    @server.tool()
    async def trains(
        train_id: int | None = None,
        surface: str | None = None,
        *,
        manual_mode: bool | None = None,
        schedule: dict[str, Any] | None = None,
        go_to_station: int | None = None,
    ) -> str:
        """
        Inspect trains, schedules and carriages; modify one.

        explicit train ID when requested.

        schedule uses Factorio's TrainSchedule structure. Groups
        and interrupts are available through get_schedule() in the
        advanced Lua tool; a basic schedule is a separate interface.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("trains", locals_to_params(locals()))

    @server.tool()
    async def blueprint_catalog(
        ref: str | None = None,
        query: str | None = None,
        *,
        recursive: bool = False,
        offset: int = 0,
        limit: int = 100,
    ) -> str:
        """
        Browse player/game libraries, nested books, inventory.

        and captured blueprints.

        Returned references identify exact records. Search RAILS
        or a project label with query. Original library records
        are never modified.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("blueprint_catalog", locals_to_params(locals()))

    @server.tool()
    async def capture_blueprint(
        surface: str,
        area: dict[str, Any],
        label: str = "Captured layout",
        *,
        include_tiles: bool = False,
        include_trains: bool = False,
    ) -> str:
        """
        Capture a layout, including sandbox surfaces, with.

        native blueprint settings.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("blueprint_capture", locals_to_params(locals()))

    @server.tool()
    async def import_blueprint(data: str) -> str:
        """
        Import an exported blueprint or nested book into.

        bridge-owned storage.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("blueprint_import", {"data": data})

    @server.tool()
    async def export_blueprint(ref: str) -> str:
        """
        Export an exact blueprint or book record as a standard.

        Factorio string.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("blueprint_export", {"ref": ref})

    @server.tool()
    async def inspect_blueprint(
        ref: str,
        *,
        include_entities: bool = False,
    ) -> str:
        """
        Read footprint, quantities, stations, grid snapping.

        and optional full native entities.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("blueprint_inspect", locals_to_params(locals()))

    @server.tool()
    async def find_sites(
        ref: str,
        surface: str,
        area: dict[str, Any],
        direction: int = 0,
        step: int = 32,
        *,
        allow_resources: bool = False,
        offset: int = 0,
        limit: int = 200,
    ) -> str:
        """
        Find candidate footprints without existing structures,.

        water or cliffs.

        This is terrain screening. Plan rail approaches, grid
        alignment, utilities and future expansion separately from
        the returned footprints, using the user's blueprint
        standards.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("find_sites", locals_to_params(locals()))

    @server.tool()
    async def create_plan(
        surface: str, components: list[dict[str, Any]], label: str = "Construction plan"
    ) -> str:
        """
        Freeze an ordered plan of native blueprints without.

        building anything.

        Each component is {ref,position:{x,y},direction:0|4|8|12,
        label?}. Include factory blocks, stations, signals and
        rail book segments in one plan.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("plan_create", locals_to_params(locals()))


def _register_tools_3(server: MCPServer, invoke: Invoke, bridge: Bridge) -> None:
    """
    Register tools 25 through 32.

    Parameters
    ----------
    server : MCPServer
        The server to register tools on.
    invoke : Callable
        The shared ``invoke`` helper from ``_make_invoke``.
    bridge : Bridge
        Transport to the mod, for the ``execute_lua`` tool.

    """

    @server.tool()
    async def inspect_plan(plan_id: str) -> str:
        """
        Read a persistent construction plan and its application.

        state.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("plan_inspect", {"plan_id": plan_id})

    @server.tool()
    async def preview_plan(plan_id: str, seconds: int = 60) -> str:
        """
        Draw temporary footprint overlays. Does not create ghosts.

        or start robot construction.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("plan_preview", locals_to_params(locals()))

    @server.tool()
    async def apply_plan(plan_id: str, mode: Literal["ghosts"]) -> str:
        """
        Place a plan as native ghosts. Supplied construction.

        robots can build them immediately.

        Use only when the assigned task authorizes placing ghosts.
        Normal placement does not force deconstruction. Real
        construction uses the existing factory's normal materials.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("plan_apply", locals_to_params(locals()))

    @server.tool()
    async def shoot_at(position: dict[str, float], seconds: float = 2) -> str:
        """
        Aim/shoot for a bounded duration with real weapons/ammo.

        Executed per tick by the mod.

        This primitive does not establish reliable autonomous
        combat or tactical threat response.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("shoot_at", locals_to_params(locals()))

    @server.tool()
    async def execute_lua(code: str) -> str:
        """
        Run explicit administrative Lua for advanced game/mod.

        capabilities not covered above.

        Use rcon.print(helpers.table_to_json(...)) to return data.
        Obtain the independent character through
        remote.call('automatron-mcp','get_agent'). This has full
        game scripting power: use the specific tools for ordinary
        gameplay and respect the user's task scope.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await asyncio.to_thread(bridge.lua, code)

    @server.tool()
    async def inspect_flow(
        unit_number: int | None = None,
        name: str | None = None,
        position: dict[str, float] | None = None,
        surface: str = "nauvis",
    ) -> str:
        """
        Inspect one entity's belt lanes, fluid-port connections.

        and underground-belt partner.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("inspect_flow", locals_to_params(locals()))

    @server.tool()
    async def respawn_agent() -> str:
        """
        Respawn the independent AI character if it is dead or.

        absent.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("respawn_agent", {})

    @server.tool()
    async def preflight_action(
        kind: Literal["place", "pickup"],
        item: str,
        position: dict[str, float] | None = None,
        direction: int = 0,
        underground_type: Literal["input", "output"] | None = None,
        quality: str = "normal",
        count: int = 1,
        inventory: str | int | None = None,
        unit_number: int | None = None,
        name: str | None = None,
        surface: str | None = None,
        stand_position: dict[str, float] | None = None,
    ) -> str:
        """
        Preview a place or pickup without moving the character.

        or spending items.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("preflight_action", locals_to_params(locals()))


def _register_tools_4(server: MCPServer, invoke: Invoke) -> None:
    """
    Register tools 33 through 35.

    Parameters
    ----------
    server : MCPServer
        The server to register tools on.
    invoke : Callable
        The shared ``invoke`` helper from ``_make_invoke``.

    """

    @server.tool()
    async def request_camera_shot(
        preset: Literal["detail", "work", "overview", "survey"] | None = None,
        resolution: str | None = None,
        *,
        show_entity_info: bool | None = None,
    ) -> str:
        """
        Take a consented remote screenshot through a human.

        player's engineer camera.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("camera_shot", locals_to_params(locals()))

    @server.tool()
    async def attention(
        surface: str | None = None,
        force: str | None = None,
        position: dict[str, float] | None = None,
        radius: float | None = None,
        limit: int = 20,
        scan_cap: int = 2500,
    ) -> str:
        """
        Compact, attention-focused perception.

        Machine status summary, nearest-first action list, power grid
        health, research state, game phase, and ghost and deconstruction
        counts.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("attention", locals_to_params(locals()))

    @server.tool()
    async def plan_production(
        item: str,
        rate: float = 10,
        force: str | None = None,
    ) -> str:
        """
        Plan production of an item at a rate, read-only.

        Returns a dependency tree, missing research path, buildable
        machine choice and rate-based machine counts.

        Returns
        -------
        str
            The tool result as JSON.

        """
        return await invoke("plan_production", locals_to_params(locals()))


def create_server(bridge: Bridge) -> MCPServer:
    """
    Build the MCP server and register its tools.

    Parameters
    ----------
    bridge : Bridge
        Transport to the mod's request protocol.

    Returns
    -------
    MCPServer
        The server with every tool registered.

    """
    server = MCPServer("Automatron MCP")
    invoke = _make_invoke(bridge)
    _register_tools_0(server, invoke)
    _register_tools_1(server, invoke)
    _register_tools_2(server, invoke)
    _register_tools_3(server, invoke, bridge)
    _register_tools_4(server, invoke)
    return server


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
        The parameters to forward to the mod, without
        ``invoke`` or ``server``.

    """
    return {
        name: value
        for name, value in values.items()
        if name not in {"invoke", "server"}
    }
