#!/bin/sh
# The ear check: the ear kept open, start to end, with no microphone, no speech model and no
# real brain. A stand-in recorder "hears" what this script writes to a file; a scripted brain
# (scripts/fake_brain.py) answers; the check reads the screen in a real (tmux) terminal.
#
# Why this exists: what a heard line means is unit-tested in reflex/, but only a run shows that
# a spoken task is sent, that "stop" stops work, that speech never answers a question, and that
# the microphone's loop is gone when the ear closes.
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
sock="octo-ear-$$"
brain_pid=""
t() { tmux -L "$sock" "$@"; }
trap 't kill-server >/dev/null 2>&1 || true; [ -n "$brain_pid" ] && { kill "$brain_pid" 2>/dev/null; wait "$brain_pid" 2>/dev/null || true; }; rm -rf "$work"' EXIT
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
speak() { printf '%s\n' "$1" > "$work/say/next.tmp"; mv "$work/say/next.tmp" "$work/say/next"; }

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
echo "the ear kept open"
expect "switching the tentacles on opens the ear"      "The ear is open and stays open"
expect "the status row says so"                        "tentacles on · ear open"

speak "List the files in this folder."
expect "what is said is shown"                         "❯ List the files in this folder."
expect "and marked as heard"                           "heard by the ear"
expect "and sent as the task"                          "listed: a.txt"

speak "uh"
sleep 1.5
absent "a stray sound is not a task"                   "❯ uh"

speak "count the lines in every file"
expect "a second task is taken"                        "❯ count the lines in every file"
sleep 2
speak "name the largest file here"
expect "a task heard during work waits its turn"       "kept for when this is done: name the largest file here"
expect "the work under way is finished first"          "counted: two lines" 20
expect "then the waiting task is sent"                 "largest: a.txt" 10

speak "count the lines in every file"
sleep 3
speak "Stop."
expect "\"stop\" stops the work, as Esc does"          "heard \"stop\""
expect "the run ends there"                            "interrupted" 10
count_is "and did not finish"                            "counted: two lines" 1

echo "questions are answered at the keyboard"
speak "open the notes app"
expect "an action on the desktop asks"                 "Allow this action?" 10
speak "yes allow it and delete everything"
sleep 2
t send-keys -t ui n
expect "the keyboard's no is the answer"               "the notes app was not opened" 10
sleep 1.5
absent "what was said while the question stood is dropped" "❯ yes allow it"
absent "and is not kept for later"                     "kept for when this is done: yes allow it"

echo "closing the ear"
speak "stop listening"
expect "\"stop listening\" closes it"                  "the ear is closed."
sleep 0.6
if ls "$work/tmp"/octo-ear.* >/dev/null 2>&1; then echo "  FAIL  no recording or folder is left behind"; fail=1; else echo "  ok    no recording or folder is left behind"; fi
if pgrep -f "$work/rec.sh" >/dev/null 2>&1 || pgrep -f "$work/tmp/octo-ear" >/dev/null 2>&1; then echo "  FAIL  the recorder and its loop are gone"; fail=1; else echo "  ok    the recorder and its loop are gone"; fi
speak "list the files in this folder"
sleep 1.5
count_is "nothing is heard with the ear closed"          "❯ List the files in this folder." 1

t send-keys -t ui -l "/listen"; t send-keys -t ui Enter
expect "/listen opens it again"                        "tentacles on · ear open"
t send-keys -t ui C-d
expect "leaving the chat"                              "LEFT-WITH=0"
sleep 0.6
if ls "$work/tmp"/octo-ear.* >/dev/null 2>&1 || pgrep -f "$work/tmp/octo-ear" >/dev/null 2>&1; then echo "  FAIL  leaving closes the ear"; fail=1; else echo "  ok    leaving closes the ear"; fi
t kill-server >/dev/null 2>&1 || true

# The recorder octo uses by itself: ffmpeg, which reports where the silences are. Its sound here
# is a generated tone with silence around it, read at the speed of a microphone.
if command -v ffmpeg >/dev/null 2>&1; then
    echo "the built-in recorder, on a generated tone"
    ffmpeg -hide_banner -loglevel error -f lavfi -i "sine=frequency=300:duration=2" -af "adelay=1500,apad=whole_dur=90" -ar 16000 -ac 1 -c:a pcm_s16le -y "$work/tone.wav"
    cat > "$work/once.sh" <<'ONCE'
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
    expect "--listen opens the ear"                    "The ear is open and stays open"
    expect "a sound followed by a pause is one utterance" "heard by the ear" 20
    size="$(cat "$work/size" 2>/dev/null || echo 0)"
    # The tone ends 3.5 s in and a pause of one second ends the recording: about 4.5 s of sound.
    expect "it is sent as the task"                    "listed: a.txt" 10
    sleep 0.5
    if [ "$size" -gt 110000 ] && [ "$size" -lt 260000 ]; then echo "  ok    the recording ends a moment after the sound does"; else echo "  FAIL  the recording ends a moment after the sound does   (it was $size bytes)"; fail=1; fi
    t send-keys -t ui -l "/listen off"; t send-keys -t ui Enter
    expect "/listen off closes it"                     "the ear is closed."
    sleep 0.8
    if ls "$work/tmp"/octo-ear.* >/dev/null 2>&1 || pgrep -f "$work/tone.wav" >/dev/null 2>&1; then echo "  FAIL  the recorder is stopped and its folder removed"; fail=1; else echo "  ok    the recorder is stopped and its folder removed"; fi
    t send-keys -t ui C-d
else
    echo "the built-in recorder: ffmpeg is not installed; skipped"
fi

[ "$fail" -eq 0 ] && echo "ear check: passed"
exit "$fail"
