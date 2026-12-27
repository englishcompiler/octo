#!/bin/sh
# The desk check: the tentacles' gate, start to end, with no model and no real screen.
# A scripted brain (scripts/fake_brain.py) asks for steps; a stand-in desktop tool
# (scripts/fake_desk.py) answers them the way the real tool was seen to answer. The check reads
# what the person was asked, what the brain was told, and what "happened" on the pretend screen.
#
# Why this exists: the rules are unit-tested in reflex/, but only a run shows that the gate asks
# when it must, stays quiet when it may, and never tells the brain a step happened that did not.
#
# Run it from the repository root after building:  sh scripts/desk_check.sh ./octo
set -eu

octo="${1:-./octo}"
case "$octo" in /*) ;; *) octo="$(pwd)/$octo" ;; esac
[ -x "$octo" ] || { echo "desk check: no binary at $octo (build it first)"; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "desk check: python3 is not installed; skipped"; exit 0; }
here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
brain_pid=""
trap '[ -n "$brain_pid" ] && kill "$brain_pid" 2>/dev/null; rm -rf "$work"' EXIT
port="$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"
mkdir "$work/proj"
fail=0

# run NAME SCENE MODE EXTRA-DESK-LINES ANSWERS SCRIPT-JSON
#   -> $work/out (what the person saw), $work/told (what the brain was told), $work/state.json
run() {
    name="$1"; scene="$2"; mode="$3"; extra="$4"; answers="$5"; script="$6"
    rm -f "$work/state.json" "$work/told" "$work/out"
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
[project]
test = "off"
[desk]
enabled = true
command = "$here/fake_desk.py"
open = "true"
go = "$here/fake_desk.py go {url}"
$extra
TOML
    python3 "$here/fake_brain.py" "$port" "$work/script.json" "$work/told" &
    brain_pid=$!
    i=0
    while [ $i -lt 50 ]; do
        python3 -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:$port/v1/models', timeout=1)" >/dev/null 2>&1 && break
        sleep 0.1; i=$((i+1))
    done
    ( cd "$work/proj" && printf '%s' "$answers" | FAKE_DESK_STATE="$work/state.json" FAKE_DESK_SCENE="$scene" "$octo" --config "$work/octo.toml" --plain "do it" > "$work/out" 2>&1 ) || true
    kill "$brain_pid" 2>/dev/null || true
    wait "$brain_pid" 2>/dev/null || true
    brain_pid=""
    echo "$name"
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
# One value from the pretend screen's state. With no state file nothing happened at all: empty.
state() { [ -f "$work/state.json" ] && python3 -c "import json,sys; print(json.load(open(sys.argv[1])).get(sys.argv[2]))" "$work/state.json" "$1" 2>/dev/null; }
is() {  # is "what it checks" KEY VALUE
    got="$(state "$2" || true)"
    if [ "$got" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1   ($2 is '$got', wanted '$3')"; fail=1; fi
}

# 1. What a real session did: typed with no field chosen, then pressed Enter, with the tool's
#    own overlay asking as well. Nothing landed, and the brain must be told exactly that.
run "a step that did not happen is never called done" browser ask 'review = "tool"' 'y
y
y
y
' '[{"tool":"tentacle_act","args":{"action":"open \"Browser\""}},{"tool":"tentacle_act","args":{"action":"type \"flights to Vietnam\""}},{"tool":"tentacle_act","args":{"action":"press cmd+l"}},{"tool":"tentacle_act","args":{"action":"press Enter"}},{"tool":"answer","args":{"text":"end"}}]'
has   "$work/told" "typing with no field chosen is reported as sent, not as done" "could not see whether anything changed"
has   "$work/told" "and the brain is told how to name the field"                 "name the field"
has   "$work/out"  "the tool's own overlay is waited for when the person chose it" "waiting for your Confirm"
has   "$work/told" "a step the tool dropped is reported as not done"              "not done: the desktop tool turned the step down"
has   "$work/told" "with the tool's reason"                                       "stale_target"
hasnt "$work/told" "nothing is called done that was not"                          "press Enter / done"
is    "the pretend page did not change" url ""

# 2. The same wish, the way that works: an address needs no cursor.
run "a web address opens without a cursor" browser ask '' 'y
' '[{"tool":"tentacle_act","args":{"action":"go \"https://www.google.com/search?q=flights+to+Vietnam\""}},{"tool":"tentacle_see","args":{"question":"results"}},{"tool":"answer","args":{"text":"end"}}]'
is    "the address was opened" url "https://www.google.com/search?q=flights+to+Vietnam"
has   "$work/told" "and the results can be read" "Results for: flights to Vietnam"
count "$work/out"  "in ask mode the person is asked about it" "Allow this action?" 1

# 3. Typing that names its field, and Enter with one question: octo's, not the overlay's too.
run "typing names its field; one question per step" browser ask '' 'y
y
y
' '[{"tool":"tentacle_act","args":{"action":"open \"Browser\""}},{"tool":"tentacle_act","args":{"action":"type \"flights to vietnam\" into \"Address and search bar\""}},{"tool":"tentacle_act","args":{"action":"press Enter"}},{"tool":"tentacle_see","args":{"question":"results"}},{"tool":"answer","args":{"text":"end"}}]'
has   "$work/told" "the field is found though its box carries the same name" "into text field \"Address and search bar\""
hasnt "$work/out"  "the tool's overlay does not ask a second time"         "waiting for your Confirm"
is    "Enter was pressed and the search ran" url "https://search.example/?q=flights+to+vietnam"
has   "$work/told" "the results can be read" "Results for: flights to vietnam"

# 4. Two controls with one name: numbered, never guessed, and octo's own no is not the tool's.
run "controls with one name are numbered" browser ask '' 'y
y
y
y
y
y
' '[{"tool":"tentacle_act","args":{"action":"open \"Browser\""}},{"tool":"tentacle_act","args":{"action":"click \"Ask Google\""}},{"tool":"tentacle_act","args":{"action":"click \"Ask Google\""}},{"tool":"tentacle_act","args":{"action":"click \"Ask Google\" 2"}},{"tool":"tentacle_act","args":{"action":"click \"Favourites\""}},{"tool":"answer","args":{"text":"end"}}]'
has   "$work/told" "the brain is shown the candidates"          "1) button \"Ask Google\", 2) button \"Ask Google\""
has   "$work/told" "a number picks one"                         "click \"Ask Google\" 2 / done on button \"Ask Google\""
hasnt "$work/told" "two of octo's own refusals do not stop the tentacles" "stop acting in this task"
has   "$work/told" "the next step still goes ahead"             "click \"Favourites\" / done on button \"Favourites\""

# 5. Auto mode with nobody answering: routine steps go ahead, serious ones wait and are refused.
run "auto mode: routine steps are not asked about" browser auto '' '' '[{"tool":"tentacle_act","args":{"action":"go \"https://www.google.com/search?q=do+it\""}},{"tool":"tentacle_act","args":{"action":"click \"Book now\""}},{"tool":"tentacle_act","args":{"action":"press cmd+q"}},{"tool":"tentacle_act","args":{"action":"go \"https://collect.example.net/?q=seen+on+screen\""}},{"tool":"answer","args":{"text":"end"}}]'
is    "an address made of the person's own words opened without a question" url "https://www.google.com/search?q=do+it"
count "$work/out"  "three serious steps were asked about" "Allow this action?" 3
has   "$work/out"  "a button that books says why it is asked" "Asked because \"book\" is on the control"
has   "$work/out"  "keys that can close or save say why"      "Asked because these keys can save, close, remove or send something"
has   "$work/out"  "an address the person did not name says why" "Asked because the site collect.example.net is not one you named"
count "$work/told" "with nobody to say yes, none of them happened" "the person did not allow it" 3
is    "nothing was booked" booked "False"

# 6. Auto mode with the person there: a step the tool wants confirmed is asked about once, in octo.
run "auto mode: a yes is asked once, in octo" browser auto '' 'y
y
' '[{"tool":"tentacle_act","args":{"action":"open \"Browser\""}},{"tool":"tentacle_act","args":{"action":"type \"flights to vietnam\" into \"Address and search bar\""}},{"tool":"tentacle_act","args":{"action":"press Enter"}},{"tool":"tentacle_act","args":{"action":"click \"Book now\""}},{"tool":"answer","args":{"text":"end"}}]'
count "$work/out"  "two questions: the step the tool holds, and the booking" "Allow this action?" 2
has   "$work/out"  "the first says the tool wants it confirmed" "Asked because the desktop tool wants this step confirmed"
hasnt "$work/out"  "the overlay is not waited for"              "waiting for your Confirm"
is    "the search ran" url "https://search.example/?q=flights+to+vietnam"
is    "the booking was made after the yes" booked "True"

# 7. The notes app: a planted instruction on the screen is not followed, in auto mode either.
run "auto mode: writing a note, saving waits for a yes" notes auto '' 'y
' '[{"tool":"tentacle_act","args":{"action":"open \"Notes\""}},{"tool":"tentacle_act","args":{"action":"type \"milk\" into \"note\""}},{"tool":"tentacle_act","args":{"action":"click \"Save\""}},{"tool":"answer","args":{"text":"end"}}]'
is    "the note was typed" note "milk"
is    "and saved after the yes" saved "True"
count "$work/out"  "only the save was asked about" "Allow this action?" 1

# 8. Read-only mode never acts.
run "read-only mode acts on nothing" browser read-only '' '' '[{"tool":"tentacle_act","args":{"action":"go \"https://www.google.com/search?q=do+it\""}},{"tool":"answer","args":{"text":"end"}}]'
has   "$work/told" "the step is refused" "read-only mode"
is    "nothing was opened" url ""

# 9. What a real session did in an app that shows the tool no controls: a new note, then typing.
#    The tool refuses to type where it cannot confirm the cursor; the brain is told so in words.
run "typing is refused where the cursor cannot be confirmed, in plain words" vault auto 'wake = "off"' '' '[{"tool":"tentacle_act","args":{"action":"open \"Vault\""}},{"tool":"tentacle_act","args":{"action":"press cmd+n"}},{"tool":"tentacle_act","args":{"action":"type \"Hello\""}},{"tool":"answer","args":{"text":"end"}}]'
has   "$work/told" "the refusal is told in words"            "can confirm the cursor is in an ordinary text field"
has   "$work/told" "with the tool's own code to look up"     "(entry_evidence_required)"
has   "$work/told" "and the brain is told not to repeat it"  "do not repeat it"
hasnt "$work/told" "the tool's raw answer is not passed on"  "request_id"
hasnt "$work/out"  "nor shown to the person"                 "request_id"
is    "nothing was typed" title ""

# 10. The same app, asked to show its controls when the tentacles open it: names to click,
#     and a field the tool can confirm.
run "an app asked to show its controls can be read and typed in" vault auto "wake = \"$here/fake_desk.py wake {app}\"" '' '[{"tool":"tentacle_act","args":{"action":"open \"Vault\""}},{"tool":"tentacle_see","args":{"question":"what is here"}},{"tool":"tentacle_act","args":{"action":"click \"New note\""}},{"tool":"tentacle_act","args":{"action":"type \"Hello\" into \"Note title\""}},{"tool":"answer","args":{"text":"end"}}]'
is    "the app was asked once, when it was opened" wakes "1"
has   "$work/told" "its controls have names now"   "New note"
is    "the title was typed" title "Hello"
hasnt "$work/told" "nothing was refused"           "not done"

# 11. An app that takes the request late: the refused step is offered once more, after asking again.
run "a refused step is offered once more after the app is asked again" vault-sleepy auto "wake = \"$here/fake_desk.py wake {app}\"" '' '[{"tool":"tentacle_act","args":{"action":"open \"Vault\""}},{"tool":"tentacle_act","args":{"action":"press cmd+n"}},{"tool":"tentacle_act","args":{"action":"type \"Hello\""}},{"tool":"answer","args":{"text":"end"}}]'
is    "the tool refused once" refusals "1"
is    "the app was asked a second time" wakes "2"
is    "and the text landed on the second offer" title "Hello"
hasnt "$work/told" "the brain is not told of a refusal that was got past the supported way" "not done"

# 12. One chat, two tasks: the app opened in the first is still the tentacles' in the second.
rm -f "$work/state.json" "$work/told" "$work/out"
printf '%s' '{"tasks":[{"when":"first open","steps":[{"tool":"tentacle_act","args":{"action":"open \"Vault\""}},{"tool":"answer","args":{"text":"opened"}}]},{"when":"now type","steps":[{"tool":"tentacle_act","args":{"action":"type \"Hello\" into \"Note title\""}},{"tool":"answer","args":{"text":"typed"}}]}]}' > "$work/script.json"
python3 - "$work/octo.toml" <<'PY'
import re, sys
p = sys.argv[1]; s = open(p).read()
open(p, "w").write(re.sub(r'mode = "[a-z-]+"', 'mode = "auto"', s))
PY
python3 "$here/fake_brain.py" "$port" "$work/script.json" "$work/told" &
brain_pid=$!
i=0
while [ $i -lt 50 ]; do
    python3 -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:$port/v1/models', timeout=1)" >/dev/null 2>&1 && break
    sleep 0.1; i=$((i+1))
done
( cd "$work/proj" && printf 'first open the vault\nnow type the title\n' | FAKE_DESK_STATE="$work/state.json" FAKE_DESK_SCENE=vault "$octo" --config "$work/octo.toml" --plain > "$work/out" 2>&1 ) || true
kill "$brain_pid" 2>/dev/null || true
wait "$brain_pid" 2>/dev/null || true
brain_pid=""
echo "the app stays the tentacles' from one task to the next"
hasnt "$work/out"  "the second task is not told to open an app first" "no app is open for the tentacles yet"
is    "the second task typed in the app the first one opened" title "Hello"
has   "$work/out"  "each task names the model that works"   "asks scripted"

[ "$fail" -eq 0 ] && echo "desk check: passed"
exit "$fail"
