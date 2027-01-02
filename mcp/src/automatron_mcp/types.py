"""
Pydantic models for every mod response.

Each model mirrors one Lua response table in ``mod/src/``. ``invoke``
validates the mod's envelope into :class:`Envelope` and returns its
``result``; tools return the model directly, so FastMCP publishes it as
the tool's structured output.
"""

from __future__ import annotations

from typing import Any

from pydantic import (
    BaseModel,
    ConfigDict,
    Field,
    SerializerFunctionWrapHandler,
    model_serializer,
    model_validator,
)


class LuaEmptyTableAsList(BaseModel):
    """
    Base for models whose list fields Lua encodes as ``{}`` when empty.

    The mod serializes Lua tables with ``helpers.table_to_json``: an empty
    table has no keys, so it becomes a JSON object, not an array. Convert
    empty dicts on list-typed fields to ``[]`` before validation.

    Only fields the mod actually sent are dumped: a field the mod did not
    set stays absent instead of coming out as ``null``, ``{}`` or ``[]``.
    """

    @model_validator(mode="before")
    @classmethod
    def _empty_tables_as_lists(cls, values: object) -> object:
        if isinstance(values, dict):
            fields = cls.model_fields
            for name, field in fields.items():
                if (
                    name in values
                    and isinstance(values[name], dict)
                    and not values[name]
                    and str(field.annotation).startswith("list[")
                ):
                    values[name] = []  # type: ignore[index]
        return values

    # No return annotation: one would replace the published output schema.
    @model_serializer(mode="wrap")
    def _omit_unset(self, handler: SerializerFunctionWrapHandler):  # noqa: ANN202
        data = handler(self)
        return {k: v for k, v in data.items() if k in self.model_fields_set}


class Envelope[ResultT](BaseModel):
    """The mod's request-protocol envelope: one operation's response."""

    id: str
    ok: bool
    tick: int
    result: ResultT | None = None
    error: str | None = None


class LuaResult(LuaEmptyTableAsList):
    """Raw RCON text from :func:`automatron_mcp.server.invoke_lua`."""

    text: str


class PromptEntry(LuaEmptyTableAsList):
    """One prompt listed by ``list_prompts``."""

    name: str = ""
    scope: str = ""
    description: str = ""


class PromptsResult(LuaEmptyTableAsList):
    """Response to the ``list_prompts`` tool."""

    prompts: list[PromptEntry] = Field(default_factory=list)


class PromptResult(LuaEmptyTableAsList):
    """Response to the ``get_prompt`` tool."""

    name: str = ""
    text: str = ""


class SkillEntry(LuaEmptyTableAsList):
    """One skill listed by ``list_skills``."""

    name: str = ""
    description: str = ""


class SkillsResult(LuaEmptyTableAsList):
    """Response to the ``list_skills`` tool."""

    skills: list[SkillEntry] = Field(default_factory=list)


class SkillResult(LuaEmptyTableAsList):
    """Response to the ``get_skill`` tool."""

    name: str = ""
    path: str = ""
    text: str = ""


class Position(LuaEmptyTableAsList):
    """A tile position in the game world."""

    x: float
    y: float


class BoundingBox(LuaEmptyTableAsList):
    """A rectangle in the game world, as a JSON ``left_top``/``right_bottom``."""

    left_top: Position = Position(x=0.0, y=0.0)
    right_bottom: Position = Position(x=0.0, y=0.0)


class Area(LuaEmptyTableAsList):
    """An input rectangle the mod reads as ``left_top`` and ``right_bottom``."""

    left_top: Position
    right_bottom: Position


class Fluid(LuaEmptyTableAsList):
    """One fluid in a fluid storage, from ``get_fluid``."""

    name: str = ""
    amount: float = 0.0
    temperature: float | None = None


class Ingredient(LuaEmptyTableAsList):
    """One recipe ingredient. The loose shape keeps extra prototype fields."""

    model_config = ConfigDict(extra="allow")

    type: str = ""
    name: str = ""
    amount: float = 0.0
    amount_min: float | None = None
    amount_max: float | None = None
    probability: float | None = None
    catalyst: bool | None = None


class Product(LuaEmptyTableAsList):
    """One recipe product. The loose shape keeps extra prototype fields."""

    model_config = ConfigDict(extra="allow")

    type: str = ""
    name: str = ""
    amount: float = 0.0
    amount_min: float | None = None
    amount_max: float | None = None
    probability: float | None = None


class BlueprintEntity(LuaEmptyTableAsList):
    """One entry of ``get_blueprint_entities()``. Extra fields are kept."""

    model_config = ConfigDict(extra="allow")

    entity_number: int = 0
    name: str = ""
    position: Position = Position(x=0.0, y=0.0)
    direction: int | None = None
    mirror: bool | None = None
    quality: str | None = None


class BlueprintTile(LuaEmptyTableAsList):
    """One entry of ``get_blueprint_tiles()``."""

    position: Position = Position(x=0.0, y=0.0)
    name: str = ""


class CraftingQueueItem(LuaEmptyTableAsList):
    """One item of the AI engineer's crafting queue."""

    index: int = 0
    recipe: str = ""
    count: int = 0
    prerequisite: bool = False
    quality: str | None = None


class PreflightChecks(LuaEmptyTableAsList):
    """
    Per-kind checks from ``preflight_action``.

    ``stock`` is a boolean for place and a count for pickup, so both shapes
    are kept optional.
    """

    idle: bool = False
    same_surface: bool = False
    reach: bool = False
    stock: bool | int = False
    placement: bool | None = None
    capacity: int | None = None
    insertable: bool | None = None


class WaitCondition(LuaEmptyTableAsList):
    """One wait condition of a schedule record. Extra fields are kept."""

    model_config = ConfigDict(extra="allow")

    type: str = ""
    compare_type: str | None = None
    ticks: int | None = None


class ScheduleRecord(LuaEmptyTableAsList):
    """One record of a train schedule, as read by ``get_records()``."""

    station: str | None = None
    rail: str | None = None
    rail_direction: int | None = None
    wait_conditions: list[WaitCondition] = Field(default_factory=list)
    temporary: bool = False
    created_by_interrupt: bool = False
    allows_unloading: bool = True


class TrainSchedule(LuaEmptyTableAsList):
    """
    A train schedule read from ``train.schedule``.

    Its current record index plus the records from ``get_records()``.
    """

    current: int = 0
    records: list[ScheduleRecord] = Field(default_factory=list)


class TrainRecord(LuaEmptyTableAsList):
    """One train listed by the ``trains`` operation."""

    id: int = 0
    state: int = 0
    manual_mode: bool = False
    speed: float = 0.0
    schedule: TrainSchedule = TrainSchedule()
    group: str = ""
    station: str | None = None
    carriages: list[Entity] = Field(default_factory=list)


class PlanComponentInput(LuaEmptyTableAsList):
    """One component supplied to ``create_plan``."""

    ref: str = ""
    position: Position = Position(x=0.0, y=0.0)
    direction: int = 0
    label: str | None = None


class InventoryStack(BaseModel):
    """One stack in a ``get_contents()`` list."""

    name: str = ""
    quality: str = "normal"
    count: int = 0


class PingResult(LuaEmptyTableAsList):
    """Response to the ``ping`` operation."""

    version: str = ""
    factorio_version: str = ""
    connected_players: int = 0
    capabilities: list[str] = Field(default_factory=list)


class QueueMessage(LuaEmptyTableAsList):
    """One pending message from the mod's queue, returned by ``poll``."""

    id: str = ""
    type: str = ""
    payload: dict[str, Any] = Field(default_factory=dict)


class CreateUserToken(LuaEmptyTableAsList):
    """Payload of a ``create_user_token`` queue message."""

    username: str = ""
    scopes: list[str] = Field(default_factory=list)


class ReturnUserTokenResult(LuaEmptyTableAsList):
    """Result of the internal-only ``return_user_token`` operation."""

    ok: bool = False


class PollResult(LuaEmptyTableAsList):
    """Response to the ``poll`` operation: ``ping`` plus pending messages."""

    version: str = ""
    factorio_version: str = ""
    connected_players: int = 0
    capabilities: list[str] = Field(default_factory=list)
    scopes: list[str] = Field(default_factory=list)
    messages: list[QueueMessage] = Field(default_factory=list)


class SurfaceInfo(LuaEmptyTableAsList):
    """One surface listed by the ``world`` operation."""

    name: str = ""
    index: int = 0
    platform: bool = False
    sandbox: bool = False


class PlayerInfo(LuaEmptyTableAsList):
    """One player listed by the ``world`` operation."""

    name: str = ""
    index: int = 0
    connected: bool = False
    surface: str = ""
    position: Position = Position(x=0.0, y=0.0)


class WorldResult(LuaEmptyTableAsList):
    """Response to the ``world`` operation."""

    surfaces: list[SurfaceInfo] = Field(default_factory=list)
    players: list[PlayerInfo] = Field(default_factory=list)
    forces: list[str] = Field(default_factory=list)
    game_speed: float = 0.0
    tick: int = 0


class InventorySlot(LuaEmptyTableAsList):
    """One inventory of an entity, as listed by ``lib.world.entity``."""

    name: str = ""
    index: int = 0
    slots: int = 0
    contents: list[InventoryStack] = Field(default_factory=list)


class RailConnection(LuaEmptyTableAsList):
    """One connected rail, as listed by ``lib.world.entity``."""

    unit_number: int | None = None
    name: str = ""
    position: Position = Position(x=0.0, y=0.0)
    rail_direction: int = 0
    rail_connection_direction: int = 0


class Entity(LuaEmptyTableAsList):
    """One entity, as serialized by ``lib.world.entity``."""

    name: str = ""
    type: str = ""
    unit_number: int | None = None
    position: Position = Position(x=0.0, y=0.0)
    surface: str = ""
    force: str = ""
    direction: int | None = None
    quality: str = ""
    status: int | None = None
    ghost_name: str | None = None
    amount: float | None = None
    station_name: str | None = None
    health: float | None = None
    recipe: str | None = None
    fluids: dict[str, float] = Field(default_factory=dict)
    electric_network_id: int | None = None
    energy: float | None = None
    inventories: list[InventorySlot] = Field(default_factory=list)
    rail_connections: list[RailConnection] = Field(default_factory=list)


class CompactGroup(LuaEmptyTableAsList):
    """One name's positions in a compact ``observe`` result."""

    name: str = ""
    positions: list[list[float]] = Field(default_factory=list)
    unit_numbers: list[int] | None = None


class ObserveResult(LuaEmptyTableAsList):
    """Response to the ``observe`` operation."""

    surface: str = ""
    entities: list[Entity] = Field(default_factory=list)
    groups: list[CompactGroup] = Field(default_factory=list)
    total: int = 0
    next_offset: int | None = None


class TransportLine(LuaEmptyTableAsList):
    """One transport line of an entity, as listed by ``inspect_flow``."""

    index: int = 0
    name: str | None = None
    contents: list[InventoryStack] = Field(default_factory=list)
    contents_total: int = 0
    contents_truncated: bool = False


class TransportInfo(LuaEmptyTableAsList):
    """Belt-lane data from the ``inspect_flow`` operation."""

    supported: bool = False
    total: int = 0
    lines: list[TransportLine] = Field(default_factory=list)
    truncated: bool = False


class FluidConnection(LuaEmptyTableAsList):
    """One pipe connection of a fluid storage, from ``inspect_flow``."""

    position: Position = Position(x=0.0, y=0.0)
    target_position: Position = Position(x=0.0, y=0.0)
    flow_direction: int = 0
    connection_type: int = 0
    connected: bool = False
    target: Entity | None = None
    target_fluidbox_index: int | None = None
    target_pipe_connection_index: int | None = None


class FluidStorage(LuaEmptyTableAsList):
    """One fluid storage of an entity, from ``inspect_flow``."""

    index: int = 0
    filter: str | None = None
    fluid: Fluid | None = None
    empty: bool = False
    connections_supported: bool = False
    connections: list[FluidConnection] = Field(default_factory=list)
    connections_total: int = 0
    connections_truncated: bool = False


class FluidsInfo(LuaEmptyTableAsList):
    """Fluid-port data from the ``inspect_flow`` operation."""

    supported: bool = False
    total: int = 0
    storages: list[FluidStorage] = Field(default_factory=list)
    truncated: bool = False


class UndergroundInfo(LuaEmptyTableAsList):
    """Underground-belt partner data from ``inspect_flow``."""

    supported: bool = False
    type: str | None = None
    paired: bool | None = None
    partner: Entity | None = None


class InspectFlowResult(LuaEmptyTableAsList):
    """Response to the ``inspect_flow`` operation."""

    tick: int = 0
    entity: Entity = Entity()
    transport: TransportInfo = TransportInfo()
    fluids: FluidsInfo = FluidsInfo()
    underground: UndergroundInfo = UndergroundInfo()


class PrototypeEntry(LuaEmptyTableAsList):
    """One prototype listed by the ``prototypes`` operation."""

    name: str = ""
    type: str | None = None
    collision_box: BoundingBox | None = None


class PrototypesResult(LuaEmptyTableAsList):
    """Response to the ``prototypes`` operation."""

    prototypes: list[PrototypeEntry] = Field(default_factory=list)
    total: int = 0
    next_offset: int | None = None


class RecipeEntry(LuaEmptyTableAsList):
    """One recipe listed by the ``recipes`` operation."""

    name: str = ""
    enabled: bool = False
    categories: list[str] = Field(default_factory=list)
    energy: float = 0.0
    ingredients: list[Ingredient] = Field(default_factory=list)
    products: list[Product] = Field(default_factory=list)


class RecipesResult(LuaEmptyTableAsList):
    """Response to the ``recipes`` operation."""

    recipes: list[RecipeEntry] = Field(default_factory=list)
    total: int = 0
    next_offset: int | None = None


class MinableResult(LuaEmptyTableAsList):
    """One mining yield in a ``game_reference`` entity entry."""

    name: str = ""
    count: float = 0.0


class EnergySource(LuaEmptyTableAsList):
    """An entity's energy source type and usage."""

    type: str | None = None
    usage: float | None = None


class ReferenceCost(LuaEmptyTableAsList):
    """A technology's research cost."""

    count: int | None = None
    ingredients: list[Any] = Field(default_factory=list)
    energy: float | None = None


class ReferenceEntry(LuaEmptyTableAsList):
    """One ``game_reference`` entry; only the fields for its kind are set."""

    name: str = ""
    type: str | None = None
    collision_box: BoundingBox | None = None
    mine_time: float | None = None
    minable: bool | None = None
    minable_results: list[MinableResult] | None = None
    crafting_speed: float | None = None
    module_slots: int | None = None
    pollution: float | None = None
    energy_source: EnergySource | None = None
    stack_size: int | None = None
    place_result: str | None = None
    ingredients: list[Ingredient] = Field(default_factory=list)
    products: list[Product] = Field(default_factory=list)
    energy: float | None = None
    categories: list[str] = Field(default_factory=list)
    cost: ReferenceCost | None = None
    prerequisites: list[str] = Field(default_factory=list)
    unlocks: list[str] = Field(default_factory=list)
    base_temperature: float | None = None
    heat_capacity: float | None = None
    flow: float | None = None
    tier: int | None = None
    category: str | None = None
    effect: dict[str, Any] | None = None
    level: int | None = None
    order: str | None = None
    gravity: float | None = None
    temperature: float | None = None
    surface_properties: dict[str, Any] | None = None


class GameReferenceResult(LuaEmptyTableAsList):
    """Response to the ``game_reference`` operation."""

    kind: str = ""
    entries: list[ReferenceEntry] = Field(default_factory=list)
    total: int = 0
    next_offset: int | None = None


class ResearchAvailableEntry(LuaEmptyTableAsList):
    """One researchable technology in ``research_status``."""

    name: str = ""
    cost: float = 0.0


class ResearchTrigger(LuaEmptyTableAsList):
    """One unresearched craft-item research trigger in ``research_status``."""

    name: str = ""
    item: str = ""
    need: int = 0
    done: int = 0
    researched: bool = False


class ResearchTechnology(LuaEmptyTableAsList):
    """One technology's detail in ``research_status``."""

    name: str = ""
    researched: bool = False
    enabled: bool = False
    cost: ReferenceCost | None = None
    prerequisites: list[str] = Field(default_factory=list)
    unlocks: list[str] = Field(default_factory=list)
    unmet: list[str] = Field(default_factory=list)
    trigger: ResearchTrigger | None = None


class ResearchStatusResult(LuaEmptyTableAsList):
    """Response to the ``research_status`` operation."""

    current: str | None = None
    progress: float = 0.0
    queue: list[str] = Field(default_factory=list)
    available: list[ResearchAvailableEntry] = Field(default_factory=list)
    triggers: list[ResearchTrigger] = Field(default_factory=list)
    technology: ResearchTechnology | None = None


class DamagedTile(LuaEmptyTableAsList):
    """One damaged tile on a space platform."""

    position: Position = Position(x=0.0, y=0.0)
    damage: float = 0.0


class PlatformEntry(LuaEmptyTableAsList):
    """One space platform in ``list_platforms``."""

    name: str = ""
    state: str | None = None
    position: Position | None = None
    speed: float | None = None
    damage: list[DamagedTile] = Field(default_factory=list)
    hub_stocks: list[InventoryStack] = Field(default_factory=list)
    unit_number: int | None = None
    surface_index: int = 0


class PlatformsResult(LuaEmptyTableAsList):
    """Response to the ``list_platforms`` operation."""

    platforms: list[PlatformEntry] = Field(default_factory=list)
    total: int = 0


class ProductionStatsResult(LuaEmptyTableAsList):
    """Response to the ``production_stats`` operation."""

    item: str = ""
    surface: str = ""
    produced: int = 0
    consumed: int = 0
    tick: int = 0
    window: str | int | None = None
    window_ticks: int | None = None
    baseline_tick: int | None = None
    delta_produced: int | None = None
    delta_consumed: int | None = None
    deficit: bool | None = None


class PlanBlocker(LuaEmptyTableAsList):
    """One blocker in a production plan."""

    code: str = ""
    what: str = ""
    text: str = ""


class PlanMachines(LuaEmptyTableAsList):
    """Machine estimate for one plan node."""

    name: str = ""
    per_minute: float = 0.0
    count: int = 0
    alternatives: list[str] = Field(default_factory=list)


class PlanNode(LuaEmptyTableAsList):
    """One node of a production plan's dependency tree."""

    item: str = ""
    rate: float = 0.0
    blockers: list[PlanBlocker] = Field(default_factory=list)
    warnings: list[str] = Field(default_factory=list)
    source: str | None = None
    resource: str | None = None
    recipe: str | None = None
    category: str | None = None
    per_craft: float | None = None
    handcraftable: bool | None = None
    machines: PlanMachines | None = None
    ingredients: list[PlanNode] = Field(default_factory=list)


PlanNode.model_rebuild()


class PlanProductionResult(LuaEmptyTableAsList):
    """Response to the ``plan_production`` operation."""

    item: str = ""
    rate: float = 0.0
    tree: PlanNode = PlanNode()
    research: list[str] = Field(default_factory=list)
    blockers: list[PlanBlocker] = Field(default_factory=list)
    warnings: list[str] = Field(default_factory=list)
    feasible: bool = False


class AttentionSummary(LuaEmptyTableAsList):
    """Aggregate counts from the ``attention`` operation."""

    by_type: dict[str, int] = Field(default_factory=dict)
    by_status: dict[str, int] = Field(default_factory=dict)


class AttentionEntry(LuaEmptyTableAsList):
    """One entity needing action, from the ``attention`` operation."""

    name: str = ""
    type: str = ""
    unit_number: int | None = None
    position: Position = Position(x=0.0, y=0.0)
    status: str = ""
    need: str = ""
    marked: bool | None = None


class PowerInfo(LuaEmptyTableAsList):
    """Power-grid health from the ``attention`` operation."""

    has_grid: bool = False
    generators: dict[str, int] = Field(default_factory=dict)
    machines_no_power: int = 0
    machines_low_power: int = 0


class AttentionResearch(LuaEmptyTableAsList):
    """Research state from the ``attention`` operation."""

    current: str | None = None
    progress: float = 0.0
    queued: int = 0
    queueable: list[AttentionQueueable] = Field(default_factory=list)
    labs: int = 0


class AttentionQueueable(LuaEmptyTableAsList):
    """One queueable technology in an initiative ``attention`` result."""

    name: str = ""
    cost: int = 0


class AttentionBuildableGhost(LuaEmptyTableAsList):
    """One buildable ghost in an initiative ``attention`` result."""

    name: str = ""
    position: Position = Position(x=0.0, y=0.0)
    surface: str = ""


class AttentionResult(LuaEmptyTableAsList):
    """Response to the ``attention`` operation."""

    surface: str = ""
    force: str = ""
    scanned: int = 0
    capped: bool = False
    machines_total: int = 0
    summary: AttentionSummary = AttentionSummary()
    attention: list[AttentionEntry] = Field(default_factory=list)
    attention_total: int = 0
    power: PowerInfo = PowerInfo()
    research: AttentionResearch = AttentionResearch()
    phase: int = 0
    ghosts: int = 0
    deconstruction: int = 0
    tick: int = 0
    buildable_ghosts: list[AttentionBuildableGhost] = Field(default_factory=list)


class BlueprintStation(LuaEmptyTableAsList):
    """One station inside a blueprint, from ``blueprint_inspect``."""

    name: str = ""
    position: Position = Position(x=0.0, y=0.0)
    direction: int = 0


class BlueprintRecord(LuaEmptyTableAsList):
    """One blueprint or book record, as listed by ``lib.blueprints``."""

    ref: str = ""
    label: str | None = None
    kind: str = ""
    entity_count: int | None = None
    cost: list[InventoryStack] | None = None
    snap_to_grid: int | None = None
    counts: dict[str, int] = Field(default_factory=dict)
    stations: list[BlueprintStation] = Field(default_factory=list)
    bounds: BoundingBox | None = None
    entities: list[BlueprintEntity] = Field(default_factory=list)
    tiles: list[BlueprintTile] = Field(default_factory=list)
    captured_entities: int | None = None


class BlueprintCatalogResult(LuaEmptyTableAsList):
    """Response to the ``blueprint_catalog`` operation."""

    blueprints: list[BlueprintRecord] = Field(default_factory=list)
    total: int = 0
    next_offset: int | None = None


class BlueprintExportResult(LuaEmptyTableAsList):
    """Response to the ``blueprint_export`` operation."""

    data: str = ""


class BlueprintInspectResult(BlueprintRecord):
    """Response to the ``blueprint_inspect`` operation."""


class Site(LuaEmptyTableAsList):
    """One candidate footprint from ``find_sites``."""

    position: Position = Position(x=0.0, y=0.0)
    bounds: BoundingBox = BoundingBox()
    trees: int = 0
    resources: int = 0


class FindSitesResult(LuaEmptyTableAsList):
    """Response to the ``find_sites`` operation."""

    sites: list[Site] = Field(default_factory=list)
    scanned: int = 0
    total_grid_points: int = 0
    next_offset: int | None = None
    note: str = ""


class PlanComponent(LuaEmptyTableAsList):
    """One component of a construction plan."""

    ref: str = ""
    source_ref: str = ""
    position: Position = Position(x=0.0, y=0.0)
    direction: int = 0
    bounds: BoundingBox = BoundingBox()
    entity_count: int = 0
    label: str = ""


class PlanResult(LuaEmptyTableAsList):
    """Response to ``plan_create`` and ``plan_inspect``."""

    id: str = ""
    label: str = ""
    status: str = ""
    surface: str = ""
    force: str = ""
    components: list[PlanComponent] = Field(default_factory=list)
    applied_tick: int | None = None
    created_ghosts: int | None = None


class PlanPreviewResult(LuaEmptyTableAsList):
    """Response to the ``plan_preview`` operation."""

    plan_id: str = ""
    status: str = ""
    created_ghosts: int = 0
    note: str = ""


class PlanApplyResult(LuaEmptyTableAsList):
    """Response to the ``plan_apply`` operation."""

    plan_id: str = ""
    status: str = ""
    created_ghosts: int = 0
    note: str | None = None


class CameraShotResult(LuaEmptyTableAsList):
    """Response to the ``camera_shot`` operation."""

    status: str = ""
    tick: int = 0


class MoveToResult(LuaEmptyTableAsList):
    """Response to the ``move_to`` operation."""

    action_id: str = ""
    status: str = ""


class CraftResult(LuaEmptyTableAsList):
    """Response to the ``craft`` operation."""

    action_id: str = ""
    queued: int = 0


class ShootAtResult(LuaEmptyTableAsList):
    """Response to the ``shoot_at`` operation."""

    action_id: str = ""
    status: str = ""


class MoveProgress(LuaEmptyTableAsList):
    """Movement progress inside an ``action_status`` response."""

    phase: str = ""
    waypoint_index: int = 0
    waypoint_count: int = 0
    waypoint: Position | None = None
    last_progress_tick: int = 0
    reason_code: str | None = None


class ActionStatusResult(LuaEmptyTableAsList):
    """Response to the ``action_status`` operation."""

    action_id: str | None = None
    type: str | None = None
    status: str = ""
    detail: str | None = None
    started_tick: int | None = None
    finished_tick: int | None = None
    progress: MoveProgress | None = None


class CancelActionResult(LuaEmptyTableAsList):
    """Response to the ``cancel_action`` operation."""

    status: str = ""


class AgentAction(LuaEmptyTableAsList):
    """The AI engineer's current or last action, in ``player_status``."""

    id: str = ""
    type: str = ""
    status: str = ""
    detail: str | None = None


class EquipmentEntry(LuaEmptyTableAsList):
    """One occupied equipment-grid slot in ``get_player_status``."""

    name: str = ""
    quality: str | None = None
    energy: float | None = None
    shape: dict[str, int] | None = None
    position: Position | None = None


class AlertExample(LuaEmptyTableAsList):
    """One example alert of a type in ``get_player_status``."""

    entity: str | None = None
    position: Position | None = None
    tick: int = 0


class AlertGroup(LuaEmptyTableAsList):
    """Alerts grouped by type in ``get_player_status``."""

    type: str = ""
    count: int = 0
    example: AlertExample = AlertExample()


class PlayerAttributes(LuaEmptyTableAsList):
    """Research-modifiable attributes in ``get_player_status``."""

    crafting_speed_modifier: float | None = None
    mining_speed_modifier: float | None = None
    running_speed_modifier: float | None = None
    crafting_speed: float | None = None
    health_bonus: float | None = None
    reach_distance_bonus: float | None = None
    resource_reach_distance_bonus: float | None = None
    build_distance_bonus: float | None = None
    item_pickup_distance_bonus: float | None = None
    item_drop_distance_bonus: float | None = None
    loot_pickup_distance_bonus: float | None = None
    inventory_slots_bonus: float | None = None
    trash_slot_count: float | None = None


class PlayerStatusResult(LuaEmptyTableAsList):
    """Response to the ``player_status`` operation."""

    unit_number: int = 0
    surface: str = ""
    position: Position = Position(x=0.0, y=0.0)
    name_tag: str = ""
    color: dict[str, float] = Field(default_factory=dict)  # RGBA channels
    health: float = 0.0
    inventory: list[InventoryStack] = Field(default_factory=list)
    crafting_queue: list[CraftingQueueItem] = Field(default_factory=list)
    armor: list[InventoryStack] | None = None
    equipment: list[EquipmentEntry] | None = None
    guns: list[InventoryStack] | None = None
    ammo: list[InventoryStack] | None = None
    alerts: list[AlertGroup] = Field(default_factory=list)
    attributes: PlayerAttributes = PlayerAttributes()
    action: AgentAction | None = None
    last_action: AgentAction | None = None


class RespawnPlayerResult(LuaEmptyTableAsList):
    """Response to the ``respawn_player`` operation."""

    respawned: bool = False
    unit_number: int = 0
    surface: str = ""
    position: Position = Position(x=0.0, y=0.0)


class RenamePlayerResult(LuaEmptyTableAsList):
    """Response to the ``rename_player`` operation."""

    name: str = ""


class SetPlayerColorResult(LuaEmptyTableAsList):
    """Response to the ``set_player_color`` operation."""

    color: dict[str, int] = Field(default_factory=dict)


class ConfigureEntityResult(LuaEmptyTableAsList):
    """Response to the ``configure_entity`` operation."""

    name: str = ""
    position: Position = Position(x=0.0, y=0.0)
    direction: int = 0


class MineEntityResult(LuaEmptyTableAsList):
    """Response to the ``mine_entity`` operation."""

    action_id: str = ""
    status: str = ""


class DeconstructEntityResult(LuaEmptyTableAsList):
    """Response to the ``deconstruct_entity`` operation."""

    action_id: str = ""
    status: str = ""
    marked_for_deconstruction: bool = False


class StandCandidate(LuaEmptyTableAsList):
    """A candidate standing position from ``preflight_action``."""

    position: Position = Position(x=0.0, y=0.0)
    standable: bool = False
    in_reach: bool = False
    reach_is_estimate: bool = False
    path_checked: bool = False


class PreflightResult(LuaEmptyTableAsList):
    """Response to the ``preflight_action`` operation."""

    can_now: bool = False
    reason: str = ""
    tick: int = 0
    surface: str = ""
    checks: PreflightChecks = PreflightChecks()
    transferable: int | None = None
    partial: bool | None = None
    capacity_is_estimate: bool | None = None
    candidate: StandCandidate | None = None


class PlaceEntityResult(LuaEmptyTableAsList):
    """Response to the ``place_entity`` operation."""

    unit_number: int = 0
    name: str = ""
    position: Position = Position(x=0.0, y=0.0)
    quality: str = ""


class TransferItemsResult(LuaEmptyTableAsList):
    """Response to the ``transfer_items`` operation."""

    transferred: int = 0
    source_count: int = 0
    destination_count: int = 0


class ResearchResult(LuaEmptyTableAsList):
    """Response to the ``research`` operation."""

    current: str | None = None
    progress: float = 0.0
    available: list[str] = Field(default_factory=list)


class TrainsResult(LuaEmptyTableAsList):
    """Response to the ``trains`` operation."""

    trains: list[TrainRecord] = Field(default_factory=list)


class ActiveModEntry(LuaEmptyTableAsList):
    """One entry of ``active_mods`` in ``server_status``."""

    name: str = ""
    version: str = ""


class ServerStatusResult(LuaEmptyTableAsList):
    """Response to the ``server_status`` operation."""

    tick: int = 0
    tick_paused: bool = False
    speed: float = 0.0
    connected_players: int = 0
    total_players: int = 0
    factorio_version: str = ""
    active_mods: list[ActiveModEntry] = Field(default_factory=list)
    save_name: str | None = None
    difficulty: int | None = None
    spoil_time_modifier: float | None = None
    technology_price_multiplier: float | None = None
    evolution: float | None = None


class PerformanceMetricsResult(LuaEmptyTableAsList):
    """Response to the ``performance_metrics`` operation."""

    ups: float | None = None
    game_speed: float = 0.0
    tick_paused: bool = False
    tick: int = 0


class SurfaceChunkEntry(LuaEmptyTableAsList):
    """One surface in ``memory_metrics``."""

    name: str = ""
    loaded_chunks: int | None = None


class ForceResearchEntry(LuaEmptyTableAsList):
    """One force in ``memory_metrics``."""

    name: str = ""
    research_queue_length: int = 0


class MemoryMetricsResult(LuaEmptyTableAsList):
    """Response to the ``memory_metrics`` operation."""

    connected_players: int = 0
    surfaces: list[SurfaceChunkEntry] = Field(default_factory=list)
    forces: list[ForceResearchEntry] = Field(default_factory=list)
    host_rss_bytes: int | None = None


class EntityTypeCount(LuaEmptyTableAsList):
    """One ranked type or force in an ``entity_metrics`` census."""

    name: str = ""
    count: int = 0


class SurfaceCensus(LuaEmptyTableAsList):
    """One surface's entity census in ``entity_metrics``."""

    name: str = ""
    total: int = 0
    top_types: list[EntityTypeCount] = Field(default_factory=list)
    top_forces: list[EntityTypeCount] = Field(default_factory=list)


class EntityMetricsResult(LuaEmptyTableAsList):
    """Response to the ``entity_metrics`` operation."""

    surfaces: list[SurfaceCensus] = Field(default_factory=list)


class HealthCheck(LuaEmptyTableAsList):
    """One check in a ``health`` report."""

    name: str = ""
    passed: bool = False
    detail: str | None = None


class HealthResult(LuaEmptyTableAsList):
    """Response to the ``health`` operation."""

    passed: int = 0
    failed: int = 0
    total: int = 0
    factorio_version: str = ""
    checks: list[HealthCheck] = Field(default_factory=list)


class ExecuteCommandResult(LuaEmptyTableAsList):
    """Response to the ``execute_command`` operation."""

    ok: bool = False
    error: str | None = None


class SetGameSpeedResult(LuaEmptyTableAsList):
    """Response to the ``set_game_speed`` operation."""

    speed: float = 0.0
    error: str | None = None


class SetTickPausedResult(LuaEmptyTableAsList):
    """Response to the ``set_tick_paused`` operation."""

    tick_paused: bool = False
    error: str | None = None


class SaveGameResult(LuaEmptyTableAsList):
    """Response to the ``save_game`` operation."""

    ok: bool = False


class ConversationPollMessage(LuaEmptyTableAsList):
    """One pending message in a ``conversation_poll`` result."""

    id: int = 0
    player: str = ""
    agent: str = ""
    state: str = ""
    tick: int = 0


class ConversationPollResult(LuaEmptyTableAsList):
    """Response to the ``conversation_poll`` operation."""

    messages: list[ConversationPollMessage] = Field(default_factory=list)


class ConversationHistoryEntry(LuaEmptyTableAsList):
    """One answered Q&A pair in a ``conversation_claim`` result."""

    player: str = ""
    agent: str = ""
    question: str = ""
    reply: str = ""


class ConversationAction(LuaEmptyTableAsList):
    """The engineer's current action in a ``conversation_claim`` snapshot."""

    type: str = ""
    status: str = ""


class ConversationEngineer(LuaEmptyTableAsList):
    """The engineer in a ``conversation_claim`` snapshot."""

    position: Position = Position(x=0.0, y=0.0)
    surface: str = ""
    health: float = 0.0
    inventory: list[InventoryStack] = Field(default_factory=list)
    action: ConversationAction | None = None


class ConversationGhost(LuaEmptyTableAsList):
    """One ghost near a connected player in a ``conversation_claim`` snapshot."""

    name: str = ""
    position: Position = Position(x=0.0, y=0.0)
    surface: str = ""


class ConversationGhostSample(LuaEmptyTableAsList):
    """Ghost counts and a sample in a ``conversation_claim`` snapshot."""

    count: int = 0
    sample: list[ConversationGhost] = Field(default_factory=list)


class ConversationRequester(LuaEmptyTableAsList):
    """The asking player in a ``conversation_claim`` snapshot."""

    position: Position = Position(x=0.0, y=0.0)
    surface: str = ""
    force: str = ""


class ConversationNearby(LuaEmptyTableAsList):
    """One nearby structure in a ``conversation_claim`` snapshot."""

    name: str = ""
    position: Position = Position(x=0.0, y=0.0)
    force: str = ""
    built_by_synthetic: bool | None = None


class ConversationSnapshot(LuaEmptyTableAsList):
    """The read-only game picture in a ``conversation_claim`` result."""

    tick: int = 0
    connected_players: int = 0
    engineer: ConversationEngineer | None = None
    base: AttentionResult | None = None
    ghosts_near_players: ConversationGhostSample = ConversationGhostSample()
    requester: ConversationRequester | None = None
    nearby: list[ConversationNearby] = Field(default_factory=list)
    research_available: list[str] = Field(default_factory=list)


class ConversationClaimResult(LuaEmptyTableAsList):
    """Response to the ``conversation_claim`` operation."""

    id: int = 0
    player: str = ""
    agent: str = ""
    text: str = ""
    history: list[ConversationHistoryEntry] = Field(default_factory=list)
    context: ConversationSnapshot = ConversationSnapshot()


class ConversationOkResult(LuaEmptyTableAsList):
    """Response to the conversation operations."""

    ok: bool = False
    already: bool | None = None


class EntityInventoryResult(LuaEmptyTableAsList):
    """Response to the ``entity_inventory`` operation."""

    contents: list[InventoryStack] = Field(default_factory=list)
    slots: int = 0
    empty_slots: int = 0
    bar: int = 0
    free_slots: int = 0


class SnapshotResult(LuaEmptyTableAsList):
    """Response to ``snapshot_create``: one stored snapshot."""

    id: int = 0
    label: str = ""
    kind: str = ""
    tick: int = 0
    config: dict[str, Any] = Field(default_factory=dict)
    entities: dict[str, dict[str, int]] = Field(default_factory=dict)
    researched: list[str] = Field(default_factory=list)
    produced: dict[str, dict[str, float]] = Field(default_factory=dict)
    consumed: dict[str, dict[str, float]] = Field(default_factory=dict)


class SnapshotSummary(LuaEmptyTableAsList):
    """One entry in ``snapshot_list``."""

    id: int = 0
    label: str = ""
    kind: str = ""
    tick: int = 0


class SnapshotListResult(LuaEmptyTableAsList):
    """Response to ``snapshot_list``: stored summaries, newest first."""

    snapshots: list[SnapshotSummary] = Field(default_factory=list)


class TopProduced(LuaEmptyTableAsList):
    """One top-produced entry in a diff."""

    surface: str = ""
    name: str = ""
    amount: float = 0.0
    per_min: float = 0.0


class SnapshotDiffResult(LuaEmptyTableAsList):
    """Response to ``snapshot_diff``."""

    from_id: int = 0
    to_id: int = 0
    tick_delta: int = 0
    minutes_elapsed: float = 0.0
    entities_added: dict[str, dict[str, int]] = Field(default_factory=dict)
    entities_removed: dict[str, dict[str, int]] = Field(default_factory=dict)
    research_completed: list[str] = Field(default_factory=list)
    top_produced: list[TopProduced] = Field(default_factory=list)


class DiagnosticsResult(LuaEmptyTableAsList):
    """Response to a diagnostics operation: worst-first entries."""

    surface: str = ""
    tick: int = 0
    networks: list[dict[str, Any]] = Field(default_factory=list)
    starved: list[dict[str, Any]] = Field(default_factory=list)
    total_produced_kw: float = 0.0
    total_consumed_kw: float = 0.0
    center: dict[str, Any] = Field(default_factory=dict)
    radius: float = 0.0
    total: int = 0
    counts: list[dict[str, Any]] = Field(default_factory=list)
    nearest: list[dict[str, Any]] = Field(default_factory=list)
    pollution_reaching: float = 0.0
    smoke: int = 0
    spores: int = 0
    chunks: list[dict[str, Any]] = Field(default_factory=list)
    polluters: list[dict[str, Any]] = Field(default_factory=list)
    defenses: list[dict[str, Any]] = Field(default_factory=list)
    stuck: list[dict[str, Any]] = Field(default_factory=list)
    inserters: list[dict[str, Any]] = Field(default_factory=list)
    belts: list[dict[str, Any]] = Field(default_factory=list)
    fluids: list[dict[str, Any]] = Field(default_factory=list)
    patches: list[dict[str, Any]] = Field(default_factory=list)
    trains: list[dict[str, Any]] = Field(default_factory=list)
    problems: list[dict[str, Any]] = Field(default_factory=list)
    power: dict[str, Any] = Field(default_factory=dict)
    item: str | None = None
    item_across: list[dict[str, Any]] = Field(default_factory=list)


class FluidPortsResult(LuaEmptyTableAsList):
    """Response to ``fluid_ports``."""

    recipe: str = ""
    machine: str = ""
    inputs: list[dict[str, Any]] = Field(default_factory=list)
    outputs: list[dict[str, Any]] = Field(default_factory=list)
    connections: list[dict[str, Any]] = Field(default_factory=list)
    category: str = ""


class ChemicalCellResult(LuaEmptyTableAsList):
    """Response to a chemical cell operation."""

    id: int = 0
    recipe: str = ""
    machine: str = ""
    product: str = ""
    rate: float = 0.0
    machines: int = 0
    byproducts: list[dict[str, Any]] = Field(default_factory=list)
    tick: int = 0
    cell_id: int = 0
    trial_id: int = 0
    ready: bool = False
    placements: list[dict[str, Any]] = Field(default_factory=list)


class ChemicalCellTestResult(LuaEmptyTableAsList):
    """Response to ``test_chemical_cell``."""

    cell_id: int = 0
    seconds: float = 0.0
    ok: bool = False
    issues: list[str] = Field(default_factory=list)


class RegionResult(LuaEmptyTableAsList):
    """Response to a region operation."""

    name: str = ""
    area: list[float] = Field(default_factory=list)
    targets: dict[str, float] = Field(default_factory=dict)
    tick: int = 0
    counts: dict[str, int] = Field(default_factory=dict)
    production: dict[str, float] = Field(default_factory=dict)
    region: str = ""
    recipe: str = ""
    clues: list[str] = Field(default_factory=list)
    start: dict[str, float] = Field(default_factory=dict)
    end: dict[str, float] = Field(default_factory=dict)
    distance: float = 0.0
    exit_direction: int = 0


class WorldMemoryResult(LuaEmptyTableAsList):
    """Response to ``world_memory``."""

    memory: dict[str, Any] = Field(default_factory=dict)
    key: str = ""
    value: Any = None


class WorldOverviewResult(LuaEmptyTableAsList):
    """Response to ``world_overview`` / ``events_since``."""

    regions: list[RegionResult] = Field(default_factory=list)
    tick: int = 0
    event_count: int = 0
    events: list[dict[str, Any]] = Field(default_factory=list)


class ProductionLineResult(LuaEmptyTableAsList):
    """Response to a production line operation."""

    id: int = 0
    recipe: str = ""
    plan_id: int = 0
    tick: int = 0
    line_id: int = 0
    seconds: float = 0.0
    trial_id: int = 0
    ok: bool = False
    ready: bool = False
    offset: dict[str, float] = Field(default_factory=dict)


class FindRecipeEntry(LuaEmptyTableAsList):
    """One recipe found by ``find_recipes``."""

    name: str = ""
    enabled: bool = False
    categories: list[str] = Field(default_factory=list)
    energy: float = 0.0
    ingredients: list[Ingredient] = Field(default_factory=list)
    products: list[Product] = Field(default_factory=list)


class FindRecipesResult(LuaEmptyTableAsList):
    """Response to the ``find_recipes`` operation."""

    recipes: list[FindRecipeEntry] = Field(default_factory=list)
    total: int = 0
    next_offset: int | None = None


class MachineEntry(LuaEmptyTableAsList):
    """One machine that can run a recipe."""

    name: str = ""
    crafting_speed: float = 0.0
    module_slots: int = 0
    researched: bool = False
    category: str = ""


class RecipeMachinesResult(LuaEmptyTableAsList):
    """Response to the ``recipe_machines`` operation."""

    recipe: str = ""
    category: str | None = None
    machines: list[MachineEntry] = Field(default_factory=list)


class RateEntry(LuaEmptyTableAsList):
    """One ingredient or product with its per-minute rate."""

    name: str = ""
    type: str = ""
    count: float = 0.0
    per_minute: float = 0.0


class RecipeDetailsResult(LuaEmptyTableAsList):
    """Response to the ``recipe_details`` operation."""

    name: str = ""
    enabled: bool = False
    categories: list[str] = Field(default_factory=list)
    energy: float = 0.0
    main_product: str | None = None
    hidden: bool = False
    requester: bool = False
    ingredients: list[RateEntry] = Field(default_factory=list)
    products: list[RateEntry] = Field(default_factory=list)


class ProductionSampleResult(LuaEmptyTableAsList):
    """Response to the ``production_sample`` operation."""

    item: str = ""
    surface: str = ""
    produced: int = 0
    consumed: int = 0
    window_ticks: int = 0
    baseline_tick: int | None = None
    tick: int = 0


class BeltSegment(LuaEmptyTableAsList):
    """One belt segment of a ``belt_route`` result."""

    position: Position = Position(x=0.0, y=0.0)


class BeltGap(LuaEmptyTableAsList):
    """One gap in a ``belt_route`` result."""

    position: Position = Position(x=0.0, y=0.0)
    size: float = 0.0
    type: str = ""


class BeltRouteResult(LuaEmptyTableAsList):
    """Response to the ``belt_route`` operation."""

    from_position: Position = Position(x=0.0, y=0.0)
    to_position: Position = Position(x=0.0, y=0.0)
    length: float = 0.0
    segments: list[BeltSegment] = Field(default_factory=list)
    gaps: list[BeltGap] = Field(default_factory=list)


class JobResult(LuaEmptyTableAsList):
    """Response to a blueprint job operation."""

    id: int = 0
    kind: str = ""
    state: str = ""
    name: str = ""
    ref: str = ""


class JobInspectResult(LuaEmptyTableAsList):
    """Response to the ``inspect_job`` operation."""

    id: int = 0
    kind: str = ""
    state: str = ""
    tick: int = 0
    steps: list[str] = Field(default_factory=list)
    errors: list[str] = Field(default_factory=list)


class FactoryHistoryEntry(LuaEmptyTableAsList):
    """One job in ``factory_history``."""

    id: int = 0
    kind: str = ""
    state: str = ""
    tick: int = 0


class FactoryHistoryResult(LuaEmptyTableAsList):
    """Response to the ``factory_history`` operation."""

    jobs: list[FactoryHistoryEntry] = Field(default_factory=list)


class ChatResult(LuaEmptyTableAsList):
    """Response to ``chat_announce`` / ``chat_say``."""

    ok: bool = False
    text: str = ""
    player: str | None = None


class VisionResult(LuaEmptyTableAsList):
    """Response to the ``vision`` operation."""

    size: int = 0
    center: Position | None = None
    rows: list[str] = Field(default_factory=list)
