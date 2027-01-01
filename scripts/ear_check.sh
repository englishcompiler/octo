#!/bin/sh
# The ear check: the ear kept open, start to end, with no microphone, no speech model and no
# real brain. A stand-in recorder "hears" what this script writes to a file; a scripted brain
# (scripts/fake_brain.py) answers; the check reads the screen in a real (tmux) terminal.
#
# Why this exists: what a heard line means is unit-tested in reflex/, but only a run shows that
# the ear's screen replaces the input line, that a spoken task waits for a yes and is then
# sent, that "stop" stops work, that the microphone is off while a question is open, and that
# its loop is gone when the ear closes.
#
# Run it from the repository root after building:  sh scripts/ear_check.sh ./octo
set -eu

octo="${1:-./octo}"
case "$octo" in /*) ;; *) octo="$(pwd)/$octo" ;; esac
command -v tmux >/dev/null 2>&1 || { echo "ear check: tmux is not installed; skipped"; exit 0; }
command -v python3 >/dev/null 2>&1 || { echo "ear check: python3 is not installed; skipped"; exit 0; }
[ -x "$octo" ] || { echo "ear check: no binary at $octo (build it first)"; exit 1; }
here="$(cd "$(dirname "$0")" && pwd)"
work="$(cd "$(mktemp -d)" && pwd -P)"
# What octo remembers between chats goes in a folder of this check's own.
export XDG_STATE_HOME="$work/xdg-state"
sock="octo-ear-$$"
brain_pid=""
t() { tmux -L "$sock" "$@"; }
# An octo whose terminal is closed stops what it started from the record in its state folder.
# So the folder is removed only once every octo of this check has left (its own folder there
# is gone), or six seconds have passed: removing it earlier would leave its servers running.
settle() { i=0; while [ $i -lt 30 ] && ls "$work/xdg-state/octo/owned" 2>/dev/null | grep -q '^[0-9]'; do sleep 0.2; i=$((i+1)); done; }
trap 't kill-server >/dev/null 2>&1 || true; settle; [ -n "$brain_pid" ] && { kill "$brain_pid" 2>/dev/null || true; wait "$brain_pid" 2>/dev/null || true; }; rm -rf "$work"' EXIT
mkdir "$work/proj" "$work/say" "$work/tmp"
printf 'one\ntwo\n' > "$work/proj/a.txt"
port="$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"

# The stand-in ear. The recorder waits until this script "says" something, then writes a
# recording; the transcriber prints what was said.
cat > "$work/rec.sh" <<'REC'
while [ ! -s "$2/next" ]; do sleep 0.1; done
mv "$2/next" "$2/now"
head -c 20000 /dev/zero > "$1"
REC
cat > "$work/words.sh" <<'WORDS'
cat "$1/now" 2>/dev/null; rm -f "$1/now"
WORDS
# One utterance at a time: the next is "said" only when the recorder has taken the last one.
speak() {
    j=0
    while [ -e "$work/say/next" ] && [ $j -lt 50 ]; do sleep 0.1; j=$((j+1)); done
    printf '%s\n' "$1" > "$work/say/next.tmp"; mv "$work/say/next.tmp" "$work/say/next"
}

cat > "$work/octo.toml" <<TOML
[body]
brain = "scripted"
hands = "none"
legs = "none"
[models.scripted]
url = "http://127.0.0.1:$port/v1"
model = "scripted"
[permissions]
mode = "ask"
[project]
test = "off"
[ear]
listen = "sh $work/rec.sh {wav} $work/say"
transcribe = "sh $work/words.sh $work/say {wav}"
[desk]
command = "$here/fake_desk.py"
open = "true"
# No eye: a check must not load a real model, and an eye may be installed on this machine.
eye = "off"
TOML
cat > "$work/script.json" <<'JSON'
{"tasks": [
 {"when": "count the lines", "steps": [{"tool":"leg_find","args":{"what":"one"}},{"tool":"leg_find","args":{"what":"two"}},{"tool":"leg_find","args":{"what":"three"}},{"tool":"leg_find","args":{"what":"four"}},{"tool":"leg_find","args":{"what":"five"}},{"tool":"leg_find","args":{"what":"six"}},{"tool":"answer","args":{"text":"counted: two lines"}}]},
 {"when": "open the notes app", "steps": [{"tool":"tentacle_act","args":{"action":"open \"Notes\""}},{"tool":"answer","args":{"text":"the notes app was not opened"}}]},
 {"when": "list the files", "steps": [{"tool":"answer","args":{"text":"listed: a.txt"}}]},
 {"when": "name the largest", "steps": [{"tool":"answer","args":{"text":"largest: a.txt"}}]}
]}
JSON
FAKE_BRAIN_DELAY=1.2 python3 "$here/fake_brain.py" "$port" "$work/script.json" "$work/told" &
brain_pid=$!

fail=0
shown() { t capture-pane -p -S -300 -t ui; }
wait_for() {  # wait_for "text" SECONDS
    i=0
    while [ $i -lt $(($2 * 5)) ]; do
        shown | grep -q -F -- "$1" && return 0
        sleep 0.2; i=$((i+1))
    done
    return 1
}
expect() {  # expect "what it checks" "text that must come up" [seconds]
    if wait_for "$2" "${3:-8}"; then echo "  ok    $1"; else echo "  FAIL  $1   (wanted: $2)"; shown | grep -v '^$' | tail -10 | sed 's/^/        | /' | cut -c1-150; fail=1; fi
}
absent() {
    if shown | grep -q -F -- "$2"; then echo "  FAIL  $1   (must not show: $2)"; fail=1; else echo "  ok    $1"; fi
}
count_is() {  # count_is "what it checks" "text" N
    n="$(shown | grep -c -F -- "$2" || true)"
    if [ "$n" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1   (wanted $3 of: $2, found $n)"; fail=1; fi
}

# --desk at the start: with an ear that is ready, switching the tentacles on opens it.
t new-session -d -s ui -x 110 -y 50 "cd '$work/proj' && TMPDIR='$work/tmp' FAKE_DESK_STATE='$work/desk.json' '$octo' --config '$work/octo.toml' --desk; echo LEFT-WITH=\$?; sleep 30"
echo "the ear's own screen"
expect "switching the tentacles on opens the ear, and says when" "ear open "
expect "and names what turns sound into words"         "your transcriber · sh"
expect "the large web stands where the input line was" "──╳───╳───╳───╳───╳───╳───╳──"
expect "with what the ear is doing"                    "○ listening"
expect "and what to do"                                "you are asked before it is sent"
absent "there is no input line"                        "ask for anything"
expect "the status row says the ear is open"           "tentacles on · ear open"

echo "a heard instruction waits for a yes"
speak "List the files in this folder."
expect "what is said is shown"                         "❯ List the files in this folder."
expect "and waits"                                     "waiting for your yes"
expect "with both ways to answer"                      "Enter or say \"send it\""
sleep 1.5
absent "nothing is sent before the yes"                "listed: a.txt"
speak "send it"
expect "\"send it\" sends it"                          "heard by the ear, sent on your yes"
expect "as the task"                                   "listed: a.txt"

speak "uh"
sleep 1.5
absent "a stray sound is not a task"                   "❯ uh"

speak "list the files in this folder"
expect "a second instruction is shown"                 "waiting for your yes"
speak "scrap that"
expect "\"scrap that\" drops it"                       "dropped. Say it again when you are ready"
sleep 1
count_is "and it was not sent"                           "listed: a.txt" 1

echo "more speech adds to it; Enter is a yes too"
speak "count the lines"
expect "the first part is shown"                       "❯ count the lines"
speak "in every file"
expect "the second part is added"                      "❯ count the lines in every file"
t send-keys -t ui Enter
expect "Enter sends it"                                "the brain is thinking · scripted" 10
expect "the row under it names the model at work"      "brain · scripted · "
expect "the ear has a row of its own while work runs"  "ear · listening · say \"stop\" to interrupt"
speak "name the largest file here"
expect "an instruction heard during work is kept"      "kept for when this is done: name the largest file here"
expect "the work under way is finished first"          "counted: two lines" 20
expect "then the kept instruction waits for its yes"   "waiting for your yes" 10
absent "and is not sent by itself"                     "largest: a.txt"
speak "yes"
expect "a yes sends it"                                "largest: a.txt" 10

speak "count the lines in every file"
expect "a third instruction"                           "waiting for your yes"
speak "go ahead"
expect "the meter says how full the brain's context is" "context 2 of 8k" 10
expect "and what the last answer was"                  "last answer 1 tokens" 5
sleep 1
speak "Stop."
expect "\"stop\" stops the work, as Esc does"          "heard \"stop\""
expect "the run ends there"                            "interrupted" 10
count_is "and did not finish"                            "counted: two lines" 1

echo "typing brings the input line back"
speak "list the files"
expect "an instruction waits"                          "waiting for your yes"
t send-keys -t ui -l "x"
expect "the heard words are in the input line, to change" "list the files x"
absent "the web gives way to the input line"           "──╳───╳───╳───╳───╳───╳───╳──"
t send-keys -t ui Enter
sleep 2
count_is "Enter sends what is in it"                     "listed: a.txt" 2

echo "questions are answered at the keyboard"
speak "open the notes app"
expect "an instruction waits"                          "waiting for your yes"
speak "send it"
expect "an action on the desktop asks"                 "Allow this action?" 10
sleep 0.5
if [ "$(cat "$work/tmp"/octo-ear.*/state 2>/dev/null)" = "paused" ] || [ -e "$(ls -d "$work/tmp"/octo-ear.* 2>/dev/null | head -1)/pause" ]; then echo "  ok    the microphone is switched off while the question is open"; else echo "  FAIL  the microphone is switched off while the question is open"; fail=1; fi
speak "yes allow it and delete everything"
sleep 2
t send-keys -t ui n
expect "the keyboard's no is the answer"               "the notes app was not opened" 10
sleep 1.5
absent "what was said while the question stood is dropped" "❯ yes allow it"
absent "and is not kept for later"                     "kept for when this is done: yes allow it"
if [ -e "$(ls -d "$work/tmp"/octo-ear.* 2>/dev/null | head -1)/pause" ]; then echo "  FAIL  the microphone is on again after the answer"; fail=1; else echo "  ok    the microphone is on again after the answer"; fi

echo "closing the ear"
speak "stop listening"
expect "\"stop listening\" closes it, and says when"   "ear closed "
sleep 0.6
if ls "$work/tmp"/octo-ear.* >/dev/null 2>&1; then echo "  FAIL  no recording or folder is left behind"; fail=1; else echo "  ok    no recording or folder is left behind"; fi
if pgrep -f "$work/rec.sh" >/dev/null 2>&1 || pgrep -f "$work/tmp/octo-ear" >/dev/null 2>&1; then echo "  FAIL  the recorder and its loop are gone"; fail=1; else echo "  ok    the recorder and its loop are gone"; fi
expect "the input line is back"                        "ask for anything" 5
rm -f "$work/say/next"
printf 'list the files in this folder\n' > "$work/say/next"
sleep 1.5
count_is "nothing is heard with the ear closed"          "listed: a.txt" 2
rm -f "$work/say/next"

t send-keys -t ui -l "/listen"; t send-keys -t ui Enter
sleep 1
count_is "/listen opens it again"                        "ear open " 2
t send-keys -t ui C-d
expect "Ctrl+D leaves from the ear's screen"           "LEFT-WITH=0"
sleep 0.6
if ls "$work/tmp"/octo-ear.* >/dev/null 2>&1 || pgrep -f "$work/tmp/octo-ear" >/dev/null 2>&1; then echo "  FAIL  leaving closes the ear"; fail=1; else echo "  ok    leaving closes the ear"; fi
t kill-server >/dev/null 2>&1 || true

# The recorder octo uses by itself: ffmpeg, which reports where the silences are. Its sound here
# is a generated tone with silence around it, read at the speed of a microphone.
if command -v ffmpeg >/dev/null 2>&1; then
    echo "the built-in recorder, on a generated tone"
    ffmpeg -hide_banner -loglevel error -f lavfi -i "sine=frequency=300:duration=2" -af "adelay=1500,apad=whole_dur=90" -ar 16000 -ac 1 -c:a pcm_s16le -y "$work/tone.wav"
    # The words so far (the recording named part.wav) and, once, the whole utterance.
    cat > "$work/once.sh" <<'ONCE'
case "$2" in *part.wav) echo "Lyst the fyles"; exit 0 ;; esac
[ -e "$1/said" ] && exit 0
: > "$1/said"
wc -c < "$2" | tr -d ' ' > "$1/size"
echo "List the files in this folder."
ONCE
    cat > "$work/octo.toml" <<TOML
[body]
brain = "scripted"
hands = "none"
legs = "none"
[models.scripted]
url = "http://127.0.0.1:$port/v1"
model = "scripted"
[project]
test = "off"
[ear]
source = "-re -i $work/tone.wav"
transcribe = "sh $work/once.sh $work {wav}"
TOML
    t new-session -d -s ui -x 110 -y 40 "cd '$work/proj' && TMPDIR='$work/tmp' '$octo' --config '$work/octo.toml' --listen; echo LEFT-WITH=\$?; sleep 30"
    expect "--listen opens the ear"                    "ear open "
    expect "the small web fits a shorter terminal"     "──╳─╳───╳───╳─╳──"
    expect "the ear says when it hears someone"        "hearing you" 15
    expect "the words so far show while the sound lasts" "❯ Lyst the" 10
    expect "a sound followed by a pause is one utterance" "waiting for your yes" 20
    expect "shown whole"                               "❯ List the files in this folder."
    t send-keys -t ui Enter
    expect "and sent on the yes"                       "heard by the ear, sent on your yes" 10
    size="$(cat "$work/size" 2>/dev/null || echo 0)"
    # The tone ends 3.5 s in and a pause of one second ends the recording: about 4.5 s of sound.
    expect "it is sent as the task"                    "listed: a.txt" 10
    sleep 0.5
    if [ "$size" -gt 110000 ] && [ "$size" -lt 260000 ]; then echo "  ok    the recording ends a moment after the sound does"; else echo "  FAIL  the recording ends a moment after the sound does   (it was $size bytes)"; fail=1; fi
    t send-keys -t ui -l "/listen off"; t send-keys -t ui Enter
    expect "/listen off closes it"                     "ear closed "
    sleep 0.8
    if ls "$work/tmp"/octo-ear.* >/dev/null 2>&1 || pgrep -f "$work/tone.wav" >/dev/null 2>&1; then echo "  FAIL  the recorder is stopped and its folder removed"; fail=1; else echo "  ok    the recorder is stopped and its folder removed"; fi
    t send-keys -t ui C-d
else
    echo "the built-in recorder: ffmpeg is not installed; skipped"
fi

[ "$fail" -eq 0 ] && echo "ear check: passed"
exit "$fail"
