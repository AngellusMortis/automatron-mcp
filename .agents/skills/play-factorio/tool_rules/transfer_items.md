# `transfer_items` Rules

Both "Inventory" and "Fixed Reach" limitations apply to this tool. You can only
`transfer_items` when you player is within reach range of the target
inventory/container. Transfering items into your own inventory obviously may cause you
run out of inventory space.

## Storing Items (`transfer_items` into container)

You want to move within reaching distance ("Fixed Reach" below) and then use
`transfer_items`. Use the inventory index or name from `inspect_entity` (tested:
`inventory: 1` worked; the name is `"chest"`). Do not omit it when the target has
multiple inventories.

**Deposit only on estimate, not on schedule.** Travel dominates:
deposit only when you estimate the next batch will fill the
inventory (current count + expected yield > measured capacity),
when you pass within reach of a chest on the way to the next
batch, or at task end. Carry across batches otherwise. When
depositing, use one `get_player_status` then one transfer per item
type.

**Chest selection: match by contents first.** Before depositing,
check what is already in each candidate chest (one `observe`,
`types: ["container"], detailed: true` over the storage area).
Put each item type in a chest that already contains that type
(wood → chest with wood, stone → chest with stone, etc.). If no
chest matches for a type, use the first chest. The user will
reorganise chests themselves — do not try to sort them.

When interacting with inventories, this is an important place to remind the point that
the server has _other_ players ("Server & Players" above). So inventories may not be
empty as you might expect. If you are given an explict set of containers to store things
in, it does not matter if you put items in a contaienr with pre-existing items.

## Retrieving/Looting Items (`transfer_items` from containers)

When instructed to "loot containers", "find all items", or similar from a set of
containers, use the `observe` tool over an area with
`types:["container"], detailed:true` to find every lootable source and its contents at
once. You can skip any containers that do not contain items.
Do the whole loot + deposit in **one** `codemode` script — one
model request, not a turn per container.
