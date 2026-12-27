# Entity Statuses

`LuaEntity.status` is a `defines.entity_status` value: a number, or `nil` for
entities that have no status. Entity records carry it as `status`, and
[`observe`](../mcp/tools.md#observe) accepts a `statuses` filter of status
names (snake_case, as listed below).

The list is the `defines.entity_status` enum from Factorio 2.1.28. It is not
the `EntityStatus` prototype alias used by `ContainerPrototype::default_status`:
that alias has 73 entries and differs in `no-food`, `none` and
`waiting-for-rocket-to-arrive` (singular).

## General, power and energy

| Status | Meaning |
| ------ | ------- |
| `normal` | Healthy, no issue. |
| `working` | Actively working (crafting machines, drills, and similar). |
| `no_power` | No power. |
| `low_power` | Running low on power. |
| `not_plugged_in_electric_network` | Generators and solar panels not plugged in. |
| `charging` | Accumulator charging. |
| `discharging` | Accumulator discharging. |
| `fully_charged` | Accumulator fully charged. |
| `recharging_after_power_outage` | Roboport recharging after a power outage. |
| `no_fuel` | Burner energy source out of fuel. |
| `low_temperature` | Heat energy source running cold. |
| `disabled` | Constant combinator turned off in the GUI, or an inserter disabled. |
| `disabled_by_script` | Disabled by a script. |
| `disabled_by_control_behavior` | Disabled by control behavior. |
| `opened_by_circuit_network` | Power switch opened by the circuit network. |
| `closed_by_circuit_network` | Power switch closed by the circuit network. |
| `networks_connected` | Power switch networks connected. |
| `networks_disconnected` | Power switch networks disconnected. |
| `no_modules_to_transmit` | Beacon has no modules to transmit. |
| `frozen` | Entity frozen. |
| `paused` | Entity paused. |
| `broken` | Only set through `ContainerPrototype::default_status`. |
| `armed` | Land mine armed. |
| `marked_for_deconstruction` | Entity marked for deconstruction. |

## Crafting, mining and fluids

| Status | Meaning |
| ------ | ------- |
| `no_recipe` | Assembling machine with no recipe set. |
| `recipe_not_researched` | Recipe not researched yet. |
| `recipe_is_parameter` | Recipe is a parameter. |
| `no_ingredients` | Furnace with no ingredients. |
| `fluid_ingredient_shortage` | Crafting machine missing a fluid ingredient. |
| `item_ingredient_shortage` | Crafting machine missing an item ingredient. |
| `full_output` | Output full: crafting machines, boilers, burner energy sources, reactors. |
| `full_burnt_result_output` | Burner energy source with a full burnt-result inventory. |
| `no_minable_resources` | Mining drill with no resources left. |
| `missing_required_fluid` | Mining drill missing its mining fluid. |
| `no_input_fluid` | Boiler, fluid turret or fluid energy source with no fluid. |
| `low_input_fluid` | Boiler or fluid turret about to run out of fluid. |
| `input_fluid_too_cold` | Input fluid too cold. |
| `input_fluid_too_hot` | Input fluid too hot. |
| `pipeline_overextended` | Pipe, pipe to ground or storage tank overextended. |
| `not_enough_space_in_output` | Agricultural tower with no room in its output. |

## Inserters, logistics and trains

| Status | Meaning |
| ------ | ------- |
| `waiting_for_source_items` | Inserter waiting for source items. |
| `waiting_for_space_in_destination` | Inserter, mining drill or crafting machine waiting for space. |
| `waiting_for_target_to_be_built` | Inserter targeting an entity ghost. |
| `waiting_for_train` | Inserter targeting rails, waiting for a train. |
| `waiting_for_more_items` | Inserter with `wait_for_full_hand` waiting for more items. |
| `no_filter` | Filter inserter with no filter set. |
| `waiting_at_stop` | Train waiting at a stop. |
| `waiting_for_upgrade` | Train waiting for an upgrade. |
| `destination_stop_full` | Train destination stop is full. |
| `no_path` | Train or space platform hub with no path. |
| `not_connected_to_rail` | Rail signal not connected to rail. |
| `cant_divide_segments` | Rail signal cannot divide segments. |
| `out_of_logistic_network` | Logistic container out of the logistic network. |

## Labs and research

| Status | Meaning |
| ------ | ------- |
| `no_research_in_progress` | Lab with no research in progress. |
| `missing_science_packs` | Lab missing science packs. |

## Rocket and space platform

| Status | Meaning |
| ------ | ------- |
| `preparing_rocket_for_launch` | Rocket silo preparing a rocket. |
| `waiting_to_launch_rocket` | Rocket silo waiting to launch. |
| `launching_rocket` | Rocket silo launching a rocket. |
| `waiting_for_space_in_platform_hub` | Rocket silo waiting for space in the platform hub. |
| `waiting_in_orbit` | Space platform hub waiting in orbit. |
| `waiting_for_rockets_to_arrive` | Space platform hub waiting for rockets to arrive. |
| `waiting_to_clear_drop_slots` | Space platform hub waiting to clear drop slots. |
| `not_enough_thrust` | Space platform hub with not enough thrust. |
| `on_the_way` | Space platform hub on the way. |
| `not_connected_to_hub_or_pad` | Cargo bay not connected to a hub or pad. |
| `thrust_not_required` | Thruster with thrust not required. |
| `computing_navigation` | Asteroid collector computing navigation. |
| `too_far_from_pad_to_unload` | Cargo bay too far from the pad to unload. |
| `hatches_blocked_by_elevated_rail` | Cargo bay hatches blocked by elevated rail. |

## Agriculture

| Status | Meaning |
| ------ | ------- |
| `no_spot_seedable_by_inputs` | Agricultural tower with no seedable spot for its inputs. |
| `waiting_for_plants_to_grow` | Agricultural tower waiting for plants to grow. |

## Misc

| Status | Meaning |
| ------ | ------- |
| `ghost` | Entity ghost. |
| `turned_off_during_daytime` | Lamp turned off during daytime. |
| `no_ammo` | Ammo turret with no ammo. |
