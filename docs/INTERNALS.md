# How octo works inside

Why octo is built like a body, what happens during a task, and how the code keeps the brain from touching anything.

[Back to the README](../README.md)

## Why a body

A single local model that plans, reads, edits and runs commands in one long conversation fills its
window with file dumps and command output, and small models lose the thread. octo splits the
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
| Seven slots: `brain`, `hand_write`, `hand_run`, `leg_find`, `leg_read`, `tentacle_see`, `tentacle_act` | Which model sits in each slot, or `none` for a limb that works by reflex only |
| The brain can only call limbs | Permission mode: `read-only`, `ask`, `auto` |
| Legs can only look | Protected paths, allowed and denied commands |
| Hands act only through the gate | Test command, syntax-check command, turn and memory limits |
| Tentacles reach the desktop only through its own gate, work in one app that you allowed, and cannot touch the project | Whether the tentacles are on at all (off by default), and whether they have sight |
| Only you open the ear; what it heard waits in your input line | Which language pack the ear loads, or your own recorder and transcriber |
| The brain ends a task with `finish` (checked by the tests) or `answer` (a reply) | |

The fixed half is enforced by the compiler, not by a prompt. See [The anatomy lock](#the-anatomy-lock).

## What happens during a task

1. The spine runs the tests once, so the gate knows how things stand and the brain starts with the
   failures in front of it.
2. The brain calls up to three limbs per turn. It must call one: a reply with no limb call is sent
   back.
3. `leg_find` turns a fuzzy request into search strings. The leg may only pick from an index of
   names the project really defines, then the spine searches and reports `file:line`.
4. `leg_read` answers a question about one file. The leg returns line numbers; the spine quotes
   those lines, plus the body of any function the question names. An exact range (`lines: "40-60"`)
   needs no model at all. A file too large to read end to end is filtered first: only the parts
   that mention the question's words go to the leg, and the brain is told to count and filter the
   whole file with a command instead.
5. `hand_write` edits one file, or creates one that is not there yet. For an edit the hand replies
   with search-and-replace blocks, and the spine applies them only if every block matches exactly
   once; for a new file it writes the whole file. The brain can also ask for a short existing
   file (up to about 8,000 characters) to be written anew, with `"whole": true`: the way to
   replace a report or a config, or to repair a file an edit has left in a mess. A longer file
   is changed in parts, because a hand's reply has no room for all of it. The gate then asks you (in `ask` mode), runs
   the syntax check, runs the tests, and **undoes the change if more tests fail than before, or if
   tests that could run before cannot run at all now**.
6. `hand_run` runs the tests, one test file, or one command. "Run the tests" is a reflex and costs
   no model call; so is an exact command line (`grep -c ' 401 ' access.log | sort | uniq -c`),
   which runs as written once the gate allows it.
7. `finish` is only accepted after the gate has run the tests. If they fail, the brain is told so
   and sent back (twice at most). `answer` ends a task that asked for information: the reply is
   printed in full and kept in the run's folder, and no test has to agree with it.
8. The spine also: tells the brain to act after six turns of only looking, stops a brain that
   repeats the same call four times, and waits when free memory drops under the limit.

Every step is written to `.octo/runs/<time>/trace.jsonl`, with a `summary.json` (turns, edits kept
and undone, seconds and tokens per part, how often a reflex had to stand in for a model). The first
version of every changed file is kept there too, which is what `octo undo` restores; a file the
run created is removed by it.

## The anatomy lock

Blood functions declare the services they use, and the compiler refuses any use that is not
declared. octo defines these services (`body/body.blood`):

| Service | What it grants |
|---|---|
| `Voice` | one chat request to the model in a slot |
| `Eyes` | list and read the project's text files |
| `Grip` | change a file, run a command, run the tests: all through the gate |
| `Desk` | read the screen as text, do one action on it: through the desktop's gate |
| `Ledger` | write to the run's trace |
| `Vitals` | read free memory |

and each part's functions carry exactly the row that fits it:

```
octo.brain   needs { Voice }                       // cannot read a file, cannot run anything
octo.legs    needs { Voice, Eyes, Ledger }         // cannot change anything
octo.hands   needs { Voice, Eyes, Grip, Ledger }   // can act, but only by asking the gate
octo.tentacles needs { Voice, Desk, Ledger }       // can use the desktop, cannot touch the project
```

The brain's code has no way to open a file: there is no function it could call. Only `main.blood`
holds the real machine, and it wires real files, processes and HTTP into those services.
`scripts/anatomy.sh` reads every `needs` row in those folders and fails if anyone widens one,
builds a service inside a part, or switches on C calls.

The ear is deliberately not in that table. It is not a service a part could ask for: it is a
function of the spine that only the command line calls, when you type `/listen`, pass
`--listen`, or switch the tentacles on in a chat. The same script fails if any part of the body calls the spine by name, or if
anything but the command line opens the ear.

## Where the ideas come from

octo is new code, not a fork. It borrows ideas that work from open-source agents:

| Idea | Seen in |
|---|---|
| One model plans, another writes the edit; edits as search-and-replace blocks | aider |
| A lead model and a cheaper worker model | Goose |
| A very small system prompt, a JSONL record of each run, `AGENTS.md` as project notes | Pi |
| Per-action permission rules: allow, ask, deny | opencode |
| Approval modes and a run-once mode for scripts | Codex CLI, Claude Code |
| Spoken input that lands in the prompt, to be read before it is sent | dictation tools |
| A small model trained to click in screenshots, beside the planner, in place of a large general one | localdive (its Deixis-0.8B is octo's eye) |
| The click goes to a control the tool lists, not to the bare place a model named | the numbered elements of Freefall and localdive |
| A write whose effect was not seen is not sent again; a planned click is dropped when the window changed under it; "done" needs a look after the last step | NVIDIA's NOCA (its stale-approval and evidence rules; octo does them in plain code, where NOCA uses a second model) |
| Names of what worked before, shown to the model as untrusted data; a test that plays a hijacked model and publishes how many harmful steps get through | Skyfall |
| A fast path for actions, with the planner asked again only where the outcome is unsure: a short plan is handed to the steps that follow it | Alibaba's SkyCUA (octo's desktop plans; every step still passes octo's own gate) |
| A wake word, a short spoken acknowledgement, answers cut down for the ear, a microphone that is off while the assistant speaks | voice assistants in general |

Two things octo did before it met them are also how localdive, Freefall and NVIDIA's NOCA
work, which is some comfort: the app's own list of controls comes first and a picture only for
what the list leaves out, and an approval covers one exact step.

What octo looked at and did not take: Skyfall's single switch after which everything is
allowed, and NOCA's second model as the judge of what is safe.

What is its own: the brain has no tools except its limbs, and that is enforced by the compiler.

## Layout

```
body/     the anatomy: roles, the services, stand-ins for tests
brain/    the prompt, the limb tools, `finish` and `answer`, the conversation
legs/     leg_find and leg_read
hands/    hand_write and hand_run
tentacles/  tentacle_see and tentacle_act
reflex/   no-model helpers: quoting lines, outlines, edit blocks, patterns, test reports,
          the screen's text, the ear's command lines, which desktop step is serious,
          what is said aloud and how a spoken yes is read (voice.blood), start-up trouble (wake.blood),
          what octo owns and what it says when it leaves (owned.blood)
spine/    the loop, the config, and the real machine: gate, voice, eyes, ledger, vitals,
          the desktop's gate (desk.blood), the ear (ear.blood), the eye (eye.blood),
          the speech runtime and the mouth (speech.blood), the record of what octo started and
          the leaving (owned.blood)
term/     what the screen shows, as pure functions: keys, the input line, colours, step rows,
          the web and its motions (voice.blood, paint.blood)
supply/   the model manager: runtime adapters, what fits, proposing a body, the bodies for
          kinds of work and what was measured with a model (not part of the body)
main.blood    the command line, the chat, waking the body
setup.blood   `octo setup`, `models`, `system`, `combos`, `up`, `down`, `ps`, `desk`, `ear`, `eye`
voice.blood   `octo voice`, `octo voice install`
bench.blood   `octo bench`
install.sh    the installer
scripts/      anatomy.sh (the lock), screen_check.sh (the screen in a real terminal),
              boot_check.sh (waking the body, resting), desk_check.sh (the tentacles' gate, end to end),
              hijack_check.sh (a hostile brain, counted, step by step and as plans),
              auto_check.sh (what auto mode does alone: rounds, the command it asks about),
              ear_check.sh (the open ear, end to end),
              handsfree_check.sh (say it, octo does it and answers aloud, end to end),
              exit_check.sh (octo ended in every way, and what is left running),
              fake_desk.py (a stand-in desktop: eight pretend apps), fake_brain.py (a scripted brain),
              fake_server.py (a stand-in model server), term_shot.py (draws a captured screen as a picture)
docs/         the pages the README links to, and DESIGN.md, the design language
docs/media/   the films, the screenshots and the diagrams (src/ draws the diagrams)
examples/storehouse/   a small Python project with two planted bugs and 28 tests
```

About 15,600 lines of Blood, 3,600 lines of tests (250 of them), one 3.8 MB binary. Each folder
has its own `*_tests.blood`; `scripts/anatomy.sh` checks the lock, and the eight check scripts
drive start-up, the screen, the tentacles' gate, a hostile brain, auto mode, the open ear,
hands-free mode and every way of ending octo in a real terminal with stand-ins: no model, no
real screen, no microphone, no sound.

## What octo owns

Every model server octo starts is written down at the moment it is started, so that it can be
stopped whatever becomes of octo:

```
~/.local/state/octo/owned/
  <octo's process number>/     one folder for each octo that is running
    octo                       that octo's note about itself: its start, on_exit, its watcher
    <server's process number>  one file per server: its start time and its model's name
  kept/                        servers `octo up` started, or kept by on_exit = "keep"
```

Beside each octo runs a watcher: a shell loop that waits for that octo to be gone and then
runs `octo reap`, which stops what is in the folder. (The record is the only thing the watcher
has: a state folder removed while an octo is still open leaves that octo's servers running.) Leaving, clearing up after a dead octo,
taking over and `octo down` all work the same way: rename a server's file to a name of your
own, act on the server, then remove the file. A rename happens whole or not at all, so two
octos never act on one server and never lose one between them. A process is stopped only when
its number and its start time both match the file. The rules are the pure functions in
`reflex/owned.blood`; the files and signals are in `spine/owned.blood`.
[What this means for you](SETUP.md#octo-owns-what-it-starts).

## The screen

What each mark, colour and motion means is written down in [the design language](DESIGN.md).

At a terminal, `octo` and `octo "task"` open an interactive screen in two colours, blood red and
white. Piped output, scripts and every other command get plain lines instead (`--plain` or
`OCTO_PLAIN=1` forces them).

| Part | What it does |
|---|---|
| Panel | Shown when the chat opens and by `/status`. A web of eight threads, one for each part of the body, beside the name; then one row per pair of limbs with the model that fills it and what kind it is (local or hosted, large, able to read pictures), then computer use and voice with the command that switches each on. |
| Input line | Edit with the arrow keys, Home/End, Ctrl+A/E/K/U/W and word moves (Alt+arrows). Up and Down recall earlier lines. A backslash before Enter, or Alt+Enter, starts a new line. Pasted text never submits by itself. |
| `/` menu | Typing `/` lists the commands and narrows as you type. Up/Down choose, Tab completes, Enter runs. A long list shows eight rows at a time and follows your choice. |
| Steps | Each limb call is one headline (`●`) and one row of what came back (`⎿`), which also says how: `by reflex`, or the model and what it cost. The brain's closing call gets no row. Housekeeping, such as models handing over memory, only changes the busy row. |
| Changes | Every edit is shown as the file's own lines with their numbers, the removed line in red and the added line in white, with the gate's verdict: kept, or undone and why. |
| Closing rows | A task ends in one or two rows: the verdict with what stayed, then what it cost. `/last` shows the whole record of the last task. |
| Approvals | In `ask` mode an edit or a command waits on a menu: **Yes**, **Yes, and do not ask again in this session** (edits only), **No**. `y`, `a`, `n` and the number keys work too; Esc is No. |
| Busy row | A small web that opens and closes while something works, with which part of the body is working and on which model ("the brain is thinking · MODEL"), for how long, and the hint that Esc stops it. |
| Meter | While work runs, the row under the busy row is a meter: the part of the body and its model, how full the brain's context is ("context 3.1k of 66k (4%)"), and the size and speed of the last answer ("last answer 250 tokens at 20.0 tokens/s"). A limb's model call leaves one line with its seconds, tokens and speed, and the result block adds them up per part ("brain 7 calls 22 s · 17.9k in, 457 out · 20.5 tokens/s"). |
| Ear's screen | With the ear open and nothing typed, the input line gives way to a large web, what the ear is doing, and the words as they are heard. During work the ear has a row of its own. See [Voice](VOICE.md). |
| Status row | The mode, the model in each slot, and the free memory. Shift+Tab steps the mode: ask → auto → read-only. |
| Esc | Stops the work in progress. A model call is cancelled at once; a test run already started is allowed to finish. What was changed so far stays, and `/undo` puts it back. |
| Leaving | Ctrl+D, or Ctrl+C twice, or `/quit`. |

The screen only redraws its last few rows (the input, or the busy row). Everything above is
ordinary output, so your terminal's own scrollback, search and copy keep working.

If octo is ever killed from outside while the screen is open, the terminal can be left without
echo. `stty sane` (typed blind, then Enter) puts it right.

The screenshots and the tour in this file are the program's real output: the screen is captured
as text with its colours and drawn by [`scripts/term_shot.py`](../scripts/term_shot.py). The
diagrams are drawn from the sources in [`docs/media/src`](media/src).
