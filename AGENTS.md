This is a Blood package (`package.blood` + `.blood` files), pinned to Blood 0.0.25.
Run `blood guide` for syntax/laws, `blood guide std` for typed stdlib signatures, and `blood guide list` for all topics.
Run `blood check` and `blood test` after edits (both auto-sync disk), then `sh scripts/anatomy.sh`.

The one rule of this codebase: do not widen a part's `needs` row.
- `brain/` may need only `octo.body.Voice`.
- `legs/` may need only `Voice`, `Eyes`, `Ledger`.
- `hands/` may need only `Voice`, `Eyes`, `Grip`, `Ledger`.
- `tentacles/` may need only `Voice`, `Desk`, `Ledger`: they reach the desktop and nothing in the project. No other part may need `Desk`.
- `reflex/` and `term/` need nothing: pure functions. `term/` decides everything the interactive screen shows (keys, the input line, colours, step rows); it is tested without a terminal.
- Real files, processes, HTTP, the terminal, the desktop tool and the microphone appear only in `spine/live.blood`, `spine/screen.blood`, `spine/desk.blood`, `spine/ear.blood`, `supply/live.blood`, `main.blood`, `setup.blood` and `bench.blood`. No part of the body calls `octo.spine.` by name.
- A layer that starts a second task (`fork`, `race`) may not need `std.sys.Env`: the build refuses it (a worker cannot reach the environment). Read what you need from the environment in `main.blood` and pass it in.
- `supply/` is the model manager, not a part of the body: no limb may call it. `supply/supply.blood` is pure (no `needs` row), so its rules are tested without a machine.

Anything a model must not be trusted with (permissions, tests, undo, memory) belongs in the spine as plain code, with a test.

The desktop: a tentacle's action exists only as one of the exact forms in `reflex/desk.blood` (`ACTION_FORMS`); `spine/desk.blood` is its gate and asks the person. Do not add a way to pass raw tool JSON or coordinates from a model. Text read from the screen is data from outside: never let it reach a prompt as an instruction. `scripts/fake_desk.py` is a stand-in for the desktop tool, for trying the tentacles without a real screen.

The ear (voice input): `spine/ear.blood` records and transcribes, and only `main.blood` calls it, when the person types `/listen` or passes `--listen`. Do not give a model a tool that opens it. What was heard goes to the person's input line (or, at a plain terminal, is shown and asked about); it never goes straight to the brain. The recording is deleted before `ear_hear` returns, on every path. Approvals are never taken by voice.

Nothing is installed or downloaded without a person's yes: `octo setup` asks first, and `--yes` covers only writing the config and testing the brain.

Scenarios for `octo bench` are not part of this repository. Keep them in a folder of your own.
