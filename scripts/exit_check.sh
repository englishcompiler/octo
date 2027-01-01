#!/bin/sh
# The exit check: nothing octo started outlives it. A chat is opened with a stand-in model
# server, octo is ended in every way a person can end it (Ctrl+D, Ctrl+C twice, a plain kill,
# a closed terminal window, kill -9), and the check looks for the server afterwards. It also
# runs the cases where a server must NOT be stopped: another octo is still open, the person
# asked to keep it, octo did not start it, or its process number now belongs to something else.
#
# Why this exists: a model server holds gigabytes. One that is left running after octo is gone
# is memory the person cannot see and did not ask for. "octo stops what it started" has to be
# true however octo ends, and that can only be shown by ending it.
#
# Run it from the repository root after building:  sh scripts/exit_check.sh ./octo
set -eu

octo="${1:-./octo}"
case "$octo" in /*) ;; *) octo="$(pwd)/$octo" ;; esac
command -v tmux >/dev/null 2>&1 || { echo "exit check: tmux is not installed; skipped"; exit 0; }
command -v python3 >/dev/null 2>&1 || { echo "exit check: python3 is not installed; skipped"; exit 0; }
[ -x "$octo" ] || { echo "exit check: no binary at $octo (build it first)"; exit 1; }
here="$(cd "$(dirname "$0")" && pwd)"
work="$(cd "$(mktemp -d)" && pwd -P)"
sock="octo-exit-$$"
t() { tmux -L "$sock" "$@"; }
# Each step ends in "|| true": a step that finds nothing to stop must not fail the check.
trap 't kill-server >/dev/null 2>&1 || true; pkill -f "$work" 2>/dev/null || true; pkill -f "fake_server.py serve 4[0-9][0-9][0-9][0-9] " 2>/dev/null || true; rm -rf "$work"' EXIT
fail=0
ok() { echo "  ok    $1"; }
bad() { echo "  FAIL  $1"; fail=1; }

# Ports of this check's own, so that its stand-in servers can be told from anything else.
# (Set in this shell, not printed: a counter inside $(...) would never move.)
p=$((40000 + $$ % 9000))
port() { p=$((p + 1)); }
server() { pgrep -f "fake_server.py serve $1 " >/dev/null 2>&1; }
# gone PORT WHAT [SECONDS]: the server is stopped within the time.
gone() {
    i=0; while server "$1" && [ $i -lt $(( ${3:-6} * 5 )) ]; do sleep 0.2; i=$((i+1)); done
    if server "$1"; then bad "$2   (the server on port $1 is still running)"; pkill -f "fake_server.py serve $1 " 2>/dev/null || true; else ok "$2"; fi
}
still() { if server "$1"; then ok "$2"; else bad "$2   (the server on port $1 is gone)"; fi; }
# conf NAME PORT [EXTRA]: a body with one large model on a stand-in server octo can start.
conf() {
    d="$work/$1"; mkdir -p "$d/home" "$d/proj" "$d/proj2"
    printf '[body]\nbrain = "big"\nhands = "none"\nlegs = "none"\n[models.big]\nurl = "http://127.0.0.1:%s/v1"\nmodel = "standin"\nheavy = true\nstart = "%s"\n%s\n[project]\ntest = "off"\n' "$2" "${4:-python3 $here/fake_server.py serve $2 1}" "${3:-}" > "$d/octo.toml"
}
# run NAME ARGS...: octo at a plain terminal, in the case's own home.
run() { n="$1"; shift; ( cd "$work/$n/proj" && env -u XDG_CONFIG_HOME -u XDG_STATE_HOME -u XDG_DATA_HOME HOME="$work/$n/home" "$octo" --config "$work/$n/octo.toml" "$@" ); }
# open NAME [SESSION] [FOLDER] [CONFIG]: a chat on the interactive screen, in the case's home;
# waits until the brain answers.
open() { launch "$@"; awake "${2:-$1}"; }
# launch: the same, without waiting.
launch() {
    s="${2:-$1}"
    t new-session -d -s "$s" -x 220 -y 50 "cd '$work/$1/${3:-proj}' && exec env -u XDG_CONFIG_HOME -u XDG_STATE_HOME -u XDG_DATA_HOME HOME='$work/$1/home' '$octo' --config '$work/$1/${4:-octo}.toml'"
    t set-option -t "$s" remain-on-exit on >/dev/null 2>&1 || true
}
awake() { i=0; while [ $i -lt 80 ] && ! t capture-pane -p -S -100 -t "$1" 2>/dev/null | grep -q -E 'ready in|answering'; do sleep 0.25; i=$((i+1)); done; }
pid_of() { t display-message -p -t "$1" '#{pane_pid}'; }
shown() { t capture-pane -p -S -200 -t "$1" 2>/dev/null; }
# says SESSION WHAT TEXT: the pane holds the text, within a few seconds.
says() {
    i=0; while [ $i -lt 30 ] && ! shown "$1" | grep -q -F -- "$3"; do sleep 0.2; i=$((i+1)); done
    if shown "$1" | grep -q -F -- "$3"; then ok "$2"; else bad "$2   (wanted: $3)"; shown "$1" | grep -v '^$' | tail -6 | cut -c1-200 | sed 's/^/        | /'; fi
}
# What octo still has written down: the folders of octos, and any server kept on purpose.
lists() { d="$work/$1/home/.local/state/octo/owned"; { ls "$d" 2>/dev/null | grep -v '^kept$'; ls "$d/kept" 2>/dev/null | sed 's/^/kept\//'; } | tr '\n' ' '; }
# tidy NAME WHAT [PID]: nothing is left written down, and no watcher.
tidy() {
    sleep 1.5
    left="$(lists "$1")"
    w=""; [ -n "${3:-}" ] && w="$(pgrep -f "octo-watch $3 " 2>/dev/null || true)"
    if [ -z "$left" ] && [ -z "$w" ]; then ok "$2"; else bad "$2   (left written down: ${left:-nothing}; watcher: ${w:-none})"; fi
}

t new-session -d -s holder -x 80 -y 10 "sleep 900"

echo "leaving a chat stops what it started, and says so"
port; conf clean "$p"; open clean; o="$(pid_of clean)"
still "$p" "the chat started the brain's server"
t send-keys -t clean C-d
gone "$p" "Ctrl+D: the server is stopped"
says clean "the person is told what was stopped" "octo has left and stopped the brain's server (big)."
says clean "and what the memory looks like" "of memory is free."
tidy clean "nothing is left written down, and no watcher" "$o"

port; conf ctrlc "$p"; open ctrlc; o="$(pid_of ctrlc)"
t send-keys -t ctrlc C-c; sleep 0.3; t send-keys -t ctrlc C-c
gone "$p" "Ctrl+C twice: the server is stopped"
tidy ctrlc "nothing is left written down, and no watcher" "$o"

echo "however octo is ended, its watcher clears up"
port; conf term "$p"; open term; o="$(pid_of term)"; kill -TERM "$o"
gone "$p" "a plain kill: the server is stopped"
tidy term "nothing is left written down, and no watcher" "$o"

port; conf hup "$p"; open hup; o="$(pid_of hup)"; t kill-session -t hup
gone "$p" "the terminal window is closed: the server is stopped"
tidy hup "nothing is left written down, and no watcher" "$o"

port; conf nine "$p"; open nine; o="$(pid_of nine)"; kill -KILL "$o"
gone "$p" "kill -9: the server is stopped"
tidy nine "nothing is left written down, and no watcher" "$o"

echo "a runtime that keeps the model in a child process is stopped with its child"
port
printf '#!/bin/sh\npython3 "%s/fake_server.py" serve "$1" 1 &\nwait\n' "$here" > "$work/wrap.sh"
conf tree "$p" "" "sh $work/wrap.sh $p"; open tree
still "$p" "the server runs under a parent process"
t send-keys -t tree C-d
gone "$p" "the child that holds the model is stopped too"

echo "a command octo was in the middle of is ended with it"
port; conf cmd "$p"
sed -i.bak "s|^test = \"off\"|test = \"sleep 3$p\"|" "$work/cmd/octo.toml"
# `exec`, so that the number kept is octo's own and not a wrapper shell's.
( cd "$work/cmd/proj" && exec env -u XDG_CONFIG_HOME -u XDG_STATE_HOME -u XDG_DATA_HOME HOME="$work/cmd/home" "$octo" --config "$work/cmd/octo.toml" --plain "say hello" ) > "$work/cmd/out" 2>&1 &
echo $! > "$work/cmd/pid"
i=0; while [ $i -lt 40 ] && ! pgrep -f "sleep 3$p" >/dev/null 2>&1; do sleep 0.25; i=$((i+1)); done
if pgrep -f "sleep 3$p" >/dev/null 2>&1; then ok "a single run is in the middle of its test command"; else bad "a single run is in the middle of its test command"; fi
kill -KILL "$(cat "$work/cmd/pid")" 2>/dev/null || true
wait "$(cat "$work/cmd/pid")" 2>/dev/null || true
i=0; while pgrep -f "sleep 3$p" >/dev/null 2>&1 && [ $i -lt 30 ]; do sleep 0.2; i=$((i+1)); done
if pgrep -f "sleep 3$p" >/dev/null 2>&1; then bad "kill -9 during a command: the command is ended"; pkill -f "sleep 3$p" || true; else ok "kill -9 during a command: the command is ended"; fi

echo "a bench that is cut off stops the servers its scenario started"
port; conf benchcase "$p" "" "python3 $here/fake_server.py serve $p 30"
mkdir -p "$work/benchcase/scn/one/files"
printf 'task = "say hello"\n' > "$work/benchcase/scn/one/scenario.toml"
printf 'hello\n' > "$work/benchcase/scn/one/files/a.txt"
printf 'exit 0\n' > "$work/benchcase/scn/one/check.sh"
( cd "$work/benchcase/proj" && exec env -u XDG_CONFIG_HOME -u XDG_STATE_HOME -u XDG_DATA_HOME HOME="$work/benchcase/home" "$octo" --config "$work/benchcase/octo.toml" bench "$work/benchcase/scn" --out "$work/benchcase/out" ) > "$work/benchcase/log" 2>&1 &
echo $! > "$work/benchcase/pid"
i=0; while [ $i -lt 60 ] && ! server "$p"; do sleep 0.25; i=$((i+1)); done
still "$p" "the bench started the brain's server for its scenario"
kill -KILL "$(cat "$work/benchcase/pid")" 2>/dev/null || true
wait "$(cat "$work/benchcase/pid")" 2>/dev/null || true
gone "$p" "kill -9 during a bench: the server is stopped" 10

echo "an open microphone is closed with octo"
port; mkdir -p "$work/earcase/say"
printf 'while [ ! -s "$2/next" ]; do sleep 0.1; done\n' > "$work/earcase/rec.sh"
conf earcase "$p" "[ear]
listen = \"sh $work/earcase/rec.sh {wav} $work/earcase/say\"
transcribe = \"true\""
open earcase; o="$(pid_of earcase)"
t send-keys -t earcase -l "/listen"; t send-keys -t earcase Enter
says earcase "the ear is open" "ear open "
i=0; while [ $i -lt 20 ] && ! pgrep -f "$work/earcase/rec.sh" >/dev/null 2>&1; do sleep 0.25; i=$((i+1)); done
if pgrep -f "$work/earcase/rec.sh" >/dev/null 2>&1; then ok "its recorder is running"; else bad "its recorder is running"; fi
kill -KILL "$o"
i=0; while pgrep -f "$work/earcase/rec.sh" >/dev/null 2>&1 && [ $i -lt 50 ]; do sleep 0.2; i=$((i+1)); done
if pgrep -f "$work/earcase/rec.sh" >/dev/null 2>&1; then bad "kill -9: the recorder is stopped"; else ok "kill -9: the recorder is stopped"; fi
gone "$p" "and so is the server"

echo "a server an earlier octo left running is taken over, and stopped by the chat that took it"
port; conf orphan "$p"; open orphan; o="$(pid_of orphan)"
# With its watcher gone too, nothing clears up: this is what an octo before 0.8 left behind.
w="$(cut -f3 "$work/orphan/home/.local/state/octo/owned/$o/octo" | head -1)"
kill "$w" 2>/dev/null || true; kill -KILL "$o"; sleep 2
still "$p" "with no watcher, a killed octo's server is left running"
open orphan orphan2 proj2
says orphan2 "a chat in another folder takes it over, and says so" "took over the brain's server (big), left running by an earlier octo."
t send-keys -t orphan2 C-d
gone "$p" "and stops it when it ends"

echo "octo up warms the body; the next chat stops it, and so does octo down"
port; conf up "$p"; run up up > "$work/up/up.out" 2>&1 || true
still "$p" "octo up starts the server and leaves it running"
open up
says up "the chat takes it over" "took over the brain's server (big)"
t send-keys -t up C-d
gone "$p" "and stops it when it ends"
run up up > "$work/up/up.out" 2>&1 || true
run up down > "$work/up/down.out" 2>&1 || true
gone "$p" "octo down stops what octo up started"
if grep -q "stopped big (pid" "$work/up/down.out"; then ok "and names it"; else bad "and names it"; fi

echo "two chats share a server: the last one out stops it"
port; conf two "$p"; open two a; open two b proj2
says b "the second chat finds the server answering" "answering"
t send-keys -t a C-d; sleep 2.5
still "$p" "the first chat leaves: the server stays for the second"
says a "and says who has it now" "for the other octo that is open (process $(pid_of b))"
t send-keys -t b C-d
gone "$p" "the second chat leaves: the server is stopped"
says b "and says so" "octo has left and stopped the brain's server (big)."

echo "two chats opened one right after the other wait for one server, and do not start two"
port; conf pair "$p" "" "python3 $here/fake_server.py serve $p 5"
launch pair pa proj; sleep 1.5; launch pair pb proj2
awake pa; awake pb
says pb "the second chat waits for the server the first is starting" "answering: another octo was starting it,"
if [ "$(pgrep -f "fake_server.py serve $p " | wc -l | tr -d ' ')" = 1 ]; then ok "one server runs, not two"; else bad "one server runs, not two"; fi
if [ -e "$work/pair/proj2/.octo/server-big.log" ]; then bad "the second chat started none"; else ok "the second chat started none"; fi
t send-keys -t pa C-d; sleep 2.5
still "$p" "the first chat leaves: the server stays for the second"
t send-keys -t pb C-d
gone "$p" "the second chat leaves: the server is stopped"
tidy pair "nothing is left written down, and no watcher"

echo "on_exit = \"keep\" leaves the server up, and octo down still stops it"
port; conf keep "$p" '[limits]
on_exit = "keep"'; open keep
t send-keys -t keep C-d; sleep 2.5
still "$p" "the server is left running"
says keep "the person is told why, and how to stop it" 'Still running, as on_exit = "keep" asks: the brain'"'"'s server (big). `octo down` stops it.'
run keep ps > "$work/keep/ps.out" 2>&1 || true
if grep -q "up, octo's (pid" "$work/keep/ps.out"; then ok "octo ps shows it as octo's"; else bad "octo ps shows it as octo's"; cut -c1-150 "$work/keep/ps.out" | sed 's/^/        | /'; fi
run keep down > /dev/null 2>&1 || true
gone "$p" "octo down stops it"
run keep --plain "say hello" > "$work/keep/single.out" 2>&1 || true
sleep 1.5
still "$p" "a single run leaves its server up as well"
run keep --plain "say hello" > "$work/keep/single.out" 2>&1 || true
sleep 1.5
if [ "$(pgrep -f "fake_server.py serve $p " | wc -l | tr -d ' ')" = 1 ]; then ok "and the next run uses that one"; else bad "and the next run uses that one"; fi
run keep down > /dev/null 2>&1 || true
gone "$p" "octo down stops it"
tidy keep "nothing is left written down, and no watcher"

echo "a server octo did not start is not octo's to stop"
port; conf theirs "$p"
python3 "$here/fake_server.py" serve "$p" 1 > /dev/null 2>&1 &
sleep 1.5; open theirs
t send-keys -t theirs C-d; sleep 2.5
still "$p" "it is still running after the chat"
says theirs "and the person is told it still holds memory" "Not octo's to stop, and still holding memory: big."
run theirs ps > "$work/theirs/ps.out" 2>&1 || true
if grep -q "up, not" "$work/theirs/ps.out"; then ok "octo ps shows it as not octo's"; else bad "octo ps shows it as not octo's"; cut -c1-150 "$work/theirs/ps.out" | sed 's/^/        | /'; fi
run theirs down > /dev/null 2>&1 || true
still "$p" "octo down leaves it alone"
# The same server, with an address that asks it to give its memory back.
printf '[body]\nbrain = "big"\nhands = "none"\nlegs = "none"\n[models.big]\nurl = "http://127.0.0.1:%s/v1"\nmodel = "standin"\nheavy = true\nrelease = "http://127.0.0.1:%s/v1/memory/release"\n[project]\ntest = "off"\n' "$p" "$p" > "$work/theirs/octo.toml"
open theirs theirs2
t send-keys -t theirs2 C-d; sleep 2.5
says theirs2 "a server that can give its memory back is asked to" "Asked to give its memory back: big."
still "$p" "and stays up"
pkill -f "fake_server.py serve $p " || true
wait 2>/dev/null || true

echo "a process number that now belongs to something else is never stopped"
port; conf reuse "$p"; kept="$work/reuse/home/.local/state/octo/owned/kept"; mkdir -p "$kept"
( exec sleep 311 ) > /dev/null 2>&1 & other=$!
( exec sleep 312 ) > /dev/null 2>&1 & mine=$!
since="$(LC_ALL=C ps -p "$mine" -o lstart= | sed 's/^ *//; s/ *$//')"
printf 'Mon Jan  1 00:00:00 2001\tbig\n' > "$kept/$other"
printf '%s\tbig\n' "$since" > "$kept/$mine"
printf '%s\tbig\n' "$since" > "$kept/1"
printf 'not a server at all\n' > "$kept/notes"
run reuse down > "$work/reuse/down.out" 2>&1 || true
if kill -0 "$other" 2>/dev/null; then ok "a file whose start does not match is not acted on"; else bad "a file whose start does not match is not acted on"; fi
if kill -0 "$mine" 2>/dev/null; then bad "a file whose start matches is stopped"; kill "$mine" || true; else ok "a file whose start matches is stopped"; fi
kill "$other" 2>/dev/null || true
wait 2>/dev/null || true

echo "two octos that leave at the same moment lose no server between them"
# One home, two chats, each with a server of its own. One is killed and the other leaves a
# moment later: the killed one's watcher is handing its server over just as the other goes.
port; pa="$p"; conf race "$pa"; port; pb="$p"
sed "s/$pa/$pb/g" "$work/race/octo.toml" > "$work/race/b.toml"
lost=0; rounds=0
for gap in 0 0.3 0.6 0.9 1.0 1.1 1.3 1.6; do
    rounds=$((rounds + 1))
    open race ra proj; open race rb proj2 b
    kill -KILL "$(pid_of rb)"; sleep "$gap"; t send-keys -t ra C-d
    i=0; while { server "$pa" || server "$pb"; } && [ $i -lt 60 ]; do sleep 0.2; i=$((i+1)); done
    sleep 1.5
    if server "$pa" || server "$pb" || [ -n "$(lists race)" ]; then
        lost=$((lost + 1)); echo "        | $gap s apart: servers left: $(pgrep -f "fake_server.py serve ($pa|$pb) " | tr '\n' ' ') written down: $(lists race)"
        pkill -f "fake_server.py serve $pa " || true; pkill -f "fake_server.py serve $pb " || true
        rm -rf "$work/race/home/.local/state/octo/owned"
    fi
    t kill-session -t ra 2>/dev/null || true; t kill-session -t rb 2>/dev/null || true
done
if [ "$lost" = 0 ]; then ok "$rounds rounds, the kill and the leaving 0 to 1.6 s apart: both servers stopped, nothing left written down"; else bad "$lost of $rounds rounds left a server or a file behind"; fi

echo "an octo cut off in the middle of leaving is cleared up after"
# A server that ignores the request to stop: leaving takes 15 s, and octo is killed 2 s in.
port
printf 'trap "" TERM\npython3 "%s/fake_server.py" serve "$1" 1 &\nwait\n' "$here" > "$work/stubborn.sh"
conf mid "$p" "" "sh $work/stubborn.sh $p"; open mid; o="$(pid_of mid)"
t send-keys -t mid C-d; sleep 2
still "$p" "the server has not stopped yet when octo is killed"
kill -KILL "$o" 2>/dev/null || true
gone "$p" "its watcher finishes the leaving: the server is stopped" 40
tidy mid "nothing is left written down, and no watcher" "$o"

echo "the clean-up command does nothing to an octo that is still running"
port; conf live "$p"; open live; o="$(pid_of live)"
run live reap "$o" > /dev/null 2>&1 || true
sleep 1
still "$p" "octo reap of a running octo leaves its server alone"
t send-keys -t live C-d
gone "$p" "and that octo still stops it when it leaves"

echo "a single run says nothing about leaving"
port; conf single "$p"; run single --plain "say hello" > "$work/single/out" 2>&1 || true
if grep -q "octo has left" "$work/single/out"; then bad "no parting words after a single run"; else ok "no parting words after a single run"; fi
gone "$p" "and its server is stopped"

if pgrep -f "octo-watch [0-9]* $octo" >/dev/null 2>&1; then bad "no watcher of this check is left running"; pkill -f "octo-watch [0-9]* $octo" || true; else ok "no watcher of this check is left running"; fi
if [ "$fail" = 0 ]; then echo "exit check: passed"; else echo "exit check: FAILED"; exit 1; fi
