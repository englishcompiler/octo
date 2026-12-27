# dr-octo

A small command-line coding agent, `octo`, built like a body: **one brain that cannot touch
anything, two hands, two legs, and a spine that keeps the rules.** Each part can be a different
model, and every model can be a free one running on your own machine.

```
you ── octo ──┐
              │
        ┌─────▼──────┐   decides. Has no file or shell access at all:
        │   BRAIN    │   the only thing it can do is call a limb.
        └─────┬──────┘
              │ limb calls
        ┌─────▼──────────────────────────────────────────────┐
        │                      SPINE                         │  code, no model
        │  reflexes · turn-taking · memory guard · the gate  │
        └──┬───────────┬───────────────┬───────────────┬─────┘
           │           │               │               │
      ┌────▼───┐  ┌────▼───┐      ┌────▼────┐     ┌────▼────┐
      │leg_find│  │leg_read│      │hand_run │     │hand_write│
      │ where? │  │ which  │      │ which   │     │ edit one │
      │        │  │ lines? │      │ command?│     │ file     │
      └────────┘  └────────┘      └────┬────┘     └────┬────┘
        look only   look only          └── the gate ───┘
                                     permission · tests · undo
```

## Why a body

A single local model that plans, reads, edits and runs commands in one long conversation fills its
window with file dumps and command output, and small models lose the thread. dr-octo splits the
work the way a body does:

- **The brain holds the goal and decides.** It never sees a whole repository and never types a
  command. It asks a leg to look and a hand to act, and reads short, checked answers.
- **Legs look.** They are cheap models with small windows. They only *point* (at names, at line
  numbers); the spine quotes the real lines from the file, so a leg cannot misquote code.
- **Hands act.** They get one narrow job in a fresh context: edit this file like so, or pick the
  command for this goal. Everything a hand does passes through one gate.
- **The spine is code.** Rules that matter are not left to a model: permissions, running the tests
  after every edit, undoing an edit that makes things worse, refusing to believe "finished" until
  the tests agree, and never loading two large models at once.

The brain is *made* helpless on purpose. A brain that can also edit files will skip its limbs, and
then you are back to one model doing everything.

## What is fixed and what you choose

| Fixed (the anatomy) | Yours to change (`octo.toml`, flags, chat commands) |
|---|---|
| Five slots: `brain`, `hand_write`, `hand_run`, `leg_find`, `leg_read` | Which model sits in each slot, or `none` for a limb that works by reflex only |
| The brain can only call limbs | Permission mode: `read-only`, `ask`, `auto` |
| Legs can only look | Protected paths, allowed and denied commands |
| Hands act only through the gate | Test command, syntax-check command, turn and memory limits |

The fixed half is enforced by the compiler, not by a prompt. See [The anatomy lock](#the-anatomy-lock).

## Words used here

| Word | Meaning |
|---|---|
| **slot** | One of the five places a model can sit. |
| **limb** | A leg or a hand. The brain's only tools. |
| **reflex** | Something the spine does with plain code, no model: quoting exact lines, searching, running the tests. |
| **gate** | The one place where files change and commands run. It checks permission, runs the tests, and undoes. |
| **heavy model** | A model that needs the machine's memory to itself. octo never has two loaded at once. |
| **run** | One task from start to end. Its record lives in `.octo/runs/<time>/`. |

## Install

dr-octo is written in [Blood](https://github.com/anomalyco/blood), pinned to version **0.0.25**.
Blood is a young, pre-alpha language: it is pinned because a newer release may not compile this
code. It builds on macOS (Apple Silicon) and Linux.

```sh
# 1. Install the Blood toolchain (see its README), then:
git clone https://github.com/englishcompiler/dr-octo && cd dr-octo
blood test                          # the test suite, no models needed
blood build octo.main.main -o octo  # one small binary
sh scripts/anatomy.sh               # checks that no part reaches past its limits
# 2. Put ./octo somewhere on your PATH.
```

You also need at least one model server that speaks the OpenAI chat API
(`/v1/chat/completions`). The brain's model must support tool calls.

## First run

```sh
cd your-project
octo init      # writes a starter octo.toml: edit the models and the test command
octo doctor    # is every slot's model reachable? is there enough memory?
octo "The tests are failing. Find the causes and fix them."
```

`octo` with no task opens a chat, where each line is a task and the brain remembers the earlier
ones:

```
octo> why does test_bulk_discount fail?
octo> fix it
octo> /mode auto
octo> /model legs=none
octo> /undo
```

| Command | What it does |
|---|---|
| `octo "task"` or `octo -p "task"` | Run one task and exit. Exit code 0 only when the brain finished **and** the tests pass. |
| `octo` | Chat. `/status`, `/model SLOT=MODEL`, `/mode MODE`, `/undo`, `/runs`, `/new`, `/quit`. |
| `octo doctor` | Check models, config and memory. Exit code 1 if something is missing. |
| `octo init` | Write a starter `octo.toml`. |
| `octo undo` | Put back every file the last run changed. |
| `octo runs` | List earlier runs and how they ended. |

Flags: `--dir PATH`, `--config PATH`, `--mode MODE`, `--set SLOT=MODEL` (repeatable), `--turns N`,
`-q` (result only).

## Configuration

One file, `octo.toml`, looked for in the project folder and then in `~/.config/dr-octo/`.

```toml
[body]
brain      = "big"
hand_write = "coder"
hand_run   = "coder"
leg_find   = "small"     # or "none": plain search
leg_read   = "small"     # or "none": the brain reads whole files itself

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
protect = ["tests/", ".git/", ".env*"]
allow_run = ["python3 *", "ls*"]
deny_run = ["*sudo *", "*rm -rf*", "*git push*"]

[project]
test = "python3 -m unittest discover -s tests -t ."
test_one = "python3 -m unittest {file}"
check = "python3 -m py_compile {file}"

[limits]
turns = 20
min_free_percent = 15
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

**Project notes.** If the project has an `AGENTS.md`, its first 1,500 characters are given to the
brain as notes.

## What happens during a task

1. The spine runs the tests once, so the gate knows how things stand and the brain starts with the
   failures in front of it.
2. The brain calls up to three limbs per turn. It must call one: a reply with no limb call is sent
   back.
3. `leg_find` turns a fuzzy request into search strings. The leg may only pick from an index of
   names the project really defines, then the spine searches and reports `file:line`.
4. `leg_read` answers a question about one file. The leg returns line numbers; the spine quotes
   those lines, plus the body of any function the question names. An exact range (`lines: "40-60"`)
   needs no model at all.
5. `hand_write` edits one file. The hand replies with search-and-replace blocks; the spine applies
   them only if every block matches exactly once. The gate then asks you (in `ask` mode), runs the
   syntax check, runs the tests, and **undoes the edit if more tests fail than before**.
6. `hand_run` runs the tests, one test file, or one command. "Run the tests" is a reflex and costs
   no model call.
7. `finish` is only accepted after the gate has run the tests. If they fail, the brain is told so
   and sent back (twice at most).
8. The spine also: tells the brain to act after six turns of only looking, stops a brain that
   repeats the same call four times, and waits when free memory drops under the limit.

Every step is written to `.octo/runs/<time>/trace.jsonl`, with a `summary.json` (turns, edits kept
and undone, seconds and tokens per part, how often a reflex had to stand in for a model). The first
version of every changed file is kept there too, which is what `octo undo` restores.

## The anatomy lock

Blood functions declare the services they use, and the compiler refuses any use that is not
declared. dr-octo defines five services (`body/body.blood`):

| Service | What it grants |
|---|---|
| `Voice` | one chat request to the model in a slot |
| `Eyes` | list and read the project's text files |
| `Grip` | change a file, run a command, run the tests: all through the gate |
| `Ledger` | write to the run's trace |
| `Vitals` | read free memory |

and each part's functions carry exactly the row that fits it:

```
octo.brain   needs { Voice }                       // cannot read a file, cannot run anything
octo.legs    needs { Voice, Eyes, Ledger }         // cannot change anything
octo.hands   needs { Voice, Eyes, Grip, Ledger }   // can act, but only by asking the gate
```

The brain's code has no way to open a file: there is no function it could call. Only `main.blood`
holds the real machine, and it wires real files, processes and HTTP into those five services.
`scripts/anatomy.sh` reads every `needs` row in those three folders and fails if anyone widens one,
builds a service inside a part, or switches on C calls.

## Where the ideas come from

dr-octo is new code, not a fork. It borrows ideas that work from open-source agents:

| Idea | Seen in |
|---|---|
| One model plans, another writes the edit; edits as search-and-replace blocks | aider |
| A lead model and a cheaper worker model | Goose |
| A very small system prompt, a JSONL record of each run, `AGENTS.md` as project notes | Pi |
| Per-action permission rules: allow, ask, deny | opencode |
| Approval modes and a run-once mode for scripts | Codex CLI, Claude Code |

What is its own: the brain has no tools except its limbs, and that is enforced by the compiler.

## Layout

```
body/     the anatomy: roles, the five services, stand-ins for tests
brain/    the prompt, the five limb tools, the conversation
legs/     leg_find and leg_read
hands/    hand_write and hand_run
reflex/   no-model helpers: quoting lines, outlines, edit blocks, patterns, test reports
spine/    the loop, the config, and the real machine: gate, voice, eyes, ledger, vitals
main.blood    the command line
examples/storehouse/   a small Python project with two planted bugs and 28 tests
```

About 2,800 lines of Blood, 700 lines of tests, one 2.4 MB binary. Each folder has its own `*_tests.blood`.

## Measured

Small samples, one laptop with 16 GB of memory, three free local models: a 2-bit quantised model
as the brain (its server can release memory on request), a code model for both hands (started on
demand), and a small on-device model for both legs.

Task: `examples/storehouse` (545 lines of Python, 28 tests, 8 failing because of two planted bugs).
Prompt: *"The tests are failing. Find the causes and fix them."*

| Legs | Runs | Both bugs fixed | Time per run | Brain turns | Lowest free memory |
|---|---|---|---|---|---|
| small model | 6 | 6 | 69 to 119 s | 7 to 11 | 13 to 14% |
| none (reflex only) | 3 | 3 | 46 to 77 s | 6 | 21% |

What these numbers do and do not show:

- The body holds together on real local models: every run ended with all 28 tests passing, and
  the hands' server was started and stopped around each edit so the two large models never shared
  memory.
- On this small task the model legs cost time and memory and did not raise the success rate. They
  should start to pay off when files are too large for the brain to read; that is not measured yet.
- No edit was undone and no `finish` was pushed back in these runs, so those two rules have been
  exercised by the test suite only, not yet by a real model mistake.
- There is no comparison with a single model working alone on the same task.

## Limits, honestly

- **It is as smart as its brain.** Limbs save the brain reading time and window space. They do not
  add reasoning.
- **Model calls are the slow part.** A fast language does not make a task faster; it makes the
  harness small, quick to start, and light on memory.
- **Blood is pre-alpha.** The toolchain is pinned. Expect to adjust the code when you move to a
  newer Blood.
- **Tests are the judge.** Without a `test` command the gate can still protect paths and ask you,
  but it cannot tell a good edit from a bad one.
- **One edit at a time, one file per edit.** There is no parallel work and no multi-file refactor
  tool.
- **Not a sandbox.** `allow_run` commands run as you, in your project folder. Keep the list short.

## License

MIT
