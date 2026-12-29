#!/bin/sh
# The hands-free check: say it, octo does it and answers aloud, start to end, with no
# microphone, no loudspeaker, no speech model, no real brain and no real desktop. A stand-in
# recorder "hears" what this script writes to a file; a stand-in mouth writes what it is given
# to say into a file; a scripted brain (scripts/fake_brain.py) answers; the desktop is
# scripts/fake_desk.py; the check reads the screen in a real (tmux) terminal.
#
# Why this exists: what a spoken yes or no may answer is unit-tested in reflex/, but only a run
# shows that a task said with the wake word is sent without a second yes, that a sentence
# without the word is nobody's task, that a routine step is not asked about and a grave one is
# asked aloud, that only a plain yes or no answers it, and that octo says what it did.
#
# Run it from the repository root after building:  sh scripts/handsfree_check.sh ./octo
set -eu

octo="${1:-./octo}"
case "$octo" in /*) ;; *) octo="$(pwd)/$octo" ;; esac
command -v tmux >/dev/null 2>&1 || { echo "hands-free check: tmux is not installed; skipped"; exit 0; }
command -v python3 >/dev/null 2>&1 || { echo "hands-free check: python3 is not installed; skipped"; exit 0; }
[ -x "$octo" ] || { echo "hands-free check: no binary at $octo (build it first)"; exit 1; }
here="$(cd "$(dirname "$0")" && pwd)"
work="$(cd "$(mktemp -d)" && pwd -P)"
# What octo remembers between chats goes in a folder of this check's own.
export XDG_STATE_HOME="$work/xdg-state"
sock="octo-hf-$$"
brain_pid=""
t() { tmux -L "$sock" "$@"; }
trap 't kill-server >/dev/null 2>&1 || true; [ -n "$brain_pid" ] && { kill "$brain_pid" 2>/dev/null || true; wait "$brain_pid" 2>/dev/null || true; }; rm -rf "$work"' EXIT
mkdir "$work/proj" "$work/say" "$work/tmp"
printf 'one\ntwo\n' > "$work/proj/a.txt"
port="$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"

# The stand-in ear: the recorder waits until this script "says" something, then writes a
# recording; the transcriber prints what was said.
cat > "$work/rec.sh" <<'REC'
while [ ! -s "$2/next" ]; do sleep 0.1; done
mv "$2/next" "$2/now"
head -c 20000 /dev/zero > "$1"
REC
cat > "$work/words.sh" <<'WORDS'
cat "$1/now" 2>/dev/null; rm -f "$1/now"
WORDS
# The stand-in mouth: what octo would say aloud is written down, and takes a moment to "say".
cat > "$work/mouth.sh" <<'MOUTH'
printf '%s\n' "$2" >> "$1"
sleep 1.2
MOUTH
: > "$work/spoken"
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
[mouth]
say = "sh $work/mouth.sh $work/spoken {text}"
[desk]
command = "$here/fake_desk.py"
open = "$here/fake_desk.py open {app}"
go = "$here/fake_desk.py go {url}"
apps = "$here/fake_desk.py apps"
eye = "off"
TOML
cat > "$work/script.json" <<'JSON'
{"tasks": [
 {"when": "add milk", "steps": [{"tool":"tentacle_act","args":{"action":"open \"Notes\""}},{"tool":"tentacle_act","args":{"action":"type \"milk\" into \"note\""}},{"tool":"tentacle_act","args":{"action":"click \"Save\""}},{"tool":"answer","args":{"text":"Milk is on the shopping list, and the note is saved. The file is at `/tmp/list.txt`."}}]},
 {"when": "book one", "steps": [{"tool":"tentacle_act","args":{"action":"go \"https://www.google.com/search?q=flights+to+Vietnam\""}},{"tool":"tentacle_act","args":{"action":"click \"Book now\""}},{"tool":"answer","args":{"text":"I found flights to Vietnam. Nothing was booked."}}]},
 {"when": "send the mail", "steps": [{"tool":"tentacle_act","args":{"action":"open \"Mail\""}},{"tool":"tentacle_act","args":{"action":"type \"dana@example.com\" into \"To\""}},{"tool":"tentacle_act","args":{"action":"click \"Send\""}},{"tool":"answer","args":{"text":"The mail to Dana is sent."}}]},
 {"when": "nice day", "steps": [{"tool":"answer","args":{"text":"THE BRAIN WAS ASKED"}}]}
]}
JSON
FAKE_BRAIN_DELAY=0.3 python3 "$here/fake_brain.py" "$port" "$work/script.json" "$work/told" &
brain_pid=$!

fail=0
shown() { t capture-pane -p -S -400 -t ui; }
wait_for() {  # wait_for "text" SECONDS
    i=0
    while [ $i -lt $(($2 * 5)) ]; do
        shown | grep -q -F -- "$1" && return 0
        sleep 0.2; i=$((i+1))
    done
    return 1
}
expect() {  # expect "what it checks" "text that must come up" [seconds]
    if wait_for "$2" "${3:-8}"; then echo "  ok    $1"; else echo "  FAIL  $1   (wanted: $2)"; shown | grep -v '^$' | tail -12 | sed 's/^/        | /' | cut -c1-150; fail=1; fi
}
absent() {
    if shown | grep -q -F -- "$2"; then echo "  FAIL  $1   (must not show: $2)"; fail=1; else echo "  ok    $1"; fi
}
said() {  # said "what it checks" "words the mouth must have been given" [seconds]
    i=0
    while [ $i -lt $((${3:-8} * 5)) ]; do
        if grep -q -F -- "$2" "$work/spoken"; then echo "  ok    $1"; return 0; fi
        sleep 0.2; i=$((i+1))
    done
    echo "  FAIL  $1   (the mouth was never given: $2)"; sed 's/^/        | /' "$work/spoken" | tail -6 | cut -c1-150; fail=1
}
unsaid() {
    if grep -q -F -- "$2" "$work/spoken"; then echo "  FAIL  $1   (the mouth was given: $2)"; fail=1; else echo "  ok    $1"; fi
}
desk() {  # desk "what it checks" 'python expression over the desk state d' WANT
    got="$(python3 -c 'import json, sys
try:
    d = json.load(open(sys.argv[1]))
except (OSError, ValueError):
    d = {}
o = d.get("office", {})
print(eval(sys.argv[2]))' "$work/desk.json" "$2" 2>&1)"
    if [ "$got" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1   ($2 is '$got', wanted '$3')"; fail=1; fi
}

t new-session -d -s ui -x 110 -y 50 "cd '$work/proj' && TMPDIR='$work/tmp' FAKE_DESK_SCENE=desk FAKE_DESK_STATE='$work/desk.json' '$octo' --config '$work/octo.toml' --hands-free; echo LEFT-WITH=\$?; sleep 30"
echo "hands-free from the start"
expect "it says what the mode is"                      "hands-free on · say \"octo\" and what you want done" 15
expect "and what still waits for a yes"                "sending, paying, removing and signing in wait for your yes"
expect "the ear opens with it"                         "ear open "
expect "the status row shows auto mode and the tentacles" "auto · "
said   "octo announces itself aloud"                   "Hands-free is on. Say octo, and what you want."

echo "a task said with the wake word is done, and octo answers aloud"
sleep 1.5
speak "Octo, open the notes app and add milk to the shopping list, then save it."
expect "it is sent without a second yes"               "heard by the ear"
said   "octo says it has started"                      "n it" 10
expect "the step the request names goes ahead"         "done on button \"Save\"" 15
absent "and nobody is asked about it"                  "Allow this action?"
desk   "the note holds milk"                           'd.get("note")' "milk"
desk   "and is saved"                                  'd.get("saved")' "True"
said   "the result is said aloud"                      "Milk is on the shopping list, and the note is saved. The rest is on screen." 10
unsaid "without the path, which is for the eye, not the ear" "/tmp/list.txt"
if grep -q "read aloud" "$work/told.system" 2>/dev/null; then echo "  ok    the brain's instructions say its answer is heard, not read"; else echo "  FAIL  the brain's instructions say its answer is heard, not read"; fail=1; fi
if grep -q "your answer to this will be read aloud" "$work/told.user" 2>/dev/null; then echo "  ok    and the task itself says so, as a note from octo"; else echo "  FAIL  and the task itself says so, as a note from octo"; fail=1; fi

echo "a sentence without the wake word is nobody's task"
sleep 1.5
speak "What a nice day it is today."
sleep 2.5
absent "the brain was not asked"                       "THE BRAIN WAS ASKED"
if [ ! -s "$work/told.user" ]; then echo "  FAIL  the check can see what reached the brain"; fail=1
elif grep -q "nice day" "$work/told.user"; then echo "  FAIL  nothing of it reached the brain"; fail=1; else echo "  ok    nothing of it reached the brain"; fi

echo "a grave step is asked about aloud, and a spoken no stops it"
speak "Octo, search for flights to Vietnam and book one."
expect "the search itself goes ahead"                  "go \"https://www.google.com/search?q=flights+to+Vietnam\"" 15
expect "booking waits for a yes"                       "Allow this action?" 15
said   "the question is asked aloud"                   "May I click Book now" 10
sleep 1.5
speak "No."
expect "a spoken no answers it"                        "the person did not allow it" 10
desk   "nothing was booked"                            'd.get("booked", False)' "False"
said   "and octo says so"                              "Nothing was booked." 10

echo "only a plain yes or no answers a question"
sleep 1.5
speak "Octo, send the mail to Dana."
expect "sending waits for a yes"                       "Asked because \"send\" is on the control" 15
said   "the question is asked aloud"                   "May I click Send" 10
sleep 1.5
speak "Maybe later, I am not sure."
sleep 2.5
desk   "a sentence that is neither leaves the question open" 'len(o.get("mail", {}).get("sent", []))' "0"
absent "and is not taken for a no"                     "The mail to Dana is sent."
speak "Yes."
expect "a spoken yes answers it"                       "done on button \"Send\"" 10
desk   "the mail is sent"                              'len(o.get("mail", {}).get("sent", []))' "1"
said   "and octo says so"                              "The mail to Dana is sent." 10

echo "leaving the mode"
sleep 1.5
speak "Octo, stop listening."
expect "\"stop listening\" closes the ear"             "ear closed " 10
t send-keys -t ui -l "/handsfree"; t send-keys -t ui Enter
expect "/handsfree ends the mode and puts the old one back" "hands-free off: ask mode" 10
sleep 0.8
if ls "$work/tmp"/octo-ear.* >/dev/null 2>&1; then echo "  FAIL  the recorder's folder is removed"; fail=1; else echo "  ok    the recorder's folder is removed"; fi
t send-keys -t ui C-d
expect "octo leaves cleanly"                           "LEFT-WITH=0" 10

[ "$fail" -eq 0 ] && echo "hands-free check: passed"
exit "$fail"
