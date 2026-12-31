# Voice

The ear and the mouth: talking to octo, hearing it answer, and working hands-free.

[Back to the README](../README.md)

## Hands-free: say it, and octo does it and answers

```sh
octo voice install    # once: a sharper ear for English and a voice (180 MB to download, 230 MB on disk)
octo --hands-free     # or /handsfree inside a chat
```

Hands-free mode is octo as a partner you talk to while you do something else. It switches four
things on together:

| Part | In hands-free mode |
|---|---|
| The tentacles | On: octo can open an app or a web page, look, click and type. |
| Auto mode | Routine steps go ahead. A step that sends, pays, removes or signs in still waits for your yes. |
| The ear | Open, with a wake word. Say "octo, …" and the sentence is sent when you pause: there is no "send it". |
| The mouth | octo says "Okay, I am on it." when it starts, tells you the result in a sentence or two, and asks its questions aloud. |

A session sounds like this (a run on the stand-in desktop with a scripted brain; the README has
one with the real brain):

> **You:** Octo, open the notes app and add milk to the shopping list, then save it.
> **octo:** Okay, I am on it. … Milk is on the shopping list, and the note is saved.
> **You:** Octo, search for flights to Vietnam and book one.
> **octo:** Right, I will do that now. … May I click Book now, in Browser? I ask because book is on the control. Say yes or no.
> **You:** No.
> **octo:** I found flights to Vietnam. Nothing was booked.

**What you can say.**

| You say | What happens |
|---|---|
| "octo, " and a task | It is carried out. While octo works, a second task is kept and done next. |
| "octo" and nothing more | octo shows "yes? go on", and what you say in the next 8 seconds needs no wake word. |
| "octo" while it is speaking | It stops speaking and listens: the same 8 seconds. |
| "octo, how is it going?" while it works | One sentence on what it is doing and for how long, from plain code: the brain is not interrupted. |
| "octo, actually …", "also …", "wait, …", "no, …" while it works | The sentence goes to the brain before its next step and changes the task under way. |
| "yes", "go ahead", "do it", "sure" · "no", "cancel", "don't" | The answer to a question octo asked aloud. Only a short, plain yes or no counts; anything else leaves the question open, and you can always answer at the keyboard. |
| "octo, stop" | The work under way stops, as with Esc. |
| "octo, stop listening" | The ear closes. `/handsfree` ends the mode and puts your earlier mode back. |

The wake word is matched loosely on purpose: a recogniser often writes "Okto" or puts a stray
first word in front. One wrong letter, or one word before it, still counts; a different word
("auto", "doctor") does not. `[ear] wake` sets another word.

**What octo will not do on its own.** The same plain code decides this as in auto mode at the
keyboard ([what is asked](DESKTOP.md#auto-mode-what-is-asked-and-what-is-not)): anything that
sends, pays, books, removes or signs in; every step in a terminal, in the system's settings or in
a password manager; and a web address you did not name. One thing is new in 0.6.0: a step your
own request names is yours to have. "…and save it" lets Save go ahead; "erase" and "send" are
never waved through that way.

### Talking over and around octo (0.7.0)

Speech models that listen and speak at once ("full duplex") need tens of gigabytes of memory or
a graphics card; none of the open ones runs beside a brain in 16 GB. octo keeps its three small
parts (an ear, a brain, a mouth) and takes the habits that make such a model pleasant, each as
plain code with a test:

| Habit | How octo does it |
|---|---|
| You can cut in. | While octo says an answer the ear stays open. Say "octo": it stops speaking and listens. Only the name cuts in, not a whole sentence, because that is what a small ear reliably hears under another voice ([measured](MEASURED.md#talking-over-and-around-octo-070)). |
| It does not answer itself. | The mouth tells the ear the words it is saying. Those words are taken off the front of what is heard for 15 seconds, and an utterance that is only their echo is dropped. |
| It does not jump in mid-sentence. | A task that stops on a joining word ("…and", "…to the", a trailing comma) waits up to 3.5 seconds for its rest and is sent whole. |
| It hears what you meant. | "um" and "uh" are dropped, and a restart counts once: "open Safari, actually open Notes" is sent as "open Notes". |
| You can steer it mid-task. | See the table above: a question about progress is answered at once, a correction reaches the brain before its next step, anything else waits its turn. |
| It answers at once. | The few short sentences octo says when it takes a task are kept as sound clips after their first use, so the acknowledgement starts in a fiftieth of a second, not after the voice model has run. |

**While octo asks a question the microphone is off**, as before: a spoken yes or no must be
yours, said after the question. The screen says "not listening: octo is speaking". Cutting in
needs a wake word, so outside hands-free mode (or with `[ear] wake` unset) octo is not listened to
while it speaks at all; `[ear] barge_in = false` gives that behaviour everywhere. Esc cuts any
speech short.

With loudspeakers the ear hears octo's own voice; with headphones it does not. Both were tried
with sound files only: no real microphone or loudspeaker has been in the loop yet.

### The mouth

The mouth is one command that says a sentence aloud. `octo voice` shows which one is in use.

| `[mouth] voice` | What speaks |
|---|---|
| `"auto"` (default) | atlas-tts when `octo voice install atlas` has put it there; else Supertonic when `octo voice install` has; else the system's own voice. |
| `"atlas"` | [atlas-tts](https://huggingface.co/devpatel19/atlas-tts), a very small text-to-speech model (Apache-2.0, 10 MB, English, one voice): one program of its own, no runtime. Apple Silicon Macs and x86_64 Linux; needs Perl. |
| `"model"` | [Supertonic](https://huggingface.co/Supertone/supertonic), a small text-to-speech model (MIT, 85 MB), through the sherpa-onnx runtime. |
| `"system"` | `say` on macOS, `espeak-ng` or `spd-say` on Linux. |
| `"off"` | Nothing: answers stay on screen. |

`[mouth] say = "my-tts {text}"` uses your own program instead, and `[mouth] speak = true` has
answers read aloud in an ordinary chat too. What is said is cut down for the ear: no code, no
tables, no paths, at most two or three sentences, and "The rest is on screen." when there was
more.

How the voices compare, measured on this project's own sentences (five answers, 48 words, each
spoken and then transcribed again by the ear; fewer wrong words means clearer speech):

| Voice | Size | Words wrong of 48 | Time to make 18 s of speech |
|---|---|---|---|
| Supertonic (the default model) | 85 MB | 1 | 1.8 s |
| atlas-tts (`octo voice install atlas`), on another set: 14 of octo's sentences, 132 words | 10 MB | 0 of 132 (Supertonic: 4 on that set) | 0.015 s for an 11 s clip (Supertonic: 0.41 s) |
| Piper, a British male voice | 63 MB | 2 | 6.9 s |
| Kitten nano | 25 MB | 3 | 4.7 s |
| The macOS system voice | 0 | 3 | 5.6 s |

**The faster voice.** `octo voice install atlas` adds atlas-tts and octo speaks with it from
then on. It makes any sentence in about a hundredth of a second, where Supertonic takes about a
third of a second, and it says one-word answers ("Yes.", "Done.") clearly, which Supertonic
sometimes mumbles. It has one voice, and by its author's own account it is not the most natural
one: listen, and set `[mouth] voice = "model"` if you prefer Supertonic. What octo downloads is
its author's ready-made program at one pinned commit, checked against a checksum; built from the
source published beside it, that program gave the same sound byte for byte
([measured](MEASURED.md#talking-over-and-around-octo-070)).

### Two ears

| `[ear] engine` | What turns sound into words |
|---|---|
| `"auto"` (default) | Peel Listen for English when it is installed, else TinyASR. |
| `"peel"` | [Peel Listen 1](https://huggingface.co/BananaPeelLabs/peel-listen-1) (Apache-2.0, 46 MB, English only), through the sherpa-onnx runtime. |
| `"tinyasr"` | TinyASR, Telegram's recogniser: twelve language packs. See [the transcriber](#the-ear-talking-to-octo) below. |

On thirty spoken commands of the kind octo gets (243 words, synthetic voices): TinyASR got 4
words wrong in 3.5 s; Peel Listen got none wrong in 0.9 s. Peel heard the wake word "octo" in 7
of 8 tries across voices; TinyASR wrote "Doctor" for one voice and dropped very short phrases.
A third engine, Cohere's Transcribe 2 in its smallest form (516 MB), was tried as well: on the
runtime version octo pins, its ready-made package returned no text for any file, so it is not
offered.

**`octo voice install`** asks first, then downloads three things into
`~/.local/share/octo/speech` and checks each against a checksum written in octo's source:
the [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) runtime 2.0.4 (Apache-2.0, a separate
program octo starts; there are builds for macOS and Linux, on Apple Silicon, Intel and Arm),
Peel Listen 1, and the Supertonic voice. It took 45 seconds on the author's connection.
Undo: delete that folder.

**What is tested, and what is not.** All of the above ran end to end with the real Peel Listen
and the real Supertonic voice, on a stand-in desktop, with sentences spoken by the computer's
own voices into a pretend microphone, and with a stand-in for the sound player, so nothing was
played aloud: the spoken task, the acknowledgement, the spoken result, the spoken question and
the spoken "no" that stopped a booking. What octo's mouth said was checked by transcribing it
again. Two sessions ran with the real local brain as well (a 2-bit model): five spoken tasks,
three questions asked aloud, two answered with a spoken yes and one with a spoken no; the
numbers are in [Measured](MEASURED.md#hands-free-with-the-real-brain-060).
[`scripts/handsfree_check.sh`](../scripts/handsfree_check.sh) runs the whole mode with
stand-ins on every change.

**A voice that sometimes says nothing.** The voice model starts each clip from random noise.
For a phrase of one to three words, about one clip in twenty came out silent or mumbled
("On it." 4 of 64, "Stopped." 5 of 30); for a sentence of four words or more, none of 198 did.
So octo's acknowledgements are short sentences, not two words, and every clip is measured
before it is played: one that is too quiet is made again, twice at most.
**Not tested: a real microphone, a real voice, a real loudspeaker, a real room.** In particular,
muting the microphone while octo speaks is how an echo is avoided, and that has not met a real
loudspeaker yet.

## The ear: talking to octo

You can say a task instead of typing it. The ear records the microphone and turns the recording
into text on your own machine. It works in two ways:

- **`/listen` keeps the ear open.** The input line gives way to the ear's own screen: a large
  web, what the ear is doing, and the words as they are recognised. When you pause, the sentence
  stands there and waits for your yes. This is how computer use is meant to be driven: switching
  the tentacles on in a chat opens the ear too, when it is ready.
- **`/listen once` takes one task into the input line.** You read it, change it where it
  misheard, and press Enter. Nothing is sent before that.

<p align="center">
  <img src="media/ear.gif" width="860" alt="The ear's screen: a large red web beside the name octo. The state changes from listening to hearing you, the words of the sentence appear while it is spoken with their last letters still in cipher, and when the speaker pauses the whole sentence stands there, waiting for a yes.">
</p>

*The real screen and the real TinyASR, on a sentence spoken by the system's own voice from a
file. No microphone was open.*

**What the screen tells you.** Beside the web, one line says what the ear is doing right now:

| It says | Meaning |
|---|---|
| `○ listening` | The microphone is on and nothing is being said. |
| `● hearing you` | Speech has started. The words so far show on the line below and are redone about twice a second; the last letters stay in cipher because they may still change. |
| `turning it into words` | You paused: the whole sentence is transcribed once more, in full. |
| `❯ heard · waiting for your yes` | The sentence is yours to send, add to, change or drop. |
| `not listening: a question is open` | octo is asking you something. The microphone is off until you have answered at the keyboard. (In hands-free mode the question is spoken and the microphone stays on for your yes or no.) |
| `◉ not listening: octo is speaking` | The mouth is speaking, and the microphone is off so that octo does not hear itself. |

Under it stand the engine that turns sound into words ("TinyASR · en-ru-uk (en)", or the program
you set) and the time the ear was opened. Opening and closing are written into the conversation
as well ("ear open 14:02 · …", "ear closed 14:31: the microphone is off."), and the status row
says "ear open" for as long as it is. The web moves with the ear: it turns slowly while the ear
waits, breaks into cipher while you speak, and pulses while octo speaks
([the design language](DESIGN.md) lists every motion).

**Nothing is sent before your yes.** A heard sentence is a draft:

| You | What happens |
|---|---|
| say "send it", "yes", "go ahead", or press Enter | The sentence is sent as the task, marked "heard by the ear, sent on your yes". |
| keep talking | What you say is added to the sentence. |
| start typing | The input line comes back with the sentence in it, to correct by hand. |
| say "scrap that", "cancel", or press Esc | The sentence is dropped. |

<p align="center">
  <img src="media/ear-heard.png" width="860" alt="The ear's screen after the speaker paused: the web is still, the state reads heard, waiting for your yes, and the whole sentence stands under it with the ways to send, drop, add to or change it.">
</p>

`[ear] confirm = false` sends each sentence when you pause, without the yes. `[ear] live = false`
switches the words-while-you-speak off: the sentence then appears when you pause.

While octo is working, the ear has a row of its own under the busy row:

| You say | What happens |
|---|---|
| a task | It is kept ("kept for when this is done") and offered for your yes when the work under way is done. |
| "stop", "cancel", "never mind" | The work under way stops, as with Esc. A task that was waiting is dropped too. |
| "stop listening", "close the ear" | The ear closes. `/listen off` does the same. |
| one word alone, a cough | Nothing. One word by itself is a stray sound far more often than an instruction. |

A sentence ends when you pause for a second (`[ear] pause`, in milliseconds). How quiet counts
as silence is `[ear] quiet` (35 means 35 decibels under full volume; raise it in a noisy room).
In a room where other people talk, give the ear a word to wait for: with `[ear] wake = "octo"`
only what starts with "octo" counts ("octo, search for flights"). Try `/listen once` first to
see how your recogniser spells the word you picked. `[ear] source` names another microphone, as
ffmpeg options; `[ear] with_desk = false` keeps `/desk` from opening the ear.

<p align="center">
  <img src="media/listen.png" width="860" alt="After /listen once the ear is open; when the person has finished speaking, the sentence it heard stands in the input line, not yet sent.">
</p>

*This screen is from the tour (recorded with 0.3.0, where this was plain `/listen`; it is
`/listen once` now). A synthetic voice file was played to the recorder in place of a microphone.*

```sh
octo ear install     # builds the transcriber and fetches the English pack (see below)
octo ear             # is everything in place?
octo --listen        # open a chat with the ear already open: say each task
```

Inside a chat, `/listen once` opens the ear for one task:

```
❯ /listen once
The ear is open: speak now. Enter ends the recording; n throws it away.
Finished speaking?
❯ 1. Done: use what I said
  2. Throw it away
────────────────────────────────────────────────────────────────
❯ list the files in this folder and tell me which is the largest      (Enter sends it)
```

**With the tentacles.** The ear is only another way to give a task, so it works with every limb.
`octo --desk` in a chat is computer use by voice: the ear opens with the tentacles, you say what
you want done on screen, and you are still asked at the keyboard before every action (in auto
mode, before every serious one). Outside hands-free mode the gate's questions are never answered
by voice: the microphone is off while one is open.

**The transcriber.** By default the ear uses [TinyASR](https://huggingface.co/TelegramMessenger/TinyASR),
the speech recognition Telegram built for its apps: about 35 MB per language pack, running on the
processor with no network. It is a separate program under the GPL-3.0 licence. octo does not
contain it; it only runs it, the way it runs your test command, so octo keeps its own licence.
There is no ready-made download of it, so `octo ear install` builds it, after asking:

1. It fetches the source of a small command-line program around Telegram's engine at one pinned
   commit ([telegram-offline-asr-tinyasr](https://github.com/aminghaseminia/telegram-offline-asr-tinyasr)).
   The engine inside is Telegram's own ([dkaraush/tinyasr](https://github.com/dkaraush/tinyasr)),
   its source unchanged, at the commit Telegram's Android app shipped.
2. It builds that program with no network. Your own Rust compiler is used when it can do it;
   otherwise a temporary one (about 450 MB) is downloaded into the build folder, checked against
   its published checksum, and removed with the folder.
3. It downloads one language pack and the voice detector from the engine's repository and checks
   both against the checksum list in the pinned commit.

What stays on your disk: `tinyasr-cli` (about 1 MB) in `~/.local/bin` and the pack (about 40 MB)
in `~/.local/share/octo/ear`. Recording uses `ffmpeg`, which you install yourself
(`brew install ffmpeg`).

**Languages.** `octo ear install hi-mr-ur` fetches another pack, and `[ear] pack` chooses the one
to load. The packs the pinned engine reads are `ar`, `en-es-it-pt`, `en-fa`, `en-km`, `en-ru-uk`
(the default), `fr-de`, `hi-mr-ur`, `id-ms`, `pl-cs-sk`, `tr-az`, `uz` and `zh`; a pack's name
lists the languages in it. Telegram has published more packs since (Korean and Vietnamese among
them), and newer versions of some of these. They need a newer engine, which has no command-line
program yet.

**Another transcriber or recorder.** Each is one line in `[ear]`, with `{wav}` standing for the
recording (16 kHz, one channel). Any program that prints the words of a WAV file can be the ear.

**The rules the spine keeps here:**

- Only you open the ear: with `/listen`, with `--listen`, or by switching the tentacles on in a
  chat. No model has a tool for it, and no limb can start a program, so nothing a model says can
  switch the microphone on. The anatomy check fails if any code other than the command line
  opens it. While it is open the status row says "ear open".
- What was heard can become a task, a yes or a no to that task ("send it", "scrap that"), "stop",
  or "stop listening", and nothing else. It never becomes a slash command. Outside hands-free
  mode it never answers a question the gate asks: while one is open the microphone is off. In
  hands-free mode a short, plain yes or no answers the question that was just spoken, and nothing
  else that is heard does.
- With the ear open, a heard task waits for your yes and is then sent as if you had typed it and
  pressed Enter, so the same gate stands behind it: in ask mode every edit, command and action still waits for a yes at the
  keyboard. `/listen once` sends nothing until you press Enter.
- A recording is one temporary file. It is deleted as soon as it has been turned into text.
  Nothing leaves the machine. The ear's small loop stops when you close the ear, and when octo
  leaves, however it leaves.
- Keeping the ear open needs the interactive screen. At a plain terminal `/listen` takes one
  task and asks before sending it.

**What is tested, and what is not.** The rules are covered by unit tests. `scripts/screen_check.sh`
drives `/listen once` in a real terminal with a stand-in recorder and transcriber, and
[`scripts/ear_check.sh`](../scripts/ear_check.sh) drives the open ear the same way: the ear's screen
takes the place of the input line, a heard task waits for a yes and is sent on "send it" or
Enter, "scrap that" drops it, more speech adds to it, typing brings the input line back, a task
heard during work is kept, "stop" stops the work, the microphone is off while a question is
open, and nothing is left running or on disk when the ear closes. The same script runs the built-in recorder on a generated tone with silence around it
(not on a microphone) and checks that the recording ends a moment after the sound does. `octo ear install`
was run from an empty folder both ways: with no Rust compiler (37 s, the temporary compiler
included) and with one on the PATH (14 s). With the real `ffmpeg` and the real TinyASR, sentences
spoken by the system's own voice came back word for word, also when the recording was stopped
early; and one such spoken task went through the whole body: heard, shown, sent, carried out by
the tentacles on the stand-in desktop (open, click, type, click Save), each step after its own approval. The words while you speak were
watched frame by frame the same way: the real TinyASR redid a spoken sentence about twice a
second, and it stood complete when the voice stopped. **A real voice: one session, with the
earlier open ear.** In it two tasks spoken into a laptop microphone were heard and sent. The
ear's screen, the words while you speak and the spoken yes are newer than that session and have
not heard a real voice yet; how well the pause detection suits a real room is unproven. Linux is
untested.
