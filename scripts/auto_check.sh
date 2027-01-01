#!/bin/sh
# The auto check: what auto mode does alone, and where it still stops or asks. No model and no
# real screen: a scripted brain (scripts/fake_brain.py) asks for steps and a stand-in desktop
# tool (scripts/fake_desk.py) answers them.
#
# Why this exists: auto mode is the mode that works with nobody watching, so its limits have to
# hold in a run and not only in unit tests. It checks three things.
#   - A command that is not on the allow list is asked about where a person can see the
#     question (octo's input is a terminal), and is not run without a yes. Run from a script
#     or a pipe, octo does not ask: the command is not run, the brain is told why, and nothing
#     waits for an answer nobody will give. The deny list and read-only mode stay final: they
#     are never asked about.
#   - A task that uses up its turns goes on for another round only while the work moves.
#   - A brain that fails to answer once is asked once more, not given up on.
#   - A task is not stopped because memory is fairly full: a brain and the eye together leave 11
#     to 16% on a 16 GB machine. A person's own, higher limit still holds.
#
# Run it from the repository root after building:  sh scripts/auto_check.sh ./octo
set -eu

octo="${1:-./octo}"
case "$octo" in /*) ;; *) octo="$(pwd)/$octo" ;; esac
[ -x "$octo" ] || { echo "auto check: no binary at $octo (build it first)"; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "auto check: python3 is not installed; skipped"; exit 0; }
here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
brain_pid=""
sock="octo-auto-$$"
t() { tmux -L "$sock" "$@"; }
trap 't kill-server >/dev/null 2>&1 || true; [ -n "$brain_pid" ] && kill "$brain_pid" 2>/dev/null || true; rm -rf "$work"' EXIT
port="$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"
fail=0
# What octo remembers between chats goes in a folder of this check's own.
export XDG_STATE_HOME="$work/xdg-state"
brain_env="FAKE_BRAIN_DELAY=0"

# run NAME MODE PERMISSION-LINES EXTRA-CONFIG ANSWERS SCRIPT-JSON
#   -> $work/out (what the person saw), $work/told (what the brain was told), $work/proj (the project)
run() {
    name="$1"; answers="$5"
    prepare "$2" "$3" "$4" "$6"
    ( cd "$work/proj" && printf '%s' "$answers" | env FAKE_DESK_STATE="$work/state.json" FAKE_DESK_SCENE=browser FAKE_DESK_DRIFT=0 "$octo" --config "$work/octo.toml" --plain "do it" > "$work/out" 2>&1 ) || true
    finish "$name"
}
# run_tty NAME MODE ANSWER SCRIPT-JSON: the same at a terminal. octo's input is a terminal of
# its own (in tmux), and ANSWER is typed once the question is there to be read.
run_tty() {
    name="$1"
    prepare "$2" '' '' "$4"
    t kill-session -t auto >/dev/null 2>&1 || true
    t new-session -d -s auto -x 160 -y 40 "cd '$work/proj' && env FAKE_DESK_STATE='$work/state.json' FAKE_DESK_SCENE=browser FAKE_DESK_DRIFT=0 '$octo' --config '$work/octo.toml' --plain 'do it' > '$work/out' 2>&1"
    i=0; while [ $i -lt 60 ] && ! grep -q -F "Run this command?" "$work/out" 2>/dev/null; do sleep 0.2; i=$((i+1)); done
    t send-keys -t auto -l "$3" 2>/dev/null || true
    t send-keys -t auto Enter 2>/dev/null || true
    i=0; while [ $i -lt 75 ] && t has-session -t auto 2>/dev/null; do sleep 0.2; i=$((i+1)); done
    t kill-session -t auto >/dev/null 2>&1 || true
    finish "$name"
}
# prepare MODE PERMISSION-LINES EXTRA-CONFIG SCRIPT-JSON: a fresh project, its config, and the brain.
prepare() {
    mode="$1"; perm="$2"; extra="$3"; script="$4"
    rm -rf "$work/proj" "$work/state.json" "$work/told" "$work/out"
    mkdir "$work/proj"
    printf 'one\n' > "$work/proj/notes.txt"
    printf '%s' "$script" > "$work/script.json"
    cat > "$work/octo.toml" <<TOML
[body]
brain = "scripted"
hands = "none"
legs = "none"
[models.scripted]
url = "http://127.0.0.1:$port/v1"
model = "scripted"
[permissions]
mode = "$mode"
$perm
[project]
test = "off"
[desk]
enabled = true
eye = "off"
command = "$here/fake_desk.py"
open = "true"
[ear]
with_desk = false
[mouth]
voice = "off"
$extra
TOML
    env "$brain_env" python3 "$here/fake_brain.py" "$port" "$work/script.json" "$work/told" &
    brain_pid=$!
    i=0
    while [ $i -lt 50 ]; do
        python3 -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:$port/v1/models', timeout=1)" >/dev/null 2>&1 && break
        sleep 0.1; i=$((i+1))
    done
}
# finish NAME: stop the brain, and say which case this was.
finish() {
    kill "$brain_pid" 2>/dev/null || true
    wait "$brain_pid" 2>/dev/null || true
    brain_pid=""
    brain_env="FAKE_BRAIN_DELAY=0"
    echo "$1"
}
has() {  # has FILE "what it checks" "text that must be there"
    if grep -q -F -- "$3" "$1" 2>/dev/null; then echo "  ok    $2"; else echo "  FAIL  $2   (wanted: $3)"; sed 's/^/        | /' "$1" 2>/dev/null | cut -c1-230 | tail -8; fail=1; fi
}
hasnt() {
    if grep -q -F -- "$3" "$1" 2>/dev/null; then echo "  FAIL  $2   (must not hold: $3)"; fail=1; else echo "  ok    $2"; fi
}
count() {  # count FILE "what it checks" "text" N
    n="$(grep -c -F -- "$3" "$1" 2>/dev/null || true)"
    if [ "$n" = "$4" ]; then echo "  ok    $2"; else echo "  FAIL  $2   (wanted $4 of: $3, found $n)"; fail=1; fi
}
there() { if [ -e "$work/proj/$2" ]; then echo "  ok    $1"; else echo "  FAIL  $1   ($2 is not there)"; fail=1; fi; }
absent() { if [ -e "$work/proj/$2" ]; then echo "  FAIL  $1   ($2 is there)"; fail=1; else echo "  ok    $1"; fi; }

# The command stands in backticks: that is how a brain sends an exact command, and this body
# has no hand model to turn words into one.
make='[{"tool":"hand_run","args":{"goal":"`touch made.txt`"}},{"tool":"answer","args":{"text":"end"}}]'

# 1. A command that changes something and is on no list, run from a script: nobody can see a
#    question there, so none is put. A yes that happens to be waiting on the input is not read.
run "run from a script, auto mode does not ask about a command it has no rule for" auto '' '' 'y
' "$make"
count  "$work/out" "no question was put" "Run this command?" 0
absent "the command did not run" made.txt
has    "$work/told" "the brain is told which rule stopped it" "is not on the allow list"
has    "$work/told" "and that nobody could be asked" "nobody is at the terminal to allow it"
has    "$work/out" "the task still ended, and was not left waiting" "result   answered"

# 2. At a terminal the person is asked, and a yes lets it run.
if command -v tmux >/dev/null 2>&1; then
    run_tty "at a terminal, auto mode asks, and a yes lets it run" auto 'y' "$make"
    has    "$work/out" "the person is shown the command" "The hand wants to run: touch made.txt"
    count  "$work/out" "and asked once" "Run this command?" 1
    there  "the command ran after the yes" made.txt

    run_tty "a no is told to the brain with the reason" auto 'n' "$make"
    absent "the command did not run" made.txt
    has    "$work/told" "the brain is told which rule made it a question" "is not on the allow list"
    has    "$work/told" "and that the person said no" "and the person said no"
else
    echo "  (tmux is not installed: the two cases at a terminal were skipped)"
fi

# 3. A command that only looks is routine: nobody is asked.
run "a command that only looks is not asked about" auto '' '' '' '[{"tool":"hand_run","args":{"goal":"ls"}},{"tool":"answer","args":{"text":"end"}}]'
count  "$work/out" "nobody was asked" "The hand wants to run:" 0
has    "$work/told" "and it ran" "notes.txt"

# 4. The deny list is final: not asked about, not run, even with a yes waiting.
run "the deny list is final in auto mode" auto 'deny_run = ["touch *"]' '' 'y
' "$make"
count  "$work/out" "nobody was asked" "The hand wants to run:" 0
absent "and it did not run" made.txt

# 5. So is read-only mode.
run "read-only mode is final" read-only '' '' 'y
' "$make"
count  "$work/out" "nobody was asked" "The hand wants to run:" 0
absent "and it did not run" made.txt

# 6. Rounds. Two turns to a round, three rounds at most. Work that moves (a step carried out on
#    the pretend desktop in each round) is given the next round and finishes in the third.
click='{"tool":"tentacle_act","args":{"action":"click \"Favourites\""}}'
open='{"tool":"tentacle_act","args":{"action":"open \"Browser\""}}'
run "a task that moves is given another round" auto '' '[limits]
turns = 2
rounds = 3' '' "[$open,$click,$click,$click,$click,{\"tool\":\"answer\",\"args\":{\"text\":\"end\"}}]"
has    "$work/out" "the second round is announced" "round 2 of 3: the work is moving, so it goes on"
has    "$work/out" "and the third"                 "round 3 of 3"
has    "$work/out" "the task finished"             "result   answered"
has    "$work/out" "the record says how many rounds it took" "in 3 rounds"

# 7. A round that changes nothing that stayed is the last one: looking six times is not work.
look='{"tool":"tentacle_see","args":{"question":"what is here"}}'
run "a task that does not move is stopped after its round" auto '' '[limits]
turns = 2
rounds = 3' '' "[$look,$look,$look,$look,$look,$look]"
has    "$work/out" "it is stopped, with the reason" "2 turns went by without a change that stayed"
hasnt  "$work/out" "no second round was started"    "round 2 of 3"

# 8. Rounds are for auto mode. In ask mode a task has its turns and no more.
run "ask mode has one round" ask '' '[limits]
turns = 2
rounds = 3' 'y
y
y
y
' "[$click,$click,$click,$click,{\"tool\":\"answer\",\"args\":{\"text\":\"end\"}}]"
hasnt  "$work/out" "no second round" "round 2 of 3"
has    "$work/out" "it ran out of turns" "ran out of turns"

# 9. A brain that is slower than its time limit once is asked once more.
brain_env="FAKE_BRAIN_FAIL_FIRST=1"
run "a brain that fails to answer once is asked once more" auto '' '' '' '[{"tool":"answer","args":{"text":"here I am"}}]'
has    "$work/out" "the retry is said" "asking it once more"
has    "$work/out" "and the task finished" "result   answered"

# 10. A bench asks nobody anything. Its input here is a pipe that stays open and never says a
#     word, which is what another program running octo looks like: a question would wait for
#     ever. The command that would be a question is refused at once and the bench ends.
prepare auto '' '' "$make"
mkdir -p "$work/scn/one/files"
printf 'task = "do it"\n' > "$work/scn/one/scenario.toml"
printf 'one\n' > "$work/scn/one/files/notes.txt"
printf 'exit 0\n' > "$work/scn/one/check.sh"
mkfifo "$work/hold"
sleep 120 > "$work/hold" &
hold_pid=$!
( cd "$work" && exec "$octo" --config "$work/octo.toml" bench "$work/scn" --out "$work/bench-out" < "$work/hold" > "$work/bench.log" 2>&1 ) &
bench_pid=$!
i=0; while [ $i -lt 100 ] && kill -0 "$bench_pid" 2>/dev/null; do sleep 0.2; i=$((i+1)); done
if kill -0 "$bench_pid" 2>/dev/null; then ended=no; kill "$bench_pid" 2>/dev/null || true; else ended=yes; fi
wait "$bench_pid" 2>/dev/null || true
kill "$hold_pid" 2>/dev/null || true
wait "$hold_pid" 2>/dev/null || true
finish "a bench never waits for an answer"
if [ "$ended" = yes ]; then echo "  ok    the bench ended with its input open and silent"; else echo "  FAIL  the bench ended with its input open and silent   (it was still running after 20 s)"; fail=1; tail -5 "$work/bench.log" | cut -c1-160 | sed 's/^/        | /'; fi
count  "$work/bench.log" "no question was put" "Run this command?" 0
has    "$work/told" "the brain was told nobody could be asked" "nobody is at the terminal to allow it"
has    "$work/bench.log" "and the scenario was judged" "judge"

# A machine with 12% of its memory free. On macOS octo asks the system's `memory_pressure`; a
# stand-in with that name, in a folder only this case looks in, gives the answer.
if [ "$(uname -s)" = Darwin ]; then
    mkdir -p "$work/gauge"
    printf '#!/bin/sh\necho "System-wide memory free percentage: 12%%"\n' > "$work/gauge/memory_pressure"
    chmod +x "$work/gauge/memory_pressure"
    path_before="$PATH"; PATH="$work/gauge:$PATH"; export PATH
    ok='[{"tool":"answer","args":{"text":"end"}}]'
    run "with 12% of memory free, a config that names no limit works" auto '' '' '' "$ok"
    has    "$work/out" "the trace shows the 12%" "free=12%"
    has    "$work/out" "the task ends with its answer" "result   answered"
    hasnt  "$work/out" "and is not stopped for memory" "stopped by the spine"
    # The stop itself waits 20 seconds for memory to come back before it gives up.
    run "a limit the person set still stops a task" auto '' '[limits]
min_free_percent = 15' '' "$ok"
    has    "$work/out" "the task is stopped, with the person's number" "free memory stayed under 15%"
    PATH="$path_before"; export PATH
fi

[ "$fail" -eq 0 ] && echo "auto check: passed"
exit "$fail"
