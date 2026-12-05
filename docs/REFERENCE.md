# Reference

The framework's API, grouped by file. For a step-by-step walkthrough see [GETTING_STARTED.md](GETTING_STARTED.md).

- [Conventions](#conventions)
- [How an order flows](#how-an-order-flows)
- [RTS](#rts--rts_frameworkrtsgd)
- [RTSUnit](#rtsunit--rts_frameworkrts_unitgd)
- [RTSCommand and the built-in commands](#rtscommand--rts_frameworkcommands)
- [RTSProductionComponent and RTSBuildOption](#rtsproductioncomponent--rts_frameworkrts_production_componentgd)
- [RTSEconomyManager](#rtseconomymanager-autoload--rts_frameworkeconomyrts_economy_managergd)
- [RTSEconomySource](#rtseconomysource--rts_frameworkeconomyrts_economy_sourcegd)
- [Player-side nodes](#player-side-nodes--rts_frameworkplayer)
- [Known limitations](#known-limitations)

---

## Conventions

| Thing | Convention |
|---|---|
| Selectable units | Root node uses `RTSUnit` and is in group **`units`** |
| Drop-off points for gatherers | Group **`bases`** |
| Gatherable resource nodes | Group **`resources`**, script `RTSEconomySource` (or the same four methods) |
| Spawned units and buildings go under | A node named **`SpawnPath`** in the current scene (otherwise the scene root) |
| Physics layers | 1 = world (resources, terrain), 2 = units. Units: layer 2, mask 1+2. `NeighborDetector`: layer none, mask 2 |
| Unit child node names | `CollisionShape3D`, `SelectionRing`, `NeighborDetector`, `ProductionComponent` |
| Hotkeys | InputMap action name == key in `available_actions` |
| Autoload | `RTSEconomyManager` → `rts_framework/economy/rts_economy_manager.tscn` |
| Required InputMap actions | `select`, `command`, `queue_command`, `adjust_altitude` |

## How an order flows

```
Player input ─► RTSPlayerController ─► unit.issue_command(cmd, clear_queue)
                                              │
                         RTSUnit._physics_process: cmd = command_queue[0]
                         cmd.start(unit) once ─► cmd.update(unit, delta) each frame
                                              │ returns true
                                  pop it, start the next one
```

- **Right click**: if the cursor is over a node in `resources`, the selection gets a gather order (units without `gather` get a move order there instead). Otherwise a move: pressing starts the drag, and releasing places the units in a grid formation around the point.
- **Hotkey**: if the action's value is a Callable, it is called on each selected unit that has it. If the value is `"TARGETED"`, the action is armed (`pending_action`) and the next right click carries it out. Left click cancels it.
- **Shift** (`queue_command`) appends to the queue instead of replacing it, and keeps a targeted action armed after each right click. This is how you place several buildings or patrol points.

---

## `RTS` · `rts_framework/rts.gd`

Static constants and helpers.

| Member | Description |
|---|---|
| `TARGETED` | `"TARGETED"`, the `available_actions` value for orders that need a target |
| `GROUP_UNITS`, `GROUP_BASES`, `GROUP_RESOURCES` | `&"units"`, `&"bases"`, `&"resources"` |
| `SPAWN_PARENT_NAME` | `"SpawnPath"` |
| `get_spawn_parent(tree) -> Node` | The `SpawnPath` node, or the current scene |
| `get_scene_property(path, property, default)` | Reads an exported value off a scene's root without keeping an instance (cached). Used for `supply_cost` and `requires_placement` |

---

## `RTSUnit` · `rts_framework/rts_unit.gd`

`extends CharacterBody3D`. The base script for every unit and building. Extend it for game-specific behaviour, and call `super()` if you override `_ready` or `_exit_tree`.

**Exports**

| Property | Default | Description |
|---|---|---|
| `max_speed` | 10 | |
| `acceleration` | 5 | Units/s² toward the desired velocity. Also used for braking |
| `rotation_speed` | 5 | How fast the unit turns to face where it's going |
| `separation_radius` | 4 | Neighbours closer than this push apart |
| `separation_weight` | 1.5 | Strength of that push |
| `arrival_tolerance_radius` | 15 | Inside this distance, being blocked for 0.5 s counts as arrived |
| `available_actions` | `{}` | `action_name → "TARGETED"` or a `Callable` |
| `requires_placement` | false | Built by a worker with a ghost preview (a building) instead of trained by a factory |
| `supply_cost` | 1 | Supply this unit takes while alive |
| `supply_provided` | 0 | Max supply this unit adds while alive |

**State**: `command_queue: Array[RTSCommand]`, `is_holo` (true for ghost or hologram copies, which ignore everything), `is_ghosted` (collision off), `supply_prepaid`.

**Methods**

| Method | Description |
|---|---|
| `issue_command(cmd, clear_queue := true)` | Replaces the queue, or appends to it if `clear_queue` is false. Rejected (with a warning) if `cmd.action_name` isn't in `available_actions` |
| `clear_commands()` | `stop()`s the running command, `cancel()`s all of them, and empties the queue |
| `can_perform(action) -> bool` | Is it in `available_actions` (or empty) |
| `process_movement(target, delta) -> bool` | One frame of steering toward `target`. Returns true on arrival. Call it from commands |
| `set_ghosting(enabled)` | Turns collision off or on |
| `set_selected(bool)` | Shows or hides `SelectionRing` |
| `request_production(index)` | Queues `build_options[index]` on the `ProductionComponent` child |

**Supply bookkeeping**: in `_ready`, the unit takes `supply_cost` (unless `supply_prepaid`) and adds `supply_provided`. In `_exit_tree` it gives both back and clears its queue, which refunds any builds it had queued.

---

## `RTSCommand` · `rts_framework/commands/`

`extends RefCounted`. Override any of these:

| Method | When it runs |
|---|---|
| `start(unit)` | When the command reaches the front of the queue |
| `update(unit, delta) -> bool` | Every physics frame while at the front. Return `true` when finished |
| `stop(unit)` | When interrupted while running |
| `cancel(unit)` | For every command in the queue when it's cleared, running or not. Use it for refunds and cleanup |
| `get_target_position() -> Variant` | A `Vector3` for waypoint lines and shift-queue previews, or `null` |

Set `action_name` in `_init`. The unit only accepts the command if that name is in its `available_actions`. Leave it empty to allow any unit.

### Built-in commands

| Class | `action_name` | Constructor | Notes |
|---|---|---|---|
| `RTSMoveCommand` | `move` | `(target: Vector3)` | Finishes on arrival |
| `RTSPatrolCommand` | `patrol` | `(points: Array[Vector3], start_index := 0)` | Loops forever. `add_point(p)` extends the route (Shift+patrol) |
| `RTSGatherCommand` | `gather` | `(resource: Node3D)` | Loops: `TO_RESOURCE → GATHERING → TO_BASE`. Tunables: `gather_time` 2, `carry_capacity` 5, `gather_range` 5, `dropoff_range` 7. If the target is busy it moves to a free one. When no resources are left it banks its cargo and finishes. With no base, it waits holding the cargo |
| `RTSBuildCommand` | `build` | `(pos: Vector3, option: RTSBuildOption, paid_supply: int)` | Shows a hologram right away, goes within `build_range` (3), builds for `option.build_time`, spawns the scene under `SpawnPath`. `cancel()` refunds. **The caller pays the cost** (the controller does this) |

---

## `RTSProductionComponent` · `rts_framework/rts_production_component.gd`

`extends Node`. Must be a child named **`ProductionComponent`** of an `RTSUnit`.

| Member | Description |
|---|---|
| `build_options: Array[RTSBuildOption]` | The build menu |
| `spawn_point: Node3D` | Where trained units appear (defaults to the parent's position) |
| `build_queue: Array[int]`, `build_progress` | Indices waiting to be trained. `[0]` is in progress |
| `static instant_mode` | Debug: training finishes in one frame |
| `queue_unit(index) -> bool` | Pays and queues. Returns false if you can't afford it |
| `cancel_all()` | Refunds and clears the queue. Called automatically if the unit is removed |
| `get_option(action_name) -> RTSBuildOption` | |
| signal `unit_queued(option)` | |
| signal `unit_produced(unit)` | Use it for rally points, sounds, etc. |

On `_ready` it adds each option to the parent's `available_actions`: buildings (`requires_placement`) as `"TARGETED"`, trained units as a Callable that calls `request_production(i)`.

### `RTSBuildOption` · `rts_framework/rts_build_option.gd`

`extends Resource`. One menu entry.

| Property | Description |
|---|---|
| `action_name` | Hotkey / action name (e.g. `build_worker`) |
| `scene_path` | Scene to build, as a path (avoids circular preloads) |
| `credit_cost` | |
| `build_time` | Seconds to train, or seconds to construct once the builder arrives |
| `get_supply_cost()`, `requires_placement()` | Read from the target scene's `RTSUnit` exports |

---

## `RTSEconomyManager` (autoload) · `rts_framework/economy/rts_economy_manager.gd`

| Member | Description |
|---|---|
| `credits` (export, 50), `max_supply` (export, 7), `supply_cap` (export, 100), `supply` | |
| `free_mode` (export) | Debug: everything is free and supply is unlimited |
| `get_supply_limit()` | `min(max_supply, supply_cap)` |
| `can_afford(credits, supply) -> bool` | |
| `spend_credits(n) -> bool`, `add_credits(n)` | |
| `use_supply(n, force := false) -> bool`, `free_supply(n)` | |
| `mod_max_supply(delta)` | |
| signals `credits_changed(int)`, `supply_changed(int)`, `max_supply_changed(int)` | `max_supply_changed` sends the effective limit |

This tracks one player's economy. See [limitations](#known-limitations).

## `RTSEconomySource` · `rts_framework/economy/rts_economy_source.gd`

`extends StaticBody3D`. Put it in group `resources`.

| Member | Description |
|---|---|
| `resources_remaining` (export, 1500) | |
| `is_available(unit)`, `claim(unit)`, `release(unit)` | One gatherer at a time |
| `extract(amount) -> int` | Removes up to `amount`. Emits `depleted` and frees itself when empty |

You can write your own resource node with any script, as long as it is in `resources` and has these four methods.

---

## Player-side nodes · `rts_framework/player/`

### `RTSPlayerController` (`rts_player_controller.tscn`)

| Member | Description |
|---|---|
| `camera_rig`, `ui` (exports) | **Must be assigned** in the level |
| `formation_spacing` (export, 6) | Grid spacing for group moves |
| `selected_units: Array[RTSUnit]`, `pending_action`, `current_waypoint`, `is_dragging_waypoint` | Read-only state, useful for UI |
| `trigger_action(action) -> bool` | Same as pressing the action's hotkey. Use it from UI buttons |
| `register_targeted_action(action, factory)` | Adds a custom targeted order. `factory(point: Vector3, clicked: Node) -> RTSCommand` is called once per selected unit that has the action |
| `add_to_selection(unit)`, `deselect_all()`, `select_units_in_box(a, b)`, `select_unit_at(pos)` | |
| `commit_formation_command(point)` | Grid-moves the selection to `point` |

Children: `RTSWaypointsVisualizer` (draws queues) and `RTSGhostManager` (placement ghost).

### `RTSCameraRig` (`rts_camera_rig.tscn`)
`RTSCameraRig → Elevation (tilted 60°) → Camera3D`. Pans with the `ui_left/right/up/down` actions (arrow keys by default). Exports: `pan_speed`, `enable_edge_scroll`, `edge_scroll_margin`, `edge_scroll_speed`, `zoom_speed` (per wheel notch), `min_zoom`, `max_zoom`, `zoom_smoothness`. The starting zoom is the camera's local Z.

### `RTSUI` (`rts_ui.tscn`)
Credits and supply labels (unique names `%CreditDisplay`, `%SupplyDisplay`, `%MaxSupplyDisplay`), plus the `SelectionBox` ColorRect the controller needs. Restyle it as you like.

### `RTSGhostManager`
`spawn_ghost(scene_path)` / `clear_ghost()` for the cursor ghost. Static `create_hologram(scene_path, pos, parent)` makes a blue, inert copy: no collision, no groups, no sound, `is_holo = true`.

### `RTSWaypointsVisualizer`
Draws lines for each selected unit's queue using `get_target_position()`, with special drawing for patrol loops and gather trips. Colors are exported.

---

## Known limitations

These are things the framework doesn't do yet, so you know where you'll need to build:

- **Single player, no teams.** Anyone can select any unit, and there's one economy.
- **No combat or health.** See ideas in [GETTING_STARTED.md](GETTING_STARTED.md#where-to-go-from-here).
- **No pathfinding.** Units steer in straight lines with local avoidance. That suits space and open ground. Use `NavigationAgent3D` inside a command for maps with obstacles.
- **Orders are aimed on a flat plane** at the selection's average height (use Alt to change it). There is no terrain raycast.
- **One builder per placement.** The first selected unit that can build it gets the job.
- Supply costs are read by instantiating each buildable scene once and caching the values. Keep unit `_init` cheap.
