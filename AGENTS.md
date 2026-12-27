This is a Blood package (`package.blood` + `.blood` files), pinned to Blood 0.0.25.
Run `blood guide` for syntax/laws, `blood guide std` for typed stdlib signatures, and `blood guide list` for all topics.
Run `blood check` and `blood test` after edits (both auto-sync disk), then `sh scripts/anatomy.sh`.

The one rule of this codebase: do not widen a part's `needs` row.
- `brain/` may need only `octo.body.Voice`.
- `legs/` may need only `Voice`, `Eyes`, `Ledger`.
- `hands/` may need only `Voice`, `Eyes`, `Grip`, `Ledger`.
- `reflex/` and `term/` need nothing: pure functions. `term/` decides everything the interactive screen shows (keys, the input line, colours, step rows); it is tested without a terminal.
- Real files, processes, HTTP and the terminal appear only in `spine/live.blood`, `spine/screen.blood`, `supply/live.blood`, `main.blood`, `setup.blood` and `bench.blood`.
- A layer that starts a second task (`fork`, `race`) may not need `std.sys.Env`: the build refuses it (a worker cannot reach the environment). Read what you need from the environment in `main.blood` and pass it in.
- `supply/` is the model manager, not a part of the body: no limb may call it. `supply/supply.blood` is pure (no `needs` row), so its rules are tested without a machine.

Anything a model must not be trusted with (permissions, tests, undo, memory) belongs in the spine as plain code, with a test.

Nothing is installed or downloaded without a person's yes: `octo setup` asks first, and `--yes` covers only writing the config and testing the brain.

Scenarios for `octo bench` are not part of this repository. Keep them in a folder of your own.
