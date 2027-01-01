# Install, setup and models

How octo gets onto a machine, how it builds its body from the models it finds there, and how to move from an older version.

[Back to the README](../README.md)

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/englishcompiler/octo/main/install.sh | sh
```

The installer does three things and nothing else:

1. downloads the ready-made `octo` for your system from the latest release and checks it against
   its published checksum (it refuses to install a file that does not match);
2. puts it in `~/.local/bin` (set `OCTO_BIN_DIR` for another folder);
3. runs `octo setup`, described below. `OCTO_NO_SETUP=1` skips that.

| System | What you get |
|---|---|
| macOS 15 or newer on Apple Silicon | The ready-made program. Nothing else is needed. |
| Anything else | The installer builds octo from source, which needs the [Blood](https://github.com/anomalyco/blood) toolchain, version **0.0.25**. Blood is a young, pre-alpha language; the version is pinned because a newer one may not compile this code. Only macOS on Apple Silicon has been tested. |

**Linux.** Install Blood 0.0.25 first; the installer then builds octo. Models come from
llama.cpp, Ollama or LM Studio. For computer use, install DeskDive yourself and give octo three
lines in `[desk]`: how to bring an app to the front (`open`), how to open an address (`go`) and
how to list the apps (`apps`). Voice needs `ffmpeg` with PulseAudio; `octo voice install` knows
the speech runtime for x86_64 and arm64. None of this has been run on Linux by the author.
There is no ready-made Linux program yet: building one on a Mac was tried for x86_64 and arm64
with Blood 0.0.25 and stops at the link step, so it has to be built on Linux itself.

**Windows.** Use WSL2 and follow the Linux notes: coding work and questions need nothing else.
A model server on the Windows side works too, by its address in `[models]`. Computer use does
not work from WSL2, because it cannot see the Windows desktop, and voice needs sound to reach
WSL2 (WSLg). There is no native Windows build, because Blood has none.

To remove octo: delete `~/.local/bin/octo`, `~/.config/octo` (the config),
`~/.local/state/octo` (server logs, the names of apps that opened, and the record of servers octo started) and `~/.local/share/octo`
(the ear, the eye and the speech models),
plus `~/.local/bin/deskdive` and `~/.local/bin/tinyasr-cli` if you installed computer use or
voice. Models belong to their runtimes and stay where those keep them.

### Coming from 0.8.0

Nothing you have set up changes, and no setting has to be touched.

- **The screen says less, and says it once.** A step is one row and its result one row; a
  task closes in a row or two. `/last` shows the long record that used to follow every task.
- **On the desktop the brain can plan a few steps at once.** Up to six exact actions in one
  go, each through the same gate as a single step. See
  [Plans](DESKTOP.md#plans-several-steps-in-one-go).
- **A short file can be written anew.** A hand changes a file line by line; the brain can now
  also ask for a short one (a report, a config, a file an edit left in a mess) to be replaced
  in full. You are shown what goes and what comes, as for any change.
- **Auto mode goes on while the work moves.** A task that uses up its turns gets another
  round of them, three at most (`[limits] rounds`), as long as the round before kept an edit
  or carried out a step on the desktop.
- **Auto mode asks about a command it has no rule for**, where it used to refuse it, when you
  are there to be asked: in the chat, or when octo's input is a terminal. Run from a script, a
  pipe or another program it does not ask, so that it can never sit waiting for an answer: the
  command is not run and the brain is told why, as before. `octo bench` asks nobody anything.
  Read-only mode and the deny list are still a no without a question.
- **`/system` and `/combos` are new**: what this machine is, and which bodies it can run for
  which kind of work. See [Bodies for kinds of work](#bodies-for-kinds-of-work).
- **llama.cpp is a runtime octo can start**, for weights files you put in octo's own models
  folder.
- **A bench that is cut off stops its servers.** In 0.8.0 `octo bench` was the one command
  that could leave a model server running when it was killed.

### Coming from 0.7.0

Nothing you have set up changes. What changes is the end of a session:

- **octo stops what it started, however it ends.** Before, a closed terminal window or a
  killed octo left its model server running and holding memory. See
  [octo owns what it starts](#octo-owns-what-it-starts).
- **`octo up` now warms the body for the next chat.** The chat takes those servers over and
  stops them when it ends. To keep servers up across sessions, as `octo up` used to, set
  `[limits] on_exit = "keep"`; `octo down` then stops them.
- **`octo down` stops every server any octo started**, not only those from `octo up`.
- **A missing runtime is installed on your yes**, when octo knows the one command for it.
- A server an older octo left running is found once more and stopped (`octo down`, or the
  next chat in that project folder).

### Coming from 0.5.0

Nothing you have set up changes, and nothing new is switched on by itself.

- **`octo` wakes the body when the chat opens** and says of each part whether it answers, is
  waking, sleeps until needed, or cannot start and why. Before, the first task found that out.
- **`octo voice install`** adds a sharper ear for English (Peel Listen) and a voice
  (Supertonic): 180 MB to download, 230 MB on disk. **`/handsfree`** then puts the tentacles, auto mode, the ear
  and spoken answers together. See [Voice](VOICE.md).
- **In auto mode fewer steps ask.** A step your own request names (save, print, paste) goes
  ahead, and so does a click found by sight on a control the desktop tool lists. Sending,
  paying, removing and signing in ask as before. `[desk] ask = "always"` brings every question
  back.
- **Model servers rest.** After ten minutes unused in a chat, octo stops the servers it started
  and starts them again on your next request (`[limits] rest_minutes`, `/rest`).
- The brain is now told the names of the apps on the machine, and octo keeps the names of apps
  that opened in `~/.local/state/octo/`. Names only.

### Coming from 0.4.0

Nothing you have set up changes. What is new is optional:

- `octo eye install` gives the tentacles [sight](DESKTOP.md#sight-an-eye-for-the-window): a 1.0 GB model
  that finds buttons an app does not name. Without it they work as before, by name only.
- A model you put in the `tentacle_see` slot yourself can say how it names a place
  (`point = "share"`, `"point_2d"` or `"xy"` in its `[models]` table). The default is what
  0.4.0 expected.
- octo now waits for a model server that is still loading before it asks the first question.

Three faults are fixed. A command line or a goal with a character longer than one byte (a
dash, an accented letter, a curly quote) stopped octo outright: the scan of a shell line, the
reading of a goal and the cleaning of pasted text each cut text inside such a character. A web
address opened while the tentacles were in an app that is not a browser left them looking at
that app, not at the browser. And a click on a control without a name could go to a piece of
text that merely held the same sign (a display reading "17" for the "7" key): by name it now
goes only to a control that is pressed, or to a name that is exactly the words.

### Coming from 0.3.0

Install 0.4.0 the same way. Three things read differently:

- `/listen` now keeps the ear open, on a screen of its own: the words show as you speak, and a
  heard task is sent on your yes ("send it", or Enter). The old behaviour, one task into the
  input line, is `/listen once`.
- `/desk` in a chat opens the ear too when it is ready (`[ear] with_desk = false` turns that
  off), and in auto mode the tentacles no longer ask before routine steps.
- `[desk] ask = true` and `ask = false` are still read: they mean `"always"` and `"never"`.

### Coming from 0.2.0

Until 0.2.0 the project was called dr-octo and kept its files under that name. Install the
current version the same way as above, then move the three folders (skip any you do not have):

```sh
mv ~/.config/dr-octo      ~/.config/octo        # the config
mv ~/.local/state/dr-octo ~/.local/state/octo   # server logs
mv ~/.local/share/dr-octo ~/.local/share/octo   # the transcriber's files
```

Or leave them and let the first `octo` build the body again: it asks one question. The old
address of the repository still leads here.

From a checkout:

```sh
git clone https://github.com/englishcompiler/octo && cd octo
blood test                          # the test suite, no models needed
blood build octo.main.main -o octo  # one small binary
sh scripts/anatomy.sh               # checks that no part reaches past its limits
```

## Setup: one question

You do not have to run anything: the first `octo` on a machine notices there is no body yet and
offers to build one.

<p align="center">
  <img src="media/setup.png" width="860" alt="Setup in five steps on one thread: install with one line, type octo, it looks at the runtimes, models and memory on the machine, it asks one question, and it proves the brain with one real start before writing the config. A branch from the third step: with no model on the machine, octo names one that fits and asks once more before downloading it.">
</p>

<p align="center">
  <img src="media/first-run.png" width="860" alt="The first screen on a new machine: no brain yet, and the question whether to build a body now">
</p>

Saying yes runs `octo setup` (which is also a command of its own, and `/setup` inside the chat).
It looks at the machine and writes `~/.config/octo/octo.toml`. It:

1. reads the memory and free disk;
2. finds the model runtimes that are installed (Splash, Fermion, llama.cpp, apfel, Ollama, LM Studio);
3. finds the models already on disk, with their real sizes, and the servers already answering;
4. proposes a body from the models that fit the memory, and says why it chose each;
5. asks **one question**: build this body?
6. starts the brain's model once to check that it answers, that it can call tools (a brain must),
   and how wide its context window really is on this machine;
7. writes the config, keeping any earlier one as a `.bak` copy.

Run it again whenever you add or remove a model: choices you already made are kept while those
models are still there. `octo setup --yes` does not ask.

```
proposed body
  brain: <model> (<runtime>, <size>)
      the largest model that fits on a runtime that can free memory without restarting
  hands: <model> (<runtime>, <size>)
      the largest fitting model on another runtime; octo starts it when a hand works
  legs: <model> (<runtime>)
      small enough to stay loaded next to a large model   (or none: reflex only)
```

The first start of a model can take a while: some runtimes fetch a small helper file of their
own the first time they serve it. octo shows the runtime's latest line every twenty seconds
while it waits, so you can see what is happening.

**On a machine with no model that can be a brain**, setup names the model it suggests for that
much memory, with its download size, and asks one question: get it now? A yes downloads it
(a line each minute says how far it is), tests it, and writes the config, so the machine goes
from nothing to a working body in that one run. A no changes nothing. If the runtime itself is
missing, setup shows the one-line command that installs it and asks before running it.
`--yes` never downloads a model: only your own yes does, or naming the model with
`octo setup --get MODEL`. Run that same command again to carry on a download that was cut short.

*Tested so far with a stand-in runtime that imitates a slow download; a real first-time download
through this path has not been run yet.*

**How "fits" is decided.** A model fits when its weights × 1.15 + 1 GB is at most 70% of the
machine's memory, and it is *heavy* when that is more than a quarter of the memory. octo never
has two heavy models loaded at once. `/models` shows the table for your machine.

| Runtime | Models it serves | octo starts it | Tested here |
|---|---|---|---|
| Splash | GGUF and MLX models from Hugging Face | yes; it can free memory without stopping | yes |
| Fermion | the Neutrino models | yes | yes |
| llama.cpp | a GGUF weights file in octo's own models folder (`~/.local/share/octo/models/`), or every GGUF model on disk when Splash is not installed | yes; octo stops its server to free the memory | yes, with two models |
| apfel | the small model built into macOS 26 | yes | yes |
| Ollama | models pulled with `ollama pull` | yes | **no**: written from its documentation |
| LM Studio | models downloaded in LM Studio | no: start its server yourself | **no** |
| anything else | any server with an OpenAI-style `/v1/chat/completions` | no: setup finds it if it is answering on port 8000, 8001, 8080, 1234 or 11434 | |

### Bodies for kinds of work

One body is not the best for everything. On a 16 GB laptop two large models cannot stay in
memory together, so a second model in the hands makes every change of hands wait for a load;
there, one model in every slot did the most work in the least time
([the runs](MEASURED.md#which-models-for-which-work-090)). With more memory, or a second model
that writes better than the brain, two are worth it. So octo works out, from the models on this
machine and its memory, which bodies it can run:

| Body | What it is | For |
|---|---|---|
| `solo` | the best brain in every slot | most work: code, questions, everyday use. Nothing takes turns in memory, so nothing waits for a load |
| `steady` | the best brain, and a second model in the hands | when a second model writes better than the brain: one plans, the other writes |
| `desktop` | the best brain that fits beside the eye | computer use |
| `light` | the smallest model that can hold a conversation | while other apps need the memory |

| In the chat | From the shell | What it does |
|---|---|---|
| `/system` | `octo system` | The machine as octo sees it: chip, cores, memory free now, swap, disk, power, how much model fits right now, the runtimes, and the body in use. |
| `/combos` | `octo combos` | Each body this machine can run, with its models, the memory it needs at once, and which one octo suggests now and why. |
| `/combo NAME` | | Use that body for this chat. The machine's config is not touched. |
| | `octo setup --combo NAME` | Write that body into the machine's config (after the same question and test as any setup). |

The figures beside a model (tasks passed, tokens a second) are from this project's own task
suite on one 16 GB laptop, and only for models that were run there; see
[Measured](MEASURED.md#which-models-for-which-work-090). A model with no figure has not been
run, which says nothing against it.

**You do not have to start anything, or stop anything.** A chat starts the brain's server when
it opens and the other models when their limbs work, and stops them all when it ends. A single
run (`octo "task"`) does the same for its one task. To have the body warm before a chat, or to
look at it:

| In the chat | From the shell | What it does |
|---|---|---|
| `/up` | `octo up` | Start the body's servers now (large models one at a time: the hands' model waits). |
| `/ps` | `octo ps` | Which models answer, who started them, how much memory their processes hold. |
| `/down` | `octo down` | Stop every server any octo started, and only those. An octo that is still open starts what it needs again on its next request. |

### octo owns what it starts

A model server holds gigabytes. One that keeps running after octo is gone is memory you cannot
see and did not ask for. So octo keeps a record of every server it starts, and the rule is:
**what octo started, octo stops, however octo ends.**

| How octo ends | What happens to the servers it started |
|---|---|
| You leave the chat (`Ctrl+D`, `Ctrl+C` twice) | Stopped. octo says which, and what free memory went from and to. |
| A single run finishes | Stopped, quietly. |
| The terminal window is closed, octo is killed (`kill`, `kill -9`), or it crashes | Stopped by its watcher, within a second or two. A command octo was in the middle of is ended too, and an open microphone is closed. |
| The machine loses power, or the watcher itself is killed | Nothing can run. The next octo you open finds the record, says "took over …", and stops them when it ends. `octo down` does it at once. |

**The watcher** is a small shell process that octo starts beside itself. It does one thing: it
waits until that octo is gone, then runs `octo reap`, which reads the record and stops what is
on it. It uses no memory to speak of and ends with octo.

**The record** is a folder per running octo under `~/.local/state/octo/owned/`, with one small
file per server: its process number and the moment it started. Both are checked before
anything is stopped, because a process number is given out again after a while. A file that
names a process which is no longer that server is only removed.

What octo does **not** stop, and why:

| | |
|---|---|
| A server you started yourself | It is not on the record. `octo ps` shows it as "not octo's", with its process number. If it holds a large model, octo says so when it leaves; if its `[models]` table has a `release` address, octo asks it to give its memory back and leaves it running. |
| A server another open octo is using | Two chats can share one server: the second waits for the server the first is starting, and never starts a second one. When one chat leaves, the server passes to the other, and the last one out stops it. |
| Servers you asked to keep | `[limits] on_exit = "keep"` leaves them up when octo ends, for a quick next start. `octo ps` shows them and `octo down` stops them. |
| Something a hand sent to the background on purpose | A command that ends with `&`, or an editor it opened, is your project's business. |

`octo ps` at any time shows each model, whether it answers, whether octo started it, and how
much memory its processes hold. `/rest` in a chat stops this chat's servers and keeps the chat.
