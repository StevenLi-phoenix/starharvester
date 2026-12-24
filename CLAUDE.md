# StarHarvester

Building and layout: `README.md`. Why things are the way they are: `docs/DECISIONS.md` (rewrite an entry when you overturn it). More commands, measurements and known issues: `docs/PROGRESS.md`.

## Test

- Use Godot 4.6.2, the version CI pins. Check `godot --version` first: package managers may install a newer one.
- In a fresh clone, fetch the submodule, build the native solvers and run `godot --headless --import` before anything else (README, "Build from source"). The solver binaries are not in git, and the simulation needs them.
- Then run the three commands under "Tests" in the README. For one suite, pass its file to `-a`, for example `-a res://tests/test_saves.gd`.
- `data/` and the drawings are generated. Edit the sources in `tools/`, regenerate, and check with `uv run --no-project python tools/data/build_data.py --check` and `uv run --no-project python tools/art/build_art.py --check`.

## CI and releases

- `test.yml` runs on pull requests and on `main`, usually in under five minutes: generated files, script compilation, all suites, a run that follows the pointing hand to six worlds, and bots that must reach the finale. It runs on Linux only and nobody looks at the picture or listens to the sound.
- Pushing `main` publishes nothing. `package.yml` builds the Windows and Linux packages and starts only by hand; do not start it unless a release is being made. The macOS build is signed and notarised on a Mac (`docs/PROGRESS.md`).

## Rules the code relies on

- The simulation is deterministic: a saved and reloaded game must go on exactly like the original. New state that affects the simulation has to be saved, and also what is only recomputed at a settlement (every fifth 0.1 s tick). Test by saving at any tick, not only at a settlement.
- Older saves must still load. A new field needs a default that gives the old behaviour; raise `SaveCodec.VERSION` only together with a migration.
- Goods never vanish: demolishing, cancelling and swapping cargo refund in full through `economy.refund()`, even above the store's cap. Only ordinary deliveries stop at the cap.
- The advisor (`Advisor.advise()`) asks itself questions recursively. A new question must have a guard that ends the circle, as `_asked` does for items and `_power` for solar power.
- Bots with fixed seeds reproduce whole games: `godot --headless -s tools/bots/run_bots.gd -- --style=expert --seeds=3`. Use them to compare behaviour before and after a change to the economy or the advisor.
