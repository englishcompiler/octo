# Configuration

Every setting in `octo.toml`, with its default.

[Back to the README](../README.md)

## Configuration

Two files with the same format, the second laid over the first:

| File | Holds | Needed? |
|---|---|---|
| `~/.config/octo/octo.toml` | the machine: models, which model sits in which slot, your usual permissions | one of the two must name a brain |
| `./octo.toml` in the project | what differs for this project: its test command, its own permissions | optional |

A key the project's file names wins; everything else stays as the machine's file has it.
`--config PATH` uses another file in place of the machine's.

```toml
[body]
brain      = "big"
hand_write = "coder"
hand_run   = "coder"
leg_find   = "small"     # or "none": plain search
leg_read   = "small"     # or "none": the brain reads whole files itself
# tentacles = "coder"    # optional: a model for tentacle_see and tentacle_act (default: reflex only)
# tentacle_see = "big"   # optional: a model marked vision = true gives the tentacles sight

[desk]                   # the tentacles; see docs/DESKTOP.md
enabled = false          # true switches them on for every run (or use --desk for one run)
ask = "serious"          # in auto mode: "serious" asks before a step that sends, buys, removes or signs
                         # in; "always" asks before every action; "never" asks nothing
# instant = false        # send every request to the brain (default: a request that is one routine step,
                         # such as "open the calculator" or "scroll down", is done by plain code at once)
# review = "octo"        # who asks about a step the desktop tool wants confirmed: "octo" (one question, in
                         # octo's menu) or "tool" (the tool's own overlay asks as well)
# go = "xdg-open {url}"  # your own way to open a web address (built in on macOS)
# command = "deskdive"   # the desktop tool to drive
# open = "wmctrl -a {app}"   # your own way to bring an app to the front (built in on macOS)
# apps = "ls ~/Applications"  # your own way to list the apps here, one name a line. The brain is given
                         # the names, so it opens the right app the first time (built in on macOS:
                         # the Applications folders; on Linux: the desktop entries)
# wake = "show-controls {app}"   # your own way to ask an app to show its controls to the desktop tool
                         # (built in on macOS); "off" never asks
# eye = "auto"           # "auto": the eye from `octo eye install` gives the tentacles sight when the
                         # tentacle_see slot is empty; "off": it stays out of the body

[ear]                    # voice input; see docs/VOICE.md. Every line here is optional
# engine = "auto"        # "auto": Peel Listen for English when `octo voice install` has put it there,
                         # else TinyASR; "peel" or "tinyasr" to choose
# pack = "en-ru-uk"      # the TinyASR language pack to load
# language = "en"        # which of its languages to expect; leave out for every language in the pack
# seconds = 60           # the longest one recording may be, for /listen once
# pause = 1000           # with the ear kept open: this many milliseconds of silence end a sentence
# quiet = 35             # how many decibels under full volume still count as silence
# wake = "octo"          # only what starts with this word counts ("octo, search for flights")
# confirm = false        # with the ear kept open: send each sentence when you pause, without waiting for your yes
# live = false           # do not show the words while you speak
# source = "-f avfoundation -i :1"   # another microphone, as ffmpeg options
# with_desk = false      # do not open the ear when the tentacles are switched on
# barge_in = false       # do not listen while octo speaks (default: with a wake word set, saying it cuts in)
# listen = "my-recorder {wav}"       # your own recorder for the open ear: records one sentence, then leaves
# record = "ffmpeg -f avfoundation -i :default -ar 16000 -ac 1 -y {wav}"   # your own recorder: one command that stops when it reads q
# transcribe = "whisper-cli -f {wav}"   # your own transcriber: any command that prints the words of {wav}

[mouth]                  # spoken answers; see docs/VOICE.md. Every line here is optional
# voice = "auto"         # "auto": atlas-tts when installed, else Supertonic when installed, else the
                         # system's voice; "atlas"; "model" (Supertonic); "system"; "off"
# say = "my-tts {text}"  # your own program that says {text} aloud
# speak = true           # read answers aloud in an ordinary chat too, not only in hands-free mode

[models.big]
url = "http://127.0.0.1:8000/v1"
model = "the-model-id-your-server-expects"
context = 66000          # tokens; the spine trims the brain's conversation to fit
heavy = true             # needs the machine's memory to itself
release = "http://127.0.0.1:8000/v1/memory/release"   # POST here frees its memory

[models.coder]
url = "http://127.0.0.1:8001/v1"
model = "coder-model"
heavy = true
start = "your-server serve coder-model --port 8001"   # octo starts it when a hand works

[models.small]
url = "http://127.0.0.1:11434/v1"
model = "small-model"
context = 4096           # legs get the file in chunks that fit this

[permissions]
mode = "ask"
# protect, allow_run and deny_run have careful defaults (below). Name them to change them.

[project]
# All three are optional: see "Tests and checks are found for you".
test = "python3 -m unittest discover -s tests -t ."
test_one = "python3 -m unittest {file}"
check = "python3 -m py_compile {file}"

[limits]
turns = 20
# rounds = 3             # auto mode only: a task that uses up its turns goes on for another round
#                        # of them while the work moves (an edit that stayed, or a step carried out
#                        # on the desktop, in the round before). A round that changes nothing ends it.
min_free_percent = 1     # below this much free memory the spine first stops idle models, then waits, then stops.
#                        # 1 nearly switches the rule off: a full machine gets slow before octo steps in.
#                        # Set 15 or so if you would rather have a task stop than the machine slow down.
# rest_minutes = 10      # in a chat: stop the model servers octo started after this long unused (0: never)
# on_exit = "stop"       # when octo leaves: stop the model servers it started and free their memory.
#                        # "keep" leaves them up for a quick next start; `octo down` stops them.
```

**Models.** Any OpenAI-compatible server works: a local runtime, or a hosted one (set `key_env` to
the name of the environment variable that holds its key). Two slots can share a model.

**Why `heavy`, `start` and `release`.** On a laptop, two large models do not fit in memory
together. Mark each large model `heavy` and tell octo how to get its memory back: a `release` URL
if the server can unload on request, or a `start` command if octo should start the server when
that limb works and stop it when another heavy model takes over. The spine hands memory over
before every call, so only one heavy model is ever loaded.

**Permission modes.**

| Mode | Edits | Commands | Tests |
|---|---|---|---|
| `read-only` | refused | refused | run |
| `ask` | shown as a diff, applied on `y` | `allow_run` runs; anything else asks | run |
| `auto` | applied, then judged by the tests | `allow_run` runs; anything else is refused | run |

In every mode `protect` paths are never changed and `deny_run` commands never run. A model cannot
talk its way past either: the check is a string match in the gate, made after the model has spoken.

**The defaults.**

- `protect`: `tests/`, `test/`, `*_test.go`, `*.test.js`, `*.test.ts`, `test_*.py`, `.git/`, `.env*`
  and octo's own `.octo/`. Tests are the judge, so no hand may edit them.
- `allow_run`: commands that only look and count: `grep`, `rg`, `awk`, `sed -n`, `sort`, `uniq`,
  `wc`, `head`, `tail`, `cut`, `tr`, `cat`, `ls`, `find`, `jq`, `diff`, `du`, `nl`, `column`, `echo`.
- `deny_run`: `sudo`, `rm -rf`, `git push`, `git reset --hard`, piping a download into a shell, and
  the ways a looking command can write or start another (`find -exec`/`-delete`, `sed -i`,
  `sort -o`, awk's `system()` and its output redirection).

**How a command is checked.** The gate takes the line apart at `|`, `;` and `&`. *Every* part must
match `allow_run`, so `grep x f | sh` does not pass on the strength of its first word. A line that
redirects output to a file, uses command substitution, names a path outside the project (`/…`,
`~`, `../`) or a hidden file needs your yes in `ask` mode and is refused in `auto`. This catches
mistakes; it is not a sandbox.

**Tests and checks are found for you.** With no `test` key, octo looks at the project's file
names: `go.mod` → `go test ./...`; `Cargo.toml` → `cargo test`; `*.test.js` → `npm test` or
`node --test`; `tests/test_*.py` → `unittest` (or `pytest` when there is a `conftest.py`);
`tests/run.sh` → `sh tests/run.sh`. `octo doctor` shows what it found; `test = "off"` stops it
looking. The syntax check after an edit is picked by the file's ending (`.py`, `.go`, `.js`,
`.sh`, `.json`) unless `check` names one command for all files, or `"off"`. Test results from
unittest, pytest, `go test`, `node --test`, TAP and plain `PASS`/`FAIL` lines are understood, so
the gate can count failures before and after an edit.

**Project notes.** If the project has an `AGENTS.md`, its first 1,500 characters are given to the
brain as notes.
