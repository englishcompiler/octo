This is a Blood package (`package.blood` + `.blood` files), pinned to Blood 0.0.25.
Run `blood guide` for syntax/laws, `blood guide std` for typed stdlib signatures, and `blood guide list` for all topics.
Run `blood check` and `blood test` after edits (both auto-sync disk), then `sh scripts/anatomy.sh`.

The one rule of this codebase: do not widen a part's `needs` row.
- `brain/` may need only `octo.body.Voice`.
- `legs/` may need only `Voice`, `Eyes`, `Ledger`.
- `hands/` may need only `Voice`, `Eyes`, `Grip`, `Ledger`.
- `reflex/` needs nothing: pure functions.
- Real files, processes and HTTP appear only in `spine/live.blood` and `main.blood`.

Anything a model must not be trusted with (permissions, tests, undo, memory) belongs in the spine as plain code, with a test.
