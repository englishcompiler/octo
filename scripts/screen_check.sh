#!/bin/sh
# The screen check: drives the interactive screen in a real (tmux) terminal and looks at what is
# drawn. No model is needed: it only uses the input line, the slash menu and the commands.
#
# Why this exists: the drawing rules are unit-tested in term/, but only a terminal shows whether
# single-key input, redrawing in place and putting the terminal back really work.
#
# Run it from the repository root after building:  sh scripts/screen_check.sh ./octo
set -eu

octo="${1:-./octo}"
case "$octo" in /*) ;; *) octo="$(pwd)/$octo" ;; esac
command -v tmux >/dev/null 2>&1 || { echo "screen check: tmux is not installed; skipped"; exit 0; }
[ -x "$octo" ] || { echo "screen check: no binary at $octo (build it first)"; exit 1; }

work="$(mktemp -d)"
# What octo remembers between chats goes in a folder of this check's own.
export XDG_STATE_HOME="$work/xdg-state"
sock="octo-screen-$$"
t() { tmux -L "$sock" "$@"; }
# An octo whose terminal is closed stops what it started from the record in its state folder.
# So the folder is removed only once every octo of this check has left (its own folder there
# is gone), or six seconds have passed: removing it earlier would leave its servers running.
settle() { i=0; while [ $i -lt 30 ] && ls "$work/xdg-state/octo/owned" 2>/dev/null | grep -q '^[0-9]'; do sleep 0.2; i=$((i+1)); done; }
trap 't kill-server >/dev/null 2>&1 || true; settle; rm -rf "$work"' EXIT

# A body whose models are never called here: nothing listens on that port.
cat > "$work/octo.toml" <<'TOML'
[body]
brain = "big"
hands = "coder"
legs = "none"
[models.big]
url = "http://127.0.0.1:9/v1"
model = "big-model"
[models.coder]
url = "http://127.0.0.1:9/v1"
model = "coder-model"
[permissions]
mode = "ask"
# A stand-in ear: the "recorder" writes a file and waits to be told to stop, the "transcriber"
# prints fixed words. So /listen once is checked with no microphone and no speech model.
# (The ear kept open has a check of its own: scripts/ear_check.sh.)
[ear]
record = "sh -c 'head -c 9000 /dev/zero > \"$0\"; cat > /dev/null' {wav}"
transcribe = "sh -c 'echo list the   files; echo in this folder' {wav}"
TOML
mkdir "$work/proj"

fail=0
expect() {  # expect "what it checks" "text that must be on the screen"
    if t capture-pane -p -t ui | grep -q -F -- "$2"; then
        echo "  ok    $1"
    else
        echo "  FAIL  $1   (wanted: $2)"
        t capture-pane -p -t ui | sed 's/^/        | /' | grep -v '^        | $' | tail -12
        fail=1
    fi
}
absent() {
    if t capture-pane -p -t ui | grep -q -F -- "$2"; then
        echo "  FAIL  $1   (must not show: $2)"
        fail=1
    else
        echo "  ok    $1"
    fi
}

t new-session -d -s ui -x 100 -y 30 "cd '$work/proj' && '$octo' --config '$work/octo.toml'; echo LEFT-WITH=\$?; stty -a | grep -o -E '(^| )-?icanon|(^| )-?echo ' | tr -d '\n'; echo; sleep 30"
sleep 2
expect "the opening panel names the body"   "brain    big"
expect "the web is drawn beside it"         "──╳─╳───╳───╳─╳──"
expect "the name stands beside the web"     "╰─╯ ╰─╴  ╵  ╰─╯"
expect "it says how to reach computer use and voice" "/listen to say a task"
expect "the input line is drawn"            "❯ ask for anything"
expect "the status row shows mode and body" "ask · brain big · hands coder · legs reflex"

t send-keys -t ui -l "/mo"; sleep 0.5
expect "typing / opens the menu"            "/mode     read-only | ask | auto"
expect "the menu filters as you type"       "/model    put a model in a slot"
absent "commands that do not match are hidden" "/undo"

t send-keys -t ui Down; t send-keys -t ui Tab; sleep 0.4
t send-keys -t ui -l "hands=none"; t send-keys -t ui Enter; sleep 0.7
expect "Down, Tab completes; Enter runs the command" "hands reflex |"
expect "the status row follows"             "ask · brain big · hands reflex · legs reflex"

t send-keys -t ui BTab; sleep 0.4
expect "Shift+Tab steps the mode"           "auto · brain big"

t send-keys -t ui -l "first line"; t send-keys -t ui M-Enter; t send-keys -t ui -l "second line"; sleep 0.4
expect "Alt+Enter starts a new line"        "  second line"
t send-keys -t ui C-u; t send-keys -t ui Up; t send-keys -t ui C-u; t send-keys -t ui Up; sleep 0.4
expect "Up recalls the last submitted line" "❯ /model hands=none"

t send-keys -t ui C-u; t send-keys -t ui -l "/"; sleep 0.5
expect "a bare / lists the commands in a window" "1 of 28"
t send-keys -t ui C-u; t send-keys -t ui -l "/ps"; t send-keys -t ui Enter; sleep 1.5
expect "the model manager answers from inside the chat" "big"
t send-keys -t ui C-u; t send-keys -t ui -l "/desk status"; t send-keys -t ui Enter; sleep 1.5
expect "so does the desktop's state"            "desktop tool"

t send-keys -t ui C-u; t send-keys -t ui -l "/listen once"; t send-keys -t ui Enter; sleep 2
expect "/listen once opens the ear and waits for you" "Done: use what I said"
t send-keys -t ui Enter; sleep 2
expect "what was heard lands in the input line" "❯ list the files in this folder"
absent "and is not sent until you press Enter"  "the brain is thinking"
t send-keys -t ui C-u; t send-keys -t ui -l "/listen once"; t send-keys -t ui Enter; sleep 2
t send-keys -t ui Escape; sleep 2
expect "Esc throws the recording away"          "thrown away: the recording is deleted"
if ls "${TMPDIR:-/tmp}"/octo-ear.* >/dev/null 2>&1; then
    echo "  FAIL  no recording is left behind"
    fail=1
else
    echo "  ok    no recording is left behind"
fi
t send-keys -t ui -l "half a line"; sleep 0.3

t send-keys -t ui C-c; sleep 0.3; t send-keys -t ui C-c; sleep 0.4
expect "Ctrl+C on an empty line asks once more" "press Ctrl+C again to leave"
t send-keys -t ui C-c; sleep 1
expect "the second Ctrl+C leaves cleanly"   "LEFT-WITH=0"
expect "the terminal is put back"           " icanon echo"

# A second chat, with a brain octo starts itself (a stand-in server that takes three seconds to
# load). The screen says what it is waiting for while the brain wakes, and a chat left alone for
# the minute its config allows gives the brain's memory back.
here="$(cd "$(dirname "$0")" && pwd)"
if command -v python3 >/dev/null 2>&1; then
    p9="$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"
    cat > "$work/rest.toml" <<TOML
[body]
brain = "big"
hands = "none"
legs = "none"
[models.big]
url = "http://127.0.0.1:$p9/v1"
model = "standin"
start = "python3 $here/fake_server.py serve $p9 3"
[limits]
rest_minutes = 1
TOML
    mkdir "$work/proj2"
    t kill-session -t ui >/dev/null 2>&1 || true
    t new-session -d -s ui -x 100 -y 30 "cd '$work/proj2' && '$octo' --config '$work/rest.toml'; sleep 30"
    sleep 2.2
    expect "while the brain's model loads the screen says so" "waking the brain"
    sleep 4
    expect "and says when it is ready"               "ready in"
    absent "the waiting line is gone by then"        "waking the brain"
    sleep 62
    expect "left alone for its minute, the chat rests the brain" "resting after 1 minute unused: stopped 1 model server"
    if pgrep -f "$here/fake_server.py serve $p9" >/dev/null 2>&1; then echo "  FAIL  the brain's server is stopped"; fail=1; else echo "  ok    the brain's server is stopped"; fi
    expect "and the input line is still there"       "❯ ask for anything"
    t send-keys -t ui C-d; sleep 1
fi

# A third chat, with a scripted brain (scripts/fake_brain.py): the rows a task leaves on the
# screen. A limb's call is one row and its result one row that says how it came about; the
# closing call is no step; the answer is shown as what it means; the task closes in a row or
# two, and /last has the whole record.
if command -v python3 >/dev/null 2>&1; then
    pb="$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"
    cat > "$work/rows.toml" <<TOML
[body]
brain = "scripted"
hands = "none"
legs = "none"
[models.scripted]
url = "http://127.0.0.1:$pb/v1"
model = "scripted"
[permissions]
mode = "auto"
[project]
test = "off"
TOML
    mkdir "$work/proj3"
    printf 'one\ntwo\nthree\n' > "$work/proj3/notes.txt"
    printf '%s' '[{"tool":"leg_read","args":{"path":"notes.txt"}},{"tool":"hand_run","args":{"goal":"ls"}},{"tool":"answer","args":{"text":"## Found\n\nThe file has **three** lines. Run `ls` to see it."}}]' > "$work/rows.json"
    python3 "$here/fake_brain.py" "$pb" "$work/rows.json" "$work/rows.told" &
    rows_pid=$!
    i=0
    while [ $i -lt 50 ]; do
        python3 -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:$pb/v1/models', timeout=1)" >/dev/null 2>&1 && break
        sleep 0.1; i=$((i+1))
    done
    t kill-session -t ui >/dev/null 2>&1 || true
    t new-session -d -s ui -x 100 -y 40 "cd '$work/proj3' && '$octo' --config '$work/rows.toml'; sleep 30"
    sleep 2
    t send-keys -t ui -l "read the notes"; t send-keys -t ui Enter; sleep 5
    expect "a limb's call is one row"                       "● leg_read"
    expect "its result says what came back, and how"        "⎿ the whole file, 3 lines · by reflex"
    expect "a command's result is told the same way"        "⎿ exit code 0 · 1 line · by reflex"
    absent "a reflex gets no row of its own"                "REFLEX"
    absent "the closing call is not shown as a step"        "● answer"
    expect "the answer's heading is shown as a heading"     "Found"
    absent "without its marks"                              "## Found"
    absent "strong words lose their stars"                  "**three**"
    expect "the task closes in one row"                     "/last for more"
    absent "the long block is not drawn after every task"   "result   answered"
    t send-keys -t ui -l "/last"; t send-keys -t ui Enter; sleep 1
    expect "/last shows the whole record"                   "result   answered"
    expect "with where the trace is"                        "trace    .octo/runs/"
    # What the machine is, and the bodies for kinds of work. Both only look: nothing is started.
    t send-keys -t ui -l "/system"; t send-keys -t ui Enter; sleep 3
    expect "/system shows the machine"                      "machine    "
    expect "how much model fits in memory right now"        "room       about"
    expect "and the runtimes, installed or not"             "runtimes"
    t send-keys -t ui -l "/combo nope"; t send-keys -t ui Enter; sleep 3
    expect "/combo with a name that is no body changes nothing" "not changed: "
    t send-keys -t ui C-d; sleep 1
    kill "$rows_pid" 2>/dev/null || true
fi

[ "$fail" -eq 0 ] && echo "screen check: passed"
exit "$fail"
