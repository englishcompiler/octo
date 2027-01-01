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
| `●` | A limb the brain called, with what it was asked: one row |
| `⎿` | What came of it, in a few words, then how it came about: `by reflex` when plain code did it, or the model and what it cost |
| the mark | Work in progress, with who is working, on what, and for how long |

A step is told once. The call is one row and its result is one row:

```
● leg_read   deploy.sh · lines 1-41
  ⎿ lines 1-41 of 120 · by reflex
● hand_write deploy.sh · fix the two command substitutions
  ⎿ kept: changed deploy.sh · all 6 tests pass
  ⎿ coder · 4.2 s · 310 tokens at 74.0/s
```

A result stands under its own call, also when the brain asks for several steps in one turn:
the call's row is written as that step starts, not when the brain's reply arrives.

- **A change** is shown as the file's own lines: a gutter of line numbers, a removed line
  with `-` in blood red, an added line with `+` in white, the lines around them dim. The
  `---`, `+++` and `@@` rows of a patch are not shown.
- **The brain's closing call** (finish, or an answer) is not a step and gets no row. Its
  words are shown as what they mean: a heading in bold, strong words in bold, code in white,
  list items hanging under their mark. No markdown marks are left on the screen.
- **A task closes in one or two rows.** First the verdict with what stayed: the tests, the
  edits kept and undone, the steps on the desktop. Then, dim, what it cost: turns, time, the
  brain's speed, and the lowest free memory when it went under 20%. `/last` shows the whole
  record. Pipes, scripts and `--plain` get the long block, unchanged.
- **A plan** on the desktop is one call row with its steps joined by `→`, and one `⎿` row per
  step as it is carried out.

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
- A result says what came back, not that something did: `3 matches in 2 files`,
  `8 of 28 tests fail`, `the whole file, 12 lines`.
- What the screen already shows is not said again: the tests' state before a task appears
  only when it differs from the last time it was shown.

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
