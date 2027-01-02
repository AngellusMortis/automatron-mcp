-- FactorioTest mod tests: operations are the contract, invoked directly
-- through the remote interface, so no RCON and no Python. Headless mode
-- loads a lab-tile save, so only buildable tiles are available; tests set
-- up their own entities and never touch the map beyond that.
-- luassert (load_luassert = true) replaces the global assert with its
-- extended form, so assert.are.* and assert.is.* work here.

-- each file registers its own describes; load them in order.
require("test.test_ping")
require("test.test_queue")
require("test.test_agent")
require("test.test_world")
require("test.test_move_to")
require("test.test_mine_entity")
require("test.test_craft")
require("test.test_place_entity")
require("test.test_transfer_items")
require("test.test_configure_entity")
require("test.test_cache")
require("test.test_blueprints")
require("test.test_agent_actions")
require("test.test_attention")
require("test.test_planner")
require("test.test_nameplate")
require("test.test_metrics")
require("test.test_control")
require("test.test_scopes")
require("test.test_health")
require("test.test_conversation")
require("test.test_automatron")
require("test.test_locale")
require("test.test_token_settings")
require("test.test_token")
require("test.test_snapshots")
require("test.test_diagnostics")
require("test.test_chat")
require("test.test_chemistry")
require("test.test_regions")
require("test.test_vision")
require("test.test_recipes")
require("test.test_reference")
require("test.test_research")
require("test.test_platforms")
require("test.test_jobs")
