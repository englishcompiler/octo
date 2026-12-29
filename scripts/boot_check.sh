#!/bin/sh
# The boot check: how a chat wakes its body, start to end, with stand-in servers and no model.
# It reads what the person is told when a part answers, wakes slowly, has to wait its turn,
# cannot start, or has no way to start, and that the chat stops what it started when it ends.
#
# Why this exists: "is the brain running?" must never be a guess. Each case here is a state a
# person has met: a model still loading, a program that is not installed, a port already taken.
#
# Run it from the repository root after building:  sh scripts/boot_check.sh ./octo
set -eu

octo="${1:-./octo}"
case "$octo" in /*) ;; *) octo="$(pwd)/$octo" ;; esac
[ -x "$octo" ] || { echo "boot check: no binary at $octo (build it first)"; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "boot check: python3 is not installed; skipped"; exit 0; }
here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
squat_pid=""
# Each step ends in "|| true": under "set -e" a step that finds nothing to stop would otherwise
# end the script with an error, after every case had passed, and leave the work folder behind.
trap '[ -n "$squat_pid" ] && kill "$squat_pid" 2>/dev/null || true; pkill -f "$work" 2>/dev/null || true; rm -rf "$work"' EXIT
port() { python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])'; }
mkdir "$work/proj" "$work/home"
fail=0
has() {
    if grep -q -F -- "$3" "$1" 2>/dev/null; then echo "  ok    $2"; else echo "  FAIL  $2   (wanted: $3)"; sed 's/^/        | /' "$1" 2>/dev/null | cut -c1-200 | tail -8; fail=1; fi
}
hasnt() {
    if grep -q -F -- "$3" "$1" 2>/dev/null; then echo "  FAIL  $2   (must not hold: $3)"; fail=1; else echo "  ok    $2"; fi
}
# chat CONFIG INPUT -> $work/out : one chat at a plain terminal, in a home of its own.
chat() {
    printf '%s' "$1" > "$work/octo.toml"
    ( cd "$work/proj" && printf '%s' "$2" | env -u XDG_CONFIG_HOME -u XDG_STATE_HOME -u XDG_DATA_HOME HOME="$work/home" FAKE_BRAIN_STARTS="$work/starts" "$octo" --config "$work/octo.toml" --plain > "$work/out" 2>&1 ) || true
}

p1="$(port)"; p2="$(port)"; p3="$(port)"; p4="$(port)"

# 1. A brain that takes two seconds to load, a second large model, and a part whose program is
#    not on this machine.
echo "each part says what state it is in"
chat "[body]
brain = \"big\"
hands = \"second\"
legs = \"gone\"
[models.big]
url = \"http://127.0.0.1:$p1/v1\"
model = \"standin\"
heavy = true
start = \"python3 $here/fake_server.py serve $p1 2\"
[models.second]
url = \"http://127.0.0.1:$p2/v1\"
model = \"standin\"
heavy = true
start = \"python3 $here/fake_server.py serve $p2 1\"
[models.gone]
url = \"http://127.0.0.1:$p3/v1\"
model = \"x\"
start = \"no-such-runtime serve --port $p3\"
[project]
test = \"off\"
" ''
has   "$work/out" "the brain is waited for until its model is loaded" "brain  big                ready in"
has   "$work/out" "a second large model is left asleep, and the reason is given" "asleep until its limb works: it and big do not fit in memory together"
has   "$work/out" "a missing program is named" "NOT RUNNING: its program, no-such-runtime, is not installed"
hasnt "$work/out" "with the brain up there is no warning about it" "The brain is not answering"
sleep 1
if pgrep -f "$here/fake_server.py serve $p1" >/dev/null 2>&1; then echo "  FAIL  the chat stops the brain's server when it ends"; fail=1; else echo "  ok    the chat stops the brain's server when it ends"; fi

# 2. The brain's port is already taken by something else: its server dies at once.
echo "a brain that cannot start is not passed over in silence"
python3 -c "
import socket, time
s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); s.bind(('127.0.0.1', $p4)); time.sleep(60)" &
squat_pid=$!
sleep 0.5
chat "[body]
brain = \"big\"
hands = \"none\"
legs = \"none\"
[models.big]
url = \"http://127.0.0.1:$p4/v1\"
model = \"standin\"
start = \"python3 $here/fake_server.py serve $p4 1\"
[project]
test = \"off\"
" ''
kill "$squat_pid" 2>/dev/null || true; wait "$squat_pid" 2>/dev/null || true; squat_pid=""
has   "$work/out" "the person is told it did not start, and why" "DID NOT START: another program already uses its port"
has   "$work/out" "and where its log is" "its log:"
has   "$work/out" "and that no task can start" "The brain is not answering yet, so a task cannot start"

# 3. A brain with no start line that is not running: octo cannot start it, and says so.
echo "a model octo has no way to start"
chat "[body]
brain = \"far\"
hands = \"none\"
legs = \"none\"
[models.far]
url = \"http://127.0.0.1:$p3/v1\"
model = \"standin\"
[project]
test = \"off\"
" ''
has   "$work/out" "it says so and what to do" "NOT RUNNING, and octo has no command to start it"

# 4. Two tasks in one chat: the brain is started once, not once per task. (The word "serve" at
#    the end of its start line is what octo knows a model server by when it clears up.)
echo "the brain stays up from one task to the next"
rm -f "$work/starts"
printf '%s' '{"tasks":[{"when":"first","steps":[{"tool":"answer","args":{"text":"one"}}]},{"when":"second","steps":[{"tool":"answer","args":{"text":"two"}}]}]}' > "$work/script.json"
chat "[body]
brain = \"scripted\"
hands = \"none\"
legs = \"none\"
[models.scripted]
url = \"http://127.0.0.1:$p1/v1\"
model = \"scripted\"
start = \"python3 $here/fake_brain.py $p1 $work/script.json $work/told serve\"
[project]
test = \"off\"
" 'the first task
the second task
'
has   "$work/out" "the first task ran" "one"
has   "$work/out" "the second task ran" "two"
n="$(grep -c start "$work/starts" 2>/dev/null || true)"
if [ "$n" = "1" ]; then echo "  ok    the brain's server was started once for both"; else echo "  FAIL  the brain's server was started once for both   (started $n times)"; fail=1; fi
sleep 1
if pgrep -f "$here/fake_brain.py $p1" >/dev/null 2>&1; then echo "  FAIL  and stopped when the chat ended"; fail=1; else echo "  ok    and stopped when the chat ended"; fi

# 5. /rest gives the models' memory back in the middle of a chat, and the next task starts the
#    brain again without being told to.
echo "a chat can rest its models and take them up again"
rm -f "$work/starts"
chat "[body]
brain = \"scripted\"
hands = \"none\"
legs = \"none\"
[models.scripted]
url = \"http://127.0.0.1:$p1/v1\"
model = \"scripted\"
start = \"python3 $here/fake_brain.py $p1 $work/script.json $work/told serve\"
[project]
test = \"off\"
" 'the first task
/rest
/rest
the second task
'
has   "$work/out" "the rest says what it stopped" "resting: stopped 1 model server octo had started"
has   "$work/out" "a second rest has nothing to stop, and says so" "nothing to rest"
has   "$work/out" "the task after the rest ran" "two"
n="$(grep -c start "$work/starts" 2>/dev/null || true)"
if [ "$n" = "2" ]; then echo "  ok    the brain's server was started again for it"; else echo "  FAIL  the brain's server was started again for it   (started $n times)"; fail=1; fi
sleep 1
if pgrep -f "$here/fake_brain.py $p1" >/dev/null 2>&1; then echo "  FAIL  and stopped when the chat ended"; fail=1; else echo "  ok    and stopped when the chat ended"; fi

[ "$fail" -eq 0 ] && echo "boot check: passed"
exit "$fail"
