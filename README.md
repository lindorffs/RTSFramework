# RTS Framework for Godot 4

A small, readable framework for building 3D real-time strategy games in **Godot 4.6** (GDScript, Jolt Physics).
It gives you the parts every RTS needs so you can focus on your own units and rules:

- **Selection** – click and box-select.
- **Orders** – move (in a grid formation), patrol, gather, build, and shift-queueing. Hold Alt while dragging to change the target height.
- **Command queue** – each unit runs a list of `RTSCommand` objects. Add your own orders by writing a small class.
- **Steering** – units push apart, sidestep when stuck, and treat "close enough" as arrived when a crowd blocks the spot.
- **Economy** – credits, supply/population, resource nodes and drop-off bases.
- **Production** – factories train units over time; workers place buildings with a ghost preview, then go and construct them.
- **Camera and HUD** – pan/zoom RTS camera, credits/supply display, waypoint lines.

The included example (`examples/space/`) is a small space RTS. Mine asteroids, train workers, build command ships and carriers, and launch fighters.

## Quick start

1. Open the folder in Godot 4.6 (**Import** → pick `project.godot`).
2. Press **F5**. The example scene `examples/space/rts_example.tscn` runs.
3. Try it:

| Input | What it does |
|---|---|
| Left click / drag | Select a unit / box-select |
| Right click | Move. Right-click an asteroid to gather (units that can't gather move there instead) |
| Right drag | Move, dragging the destination around |
| Hold **Shift** | Add the order to the end of the queue instead of replacing it |
| Hold **Alt** while dragging | Raise or lower the destination |
| Arrow keys / mouse wheel | Pan / zoom the camera |
| **M**, **P**, **G** | Move / Patrol / Gather: aim the order, then right-click to give it (left click cancels) |
| **W** (command ship) | Train a worker (50 credits) |
| **C** / **F** (worker) | Place a Command Ship (400) / Carrier (250): right-click to place, Shift to place several |
| **F** (carrier) | Launch a fighter (75) |

## Project layout

```
rts_framework/                  ← the reusable framework; copy this folder into your game
  rts.gd                        RTS: shared constants (groups, TARGETED) and helpers
  rts_unit.gd                   RTSUnit: base script for every unit and building
  rts_unit_template.tscn        start new units from this (Scene > New Inherited Scene)
  rts_production_component.gd   RTSProductionComponent: lets a unit train or build things
  rts_build_option.gd           RTSBuildOption: one entry in a build menu
  commands/                     RTSCommand and the built-in move/patrol/gather/build orders
  economy/                      RTSEconomyManager (autoload) and RTSEconomySource (resource node)
  player/                       player controller, camera rig, HUD, ghost preview, waypoint lines
examples/space/                 the demo game: level, units, models, sounds, shaders
docs/
  GETTING_STARTED.md            step-by-step: build your own RTS on this framework
  REFERENCE.md                  every class, property, signal and convention
```

## Next steps

- **[docs/GETTING_STARTED.md](docs/GETTING_STARTED.md)**: make your own level, unit, factory, building, resource and custom order.
- **[docs/REFERENCE.md](docs/REFERENCE.md)**: the API, conventions (groups, layers, node names) and known limitations.

## Credits

- Spaceship models (`SF*.obj`) and engine sounds (`spaceEngineSmall_*.ogg`) are example assets. Check their original licenses before you ship them.
- `examples/space/assets/shaders/edge_shader_1.gdshader`: Sobel edge detector © 2025 Mark McKay, MIT license (not used by the example scene).
