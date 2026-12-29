# `configure_entity` Rules

Configure a nearby machine, station or control behaviour using
native entity methods.

Params: `name`, `position`, `unit_number`, `surface`,
`recipe`, `direction`, `rotate` (default false),
`station_name`, `control_parameters` (free-form object).

Returns the entity's `name`, `position`, `direction`.

Tested: configuring `crash-site-spaceship` at `(-5, -6)` failed
with "Target is outside interaction reach" until the character
was within 2 tiles of its bounding-box edge, then returned
`direction: 0`. Stand on a bounding-box edge, not the centre —
the spaceship's box is large and its centre is unreachable.
