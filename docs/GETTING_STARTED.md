# Getting Started: build your own RTS

This guide takes you from an empty scene to a playable loop. You will:

1. Set up a level
2. Make a unit
3. Make a worker that gathers
4. Add resources and a drop-off base
5. Make a factory that trains units
6. Make a building that workers place
7. Add your own order (custom command)
8. Tune the economy and debug

It assumes you know basic Godot: scenes, the Inspector, the Project Settings. Look at `examples/space/` as you go. Every step below is already done there.

---

## 0. Using the framework in a new project (optional)

You can work inside this project. To start a fresh Godot project instead:

1. Copy the `rts_framework/` folder into your project's root folder.
2. **Project Settings → Globals → Autoload**: add `res://rts_framework/economy/rts_economy_manager.tscn` with the name **`RTSEconomyManager`**. The name must match exactly.
3. **Project Settings → Input Map**: create these actions:

   | Action | Suggested binding | Used for |
   |---|---|---|
   | `select` | Left mouse button | selecting |
   | `command` | Right mouse button | giving orders |
   | `queue_command` | Shift | shift-queueing |
   | `adjust_altitude` | Alt | changing target height while dragging |
   | `move`, `patrol`, `gather` | M, P, G | optional hotkeys |

4. **Project Settings → Physics → 3D**: set the physics engine to Jolt (recommended, not required).
5. Optional: name the physics layers under **Layer Names → 3D Physics**: layer 1 `world`, layer 2 `units`.

> **Hotkeys work by name.** When a key is pressed, the controller looks for an InputMap action whose name matches a key in a selected unit's `available_actions`. To give an action a hotkey, create an InputMap action with exactly the same name.

---

## 1. Set up a level

Create a new scene with a **Node3D** root (e.g. `my_level.tscn`) and add:

| Add this | How | Then |
|---|---|---|
| Camera | Instance `rts_framework/player/rts_camera_rig.tscn` | Move it to where the camera should start. |
| HUD | Instance `rts_framework/player/rts_ui.tscn` | |
| Player controller | Instance `rts_framework/player/rts_player_controller.tscn` | In the Inspector, set **Camera Rig** → the camera rig, **UI** → the HUD. |
| `SpawnPath` | Add a **Node3D** named exactly `SpawnPath` at the origin | Trained units and finished buildings are added here. Without it they go under the scene root. |
| Light and sky | DirectionalLight3D / WorldEnvironment | Anything you like. |

Set it as the main scene (**Project → Project Settings → Application → Run → Main Scene**) and press F5. You should get a camera you can pan with the arrow keys and zoom with the mouse wheel. Nothing to select yet.

---

## 2. Make a unit

1. **Scene → New Inherited Scene…** → pick `rts_framework/rts_unit_template.tscn`. Save it as e.g. `units/tank.tscn`.
2. Replace the placeholder `MeshInstance3D`'s mesh with your model, and resize `CollisionShape3D` to fit.
3. In the root node's Inspector, tune **Movement** (`max_speed`, `acceleration`, `rotation_speed`, `separation_radius`…).
4. Drag `tank.tscn` into your level a few times and press F5.

You can now box-select the tanks, right-click to move them in formation, Shift-right-click to queue waypoints, and press **P** to patrol.

**What the template sets up for you:**

| Node / setting | Why |
|---|---|
| Root `CharacterBody3D` with `rts_unit.gd`, **group `units`** | Only nodes in `units` can be selected. |
| Collision layer 2, mask 1+2, Motion Mode **Floating** | Units are on the "units" layer and collide with the world and each other. Floating = no gravity, good for flyers and simple ground units. |
| `CollisionShape3D` | The body. Clicks to select a unit hit this. |
| `SelectionRing` | Shown while selected. Can be any visual node (decal, mesh, sprite). |
| `NeighborDetector` (Area3D, mask 2) | Finds nearby units so they spread out. Its radius should be about `separation_radius`. |
| `available_actions = { "move": "TARGETED", "patrol": "TARGETED" }` | The orders this unit accepts. |

Your unit scene can use whatever node names you like, except these: `CollisionShape3D`, `SelectionRing`, `NeighborDetector`, `ProductionComponent`, which the scripts look up by name. Only `CollisionShape3D` is strictly required.

> **Placed units cost supply too.** A unit placed in the level or spawned by your own code takes its own `supply_cost` when it enters the tree, even if that goes over the limit. Units made by factories or workers are paid for up front instead.

---

## 3. Make a worker that gathers

Make another unit as in step 2 (e.g. `units/worker.tscn`) and add `gather` to its **Available Actions**:

```
move    : "TARGETED"
patrol  : "TARGETED"
gather  : "TARGETED"
```

(In the Dictionary editor, add a String key `gather` with a String value `TARGETED`.)

`RTSGatherCommand` is tuned with these values: `gather_time = 2.0`, `carry_capacity = 5`, `gather_range = 5.0`, `dropoff_range = 7.0`. To change them per unit type, see [step 7](#7-add-your-own-order-custom-command).

---

## 4. Add resources and a drop-off base

**Resource node** (asteroid, gold mine, tree…):

1. New scene, root **StaticBody3D**, attach `rts_framework/economy/rts_economy_source.gd`.
2. Add it to the group **`resources`** (Node dock → Groups).
3. Add a mesh and a `CollisionShape3D`. Right-click raycasts need the collision shape to hit the node.
4. Set `resources_remaining`. Place several in your level.

**Base** (where workers drop off cargo): any unit in the group **`bases`**. Make a unit (step 2), add it to `bases`, and give it some `supply_provided` (e.g. 10) so it raises your supply limit.

Run the game: select workers and right-click a resource. Each worker claims a free node, mines it, carries the load to the nearest base, and repeats. Credits go up in the HUD. When a node is used up, workers move to the next nearest one.

---

## 5. Make a factory that trains units

Any unit can train units. Here the base from step 4 will make workers.

1. Open the base scene. Add a **Node** child named exactly **`ProductionComponent`** and attach `rts_framework/rts_production_component.gd`.
2. Add a **Marker3D** (e.g. `SpawnPoint`) where new units should appear, and assign it to the component's **Spawn Point**.
3. In **Build Options**, add an element → **New RTSBuildOption**, then set:
   - **Action Name**: `build_worker`
   - **Scene Path**: `res://units/worker.tscn`
   - **Credit Cost**: `50`
   - **Build Time**: `10`
4. **Input Map**: add an action `build_worker` bound to a key (e.g. W).

Run, select the base, press W. The cost is paid right away, and the worker pops out after 10 seconds. Press W several times to queue more. The worker's supply cost is read from `worker.tscn` itself (its **Supply Cost** property), so set it there.

How it works: on `_ready`, the component adds `build_worker` to its unit's `available_actions` as a Callable. The hotkey calls it on every selected unit that has it. If you destroy a factory, its queue is refunded.

---

## 6. Make a building that workers place

A building is a unit with **Requires Placement** turned on.

1. Make the building scene (step 2 template). Turn on **Requires Placement**. For a building that never moves, set `max_speed` to 0 and clear its `available_actions`. Add it to `bases` and/or give it a ProductionComponent if it should do something.
2. Open the worker scene, add a `ProductionComponent` (no spawn point needed), and add an RTSBuildOption: `build_depot`, `res://units/depot.tscn`, cost 150, build time 20.
3. Add `build` to the worker's `available_actions`. Every build order uses the `build` action name.
4. **Input Map**: add `build_depot` → a key.

In game: select a worker and press the key. A blue ghost follows the cursor. Right-click to place it (hold Shift to place several). Left-click cancels. The cost is paid on placement, and a hologram marks the site. The worker flies there, builds for `build_time` seconds, and the real building appears. If you give the worker a new order before it finishes, the cost is refunded.

> Because the option's `scene_path` is a path, not a preloaded scene, units can build each other in a loop (in the example, workers build command ships, which train workers) without a circular-dependency error.

---

## 7. Add your own order (custom command)

Orders are small classes that extend `RTSCommand`. The unit calls `start()` once, then `update()` every physics frame until it returns `true`.

### A targeted order: "warp"

`warp_command.gd`:

```gdscript
class_name WarpCommand
extends RTSCommand

var target: Vector3
var charge_time := 1.5
var _elapsed := 0.0

func _init(point: Vector3) -> void:
	target = point
	action_name = "warp"          # the unit must list "warp" in available_actions

func start(unit: RTSUnit) -> void:
	unit.velocity = Vector3.ZERO

func update(unit: RTSUnit, delta: float) -> bool:
	unit.velocity = Vector3.ZERO
	_elapsed += delta
	if _elapsed < charge_time:
		return false               # still charging
	unit.global_position = target
	return true                    # done → next queued order starts

func get_target_position() -> Variant:
	return target                  # used to draw the waypoint line
```

To connect it:

1. Add `"warp": "TARGETED"` to the unit's `available_actions`.
2. Add an InputMap action `warp` (e.g. key X).
3. Tell the player controller how to build the command. Do this in your level script:

```gdscript
func _ready() -> void:
	$RTSPlayerController.register_targeted_action("warp",
		func(point: Vector3, _clicked: Node) -> RTSCommand:
			return WarpCommand.new(point))
```

Now X, then right-click, warps the selected units. Shift-queueing and waypoint lines work automatically. `_clicked` is the physics body under the cursor (or `null`). Use it for things like attack orders on a specific target.

To move, call `unit.process_movement(target, delta)` in `update()`. It does all the steering and returns `true` on arrival. `RTSMoveCommand` is just that one line.

Other hooks you can override: `stop(unit)` runs if the command is interrupted while running; `cancel(unit)` runs for every queued command when the queue is cleared (refunds, cleanup).

### An instant order: "stop"

Instant actions are Callables, not commands. Extend `RTSUnit` and add them in `_ready`:

```gdscript
extends RTSUnit

func _ready() -> void:
	super()
	available_actions["stop"] = clear_commands
```

Add an InputMap action `stop`. Pressing it calls `clear_commands()` on every selected unit that has the action.

### Giving orders from code (AI, scripted events)

```gdscript
unit.issue_command(RTSMoveCommand.new(Vector3(10, 0, 5)))              # replace the queue
unit.issue_command(RTSMoveCommand.new(Vector3(20, 0, 5)), false)       # append (like Shift)
unit.issue_command(RTSGatherCommand.new(some_asteroid))
var g := RTSGatherCommand.new(some_asteroid); g.carry_capacity = 10; unit.issue_command(g)
```

---

## 8. Tune the economy and debug

Open `rts_framework/economy/rts_economy_manager.tscn` to set the starting **Credits**, **Max Supply** and **Supply Cap**. Or change them from a level script, e.g. `RTSEconomyManager.credits = 500`.

Supply: each unit takes `supply_cost` while alive. The limit is `min(max_supply, supply_cap)`. Units with `supply_provided` raise `max_supply` while they live.

The HUD updates from these signals, which you can use too:

```gdscript
RTSEconomyManager.credits_changed.connect(func(c): print("credits: ", c))
```

Debug switches:

```gdscript
RTSEconomyManager.free_mode = true             # everything free, no supply limit
RTSProductionComponent.instant_mode = true     # factories finish instantly
```

Spawning units from code (see `examples/space/rts_example.gd`):

```gdscript
var unit := preload("res://units/tank.tscn").instantiate()
unit.position = Vector3(0, 0, 10)
$SpawnPath.add_child(unit)        # takes its own supply on _ready
```

---

## Where to go from here

The framework stops at the parts every RTS shares. You'll need to build the rest for your own game. Some ideas, and where to hook them in:

- **Combat**: add a `health` property and a `take_damage()` method in a script that extends `RTSUnit`. Write an `AttackCommand` that moves within range and fires. Register it with `register_targeted_action("attack", …)` and use the `clicked` node as the target.
- **Teams / AI**: add a `team` export to your unit script. Filter `select_units_in_box` in the controller to your own team. Have AI scripts call `issue_command` directly.
- **Ground pathfinding**: units currently steer in straight lines. For terrain with obstacles, write a command that follows a `NavigationAgent3D` path and calls `process_movement` for each path point.
- **Build menu UI**: read `unit.get_node("ProductionComponent").build_options` for the selected unit and make a button for each option. Each button calls `player_controller.trigger_action(option.action_name)`, which does the same thing as pressing the hotkey.

See [REFERENCE.md](REFERENCE.md) for the full API.
