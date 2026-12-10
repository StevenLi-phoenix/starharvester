![](./hero.svg)

# StarHarvester (群星收割者)

StarHarvester is a 2D space incremental (idle) game for Godot 4.6. You build a mining and manufacturing network across a simulated solar system: planets and asteroids follow N-body orbits, ships fly fuel-limited transfers between them, and production keeps running while you are away. There is no prestige reset; progress comes from the real growth of the factory.

The game logic is GDScript with two C++ GDExtensions: `gdextension/nbody` (an N-body orbit solver) and `gdextension/bulk_economy` (a batched economy solver). The full design is in [`plan.md`](plan.md) (written in Chinese).

## Status

Early development, no playable build yet. The orbital, economy, logistics, ships, research, construction, events and persistence modules exist under `src/backend/`. The front end is a first star-map view with zoom, pan, body selection and time controls (`src/frontend/star_view`, `src/frontend/hud`); most front-end panels are still to come.

## Requirements

- Godot 4.6.2
- Python 3 with [SCons](https://scons.org/) and a C++ compiler, to build the GDExtensions
- Git, to fetch the `godot-cpp` submodule

## Build and run

```bash
git submodule update --init --recursive      # fetches gdextension/godot-cpp

cd gdextension
scons platform=macos arch=arm64 target=template_debug   # or: platform=linux arch=x86_64
cd ..
```

The libraries are written to `gdextension/nbody/bin/` and `gdextension/bulk_economy/bin/`. Then open the repository folder in the Godot editor and run the project; the main scene is `src/frontend/star_view/star_view.tscn`. The library paths Godot loads for macOS, Linux and Windows are listed in the two `.gdextension` files.

## Tests

Tests use [GdUnit4](https://github.com/godot-gdunit-labs/gdUnit4) (vendored in `addons/gdUnit4`) and live in `tests/`, mirroring `src/`. CI (`.github/workflows/test.yml`) builds the GDExtensions on Linux x86_64 and macOS arm64, then runs the tests on Linux with `godot-gdunit-labs/gdUnit4-action` against Godot 4.6.2. To run them locally, build the extensions first, then use the GdUnit4 panel in the Godot editor.

## Layout

| Path | What is in it |
| --- | --- |
| `src/backend/` | Game logic with no rendering: `orbital`, `economy`, `logistics`, `ships`, `research`, `construction`, `events`, `persistence` |
| `src/frontend/` | Rendering and input: `star_view`, `hud`, `panels`, `placement`, `effects` |
| `gdextension/` | C++ extensions `nbody` and `bulk_economy`, built with SCons against `godot-cpp` |
| `data/` | Moddable `.tres` resources: recipes, technologies, buildings, ships, events, science packs, celestial presets |
| `tests/` | GdUnit4 tests (`backend/`, `integration/`) |
| `addons/` | GdUnit4, Godot ECS, GodotUtils, resource-based signal bus |
| `plan.md` | Design and technical plan |
