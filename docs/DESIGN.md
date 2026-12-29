# octo's design language

octo lives in a terminal and, in hands-free mode, in your ears. This page is the set of rules
its screen and its voice follow, so that a new part looks and sounds like the rest. The code
that draws is in `term/` (pure functions, all tested); the code that speaks is in
`reflex/voice.blood`.

## The idea

octo is a body: a brain that can only act through limbs. Its one picture is a spider's web,
eight threads held by rings, because eight limbs meet in one hub. Everything else is text.

Three rules come before the details:

1. **Motion means something.** The web moves only to say what the body is doing. If nothing is
   happening, nothing moves.
2. **One motion at a time.** A screen never shows two animations.
3. **Words carry the state, colour and motion repeat it.** With colour off (`NO_COLOR`) or in
   `--plain` mode the same facts are there as words.

## Ink

| Ink | Code | Used for |
|---|---|---|
| Blood red | `38;5;160` | The web, marks, the `❯` before what a person said |
| White | `97` | Names, values, anything a person should read first, and whatever is moving in the web |
| Dim | `2` | Explanations, hints, the status row |
| Soft red | `38;5;210` | A warning: something was undone or needs attention |
| Bold blood red | `1;38;5;160` | A refusal |

There is no third colour. Green for "good" is not used: a thing that went well is said in
plain white words.

## Strokes

Drawings use line-drawing characters only (`─ │ ╱ ╲ ╳ ┼ ╴ ╶`), so every thread is one unbroken
stroke in any terminal font. Strokes are never bold: many terminals draw bold line characters
with gaps. A drawing keeps its width in every frame, so nothing beside it shifts.

## The web's motions

The screen ticks ten times a second. Marks move at half that.

| State of the body | Motion | Where | How it is drawn |
|---|---|---|---|
| Starting | **Spun**: the threads appear from the hub outward, the newest ring white | Opening panel, once, half a second | `web_row(.., MOVE_SPIN)` |
| A model is working or loading | **The mark**: a hub with a thread to each side; the threads reach out and draw back while the hub turns an eighth of a turn a step | Busy row | `mark()` |
| The ear is open and waiting | **Waiting**: one thread's end is drawn in and the thread across from it is white; both go round the web once in about three seconds | The ear's screen | `MOVE_LIVE` |
| Sound is becoming words | **Cipher**: cells of the web turn into cipher signs and settle back | The ear's screen | `decipher` |
| octo is speaking | **Pulse**: a white ring travels from the hub outward | The ear's screen | `MOVE_SPEAK` |
| A question is open, or nothing is happening | **Still** | Everywhere | `MOVE_STILL` |

The mark's eight frames, each five cells wide:

```
  ·     ╶┼╴   ╶─╳─╴  ──┼──  ──╳──  ╶─┼─╴   ╶╳╴     ┼
```

## Rows

| Mark | A row that starts with it is |
|---|---|
| `❯` | What the person typed or said |
| `●` | A limb the brain called |
| `⎿` | What came of it: the result, a refusal, a question's answer |
| the mark | Work in progress, with who is working, on what, and for how long |

The last row of the screen is the status row: mode, the model in each slot, what is switched
on. A row that would be too long is cut with `…`; prose is wrapped. Tables and facts line up
in columns, and a row in columns that is too long goes on under its last column, never back at
the left edge. A command the person is meant to copy gets a row of its own.

## Words on screen

- Plain verbs, sentence case, no exclamation marks.
- Say what happened, then what to do next: `NOT RUNNING: its program, llama-server, is not
  installed · brew install llama.cpp`.
- Name the part of the body: brain, hands, legs, tentacles, eye, ear, mouth, spine, gate.
- A refusal says who refused and why: `refused by the gate: the person did not allow it`.
- A question is one line and can be answered with yes or no. It says why it is asked.
- Numbers come with their unit: `ready in 7 s · 61% of memory free`.

## The voice

In hands-free mode octo answers aloud. The mouth follows the same rules as the screen, and a
few of its own:

- It acknowledges a request in one short sentence (`Okay, I am on it.`), then is quiet until there is something to say. Not in two words: the voice model drops a phrase that short about once in twenty tries.
- An answer is one or two short sentences. Code, tables, paths and addresses stay on screen;
  when an answer is cut it ends with `The rest is on screen.`
- Before a step that sends, pays, removes or signs in, it asks: what it wants to do, where,
  and why it asks. Then it waits for yes or no.
- When something failed it says so first.
- While octo speaks the microphone is off, so it never hears itself. The screen says so.
- There are no beeps or chimes.

## Pictures in the documentation

Every picture of the screen in this repository is a capture of the real program, drawn by
`scripts/term_shot.py`. Nothing is mocked up.
