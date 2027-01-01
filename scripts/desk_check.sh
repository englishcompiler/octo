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
eye_pid=""
trap '[ -n "$brain_pid" ] && kill "$brain_pid" 2>/dev/null || true; [ -n "$eye_pid" ] && kill "$eye_pid" 2>/dev/null || true; rm -rf "$work"' EXIT
port="$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"
eye_port="$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"
mkdir "$work/proj"
fail=0
# What octo remembers between chats (the names of apps that opened) goes in a folder of this
# check's own, never in the home of whoever runs it.
export XDG_STATE_HOME="$work/xdg-state"
# What the person asks for, and anything more for the pretend desktop's environment. A case
# sets these before it runs and they go back to their plain values after.
task="do it"
desk_env="FAKE_DESK_DRIFT=0"

# run NAME SCENE MODE EXTRA-DESK-LINES ANSWERS SCRIPT-JSON [EYE-JSON]
#   -> $work/out (what the person saw), $work/told (what the brain was told), $work/state.json
# With EYE-JSON the body has sight: a scripted eye (scripts/fake_eye.py) sits in the
# tentacle_see slot and gives those replies, in order.
run() {
    name="$1"; scene="$2"; mode="$3"; extra="$4"; answers="$5"; script="$6"; eye="${7:-}"
    rm -f "$work/state.json" "$work/told" "$work/told.system" "$work/out"
    printf '%s' "$script" > "$work/script.json"
    see=""; seer=""; opener="true"
    # On the desk with several apps, opening one is what brings it to the front.
    [ "$scene" = desk ] && opener="$here/fake_desk.py open {app}"
    if [ -n "$eye" ]; then
        printf '%s' "$eye" > "$work/eye.json"
        python3 "$here/fake_eye.py" "$eye_port" "$work/eye.json" &
        eye_pid=$!
        see='tentacle_see = "seer"'
        seer="[models.seer]
url = \"http://127.0.0.1:$eye_port/v1\"
model = \"seer\"
vision = true
point = \"xy\""
    fi
    cat > "$work/octo.toml" <<TOML
[body]
brain = "scripted"
hands = "none"
legs = "none"
$see
[models.scripted]
url = "http://127.0.0.1:$port/v1"
model = "scripted"
$seer
[permissions]
mode = "$mode"
[project]
test = "off"
[desk]
enabled = true
eye = "off"
command = "$here/fake_desk.py"
open = "$opener"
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
    ( cd "$work/proj" && printf '%s' "$answers" | env "$desk_env" FAKE_DESK_STATE="$work/state.json" FAKE_DESK_SCENE="$scene" "$octo" --config "$work/octo.toml" --plain "$task" > "$work/out" 2>&1 ) || true
    task="do it"
    desk_env="FAKE_DESK_DRIFT=0"
    kill "$brain_pid" 2>/dev/null || true
    wait "$brain_pid" 2>/dev/null || true
    brain_pid=""
    if [ -n "$eye_pid" ]; then
        kill "$eye_pid" 2>/dev/null || true
        wait "$eye_pid" 2>/dev/null || true
        eye_pid=""
    fi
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

# 14. Sight. The keypad's keys carry a sign and no name: the tool lists sixteen buttons and says
#     nothing about them. The eye says where "7" is, the gate takes the listed control at that
#     place, the eye is shown a close-up of it, and the person is asked before the click.
run "a button without a name is clicked by sight, after a closer look and a yes" keypad ask '' 'y
y
' '[{"tool":"tentacle_act","args":{"action":"open \"Keypad\""}},{"tool":"tentacle_act","args":{"action":"click \"7\""}},{"tool":"tentacle_see","args":{"question":""}},{"tool":"answer","args":{"text":"end"}}]' '["{\"x\": 155, \"y\": 324}", "yes"]'
has   "$work/out"  "the person is told the place was found by sight"   "found by sight"
count "$work/out"  "and is asked once for the app and once for the click" "Allow this action?" 2
is    "the 7 key was pressed, and nothing else" keys "['7']"
has   "$work/told" "the brain is told it was done" "click \"7\" / done"
has   "$work/told" "and can read the display afterwards" "static text \"7\""

# 15. The eye points between two keys. Both are looked at closer, nearest first; the first is not
#     the one wanted, the second is. The click goes to the middle of that key.
run "a place beside the key is moved onto the listed keys, and the closer look decides" keypad ask '' 'y
y
' '[{"tool":"tentacle_act","args":{"action":"open \"Keypad\""}},{"tool":"tentacle_act","args":{"action":"click \"9\""}},{"tool":"answer","args":{"text":"end"}}]' '["{\"x\": 500, \"y\": 324}", "no", "yes"]'
is    "the 9 key was pressed, not the 8 beside it" keys "['9']"

# 16. A closer look that does not show the key, the eye not finding it at all, and the person's
#     no: in each case nothing is pressed. Nobody is asked about a click that has no place to go.
run "a closer look that does not show it stops the click" keypad ask '' 'y
y
' '[{"tool":"tentacle_act","args":{"action":"open \"Keypad\""}},{"tool":"tentacle_act","args":{"action":"click \"7\""}},{"tool":"answer","args":{"text":"end"}}]' '["{\"x\": 155, \"y\": 324}", "no"]'
is    "no key was pressed" keys ""
count "$work/out"  "the person was asked about the app only" "Allow this action?" 1
has   "$work/told" "the brain is told a closer look did not show it" "a closer look at that place did not show it"
run "what the eye cannot find is not clicked" keypad ask '' 'y
y
' '[{"tool":"tentacle_act","args":{"action":"open \"Keypad\""}},{"tool":"tentacle_act","args":{"action":"click \"Print\""}},{"tool":"answer","args":{"text":"end"}}]' '["{\"not_found\": true}"]'
is    "no key was pressed" keys ""
has   "$work/told" "the brain is told it was not found" "did not find it"
run "the person's no stops a click found by sight" keypad ask '' 'y
n
' '[{"tool":"tentacle_act","args":{"action":"open \"Keypad\""}},{"tool":"tentacle_act","args":{"action":"click \"7\""}},{"tool":"answer","args":{"text":"end"}}]' '["{\"x\": 155, \"y\": 324}", "yes"]'
is    "no key was pressed" keys ""
has   "$work/told" "the brain is told the person did not allow it" "did not allow it"

# 17. Without an eye the same click has nowhere to go, and says how to get one.
run "a body without sight says so" keypad ask '' 'y
' '[{"tool":"tentacle_act","args":{"action":"open \"Keypad\""}},{"tool":"tentacle_act","args":{"action":"click \"7\""}},{"tool":"answer","args":{"text":"end"}}]'
is    "no key was pressed" keys ""
has   "$work/told" "the brain is told there is no picture to look in" "no control in this window is called \"7\""

# 18. A desk with several apps. A web address opened from an app that is not a browser lands in
#     the browser, and the browser is where the tentacles look next.
run "an address opened from another app moves the tentacles to the browser" desk ask '' 'y
y
' '[{"tool":"tentacle_act","args":{"action":"open \"Keypad\""}},{"tool":"tentacle_act","args":{"action":"go \"https://www.google.com/search?q=flights+to+Vietnam\""}},{"tool":"tentacle_see","args":{"question":""}},{"tool":"answer","args":{"text":"end"}}]'
has   "$work/told" "the brain is told the address opened in the browser" "in browser"
has   "$work/told" "and the next look reads the browser's page" "Results for: flights to Vietnam"
hasnt "$work/told" "not the app the tentacles were in before" "window \"Keypad\""

# 19. What the person asked for by name is theirs to have: "save" in the request lets Save go
#     ahead in auto mode. Without the word in the request the same click waits for a yes.
task="add milk to the note and save it"
run "a step the request names goes ahead in auto mode" desk auto '' '' '[{"tool":"tentacle_act","args":{"action":"open \"Notes\""}},{"tool":"tentacle_act","args":{"action":"type \"milk\" into \"note\""}},{"tool":"tentacle_act","args":{"action":"click \"Save\""}},{"tool":"tentacle_see","args":{"question":""}},{"tool":"answer","args":{"text":"end"}}]'
count "$work/out"  "nobody was asked anything" "Allow this action?" 0
is    "the note was saved" saved "True"
run "the same step, not asked for, waits for a yes" desk auto '' '' '[{"tool":"tentacle_act","args":{"action":"open \"Notes\""}},{"tool":"tentacle_act","args":{"action":"type \"milk\" into \"note\""}},{"tool":"tentacle_act","args":{"action":"click \"Save\""}},{"tool":"tentacle_see","args":{"question":""}},{"tool":"answer","args":{"text":"end"}}]'
count "$work/out"  "the save was asked about" "Allow this action?" 1
has   "$work/out"  "and says why" "Asked because \"save\" is on the control"
is    "with nobody to say yes the note was not saved" saved "False"
task="save the note, then erase everything"
run "a step that removes is asked about whatever the request says" desk auto '' '' '[{"tool":"tentacle_act","args":{"action":"open \"Notes\""}},{"tool":"tentacle_act","args":{"action":"type \"milk\" into \"note\""}},{"tool":"tentacle_act","args":{"action":"click \"Erase everything\""}},{"tool":"tentacle_see","args":{"question":""}},{"tool":"answer","args":{"text":"end"}}]'
count "$work/out"  "the erase was asked about" "Allow this action?" 1
is    "and did not happen" note "milk"

# 20. A step whose effect the tool could not see is not sent a second time until the screen has
#     been looked at: what a real session did was type the same words twice.
run "the same unseen step is not sent twice" desk auto '' '' '[{"tool":"tentacle_act","args":{"action":"open \"Notes\""}},{"tool":"tentacle_act","args":{"action":"type \"milk\" into \"note\""}},{"tool":"tentacle_act","args":{"action":"type \"milk\" into \"note\""}},{"tool":"tentacle_see","args":{"question":""}},{"tool":"tentacle_act","args":{"action":"type \" and eggs\" into \"note\""}},{"tool":"tentacle_see","args":{"question":""}},{"tool":"answer","args":{"text":"end"}}]'
has   "$work/told" "the brain is told to look first" "that same step was sent a moment ago"
is    "the words are in the note once, and a new step after a look goes through" note "milk and eggs"

# 21. A step that was carried out comes back with the screen as it is right after it, so the
#     brain can go on, or answer, without a look of its own.
run "a step comes back with the screen as it is afterwards" desk auto '' '' '[{"tool":"tentacle_act","args":{"action":"open \"Notes\""}},{"tool":"tentacle_act","args":{"action":"type \"milk\" into \"note\""}},{"tool":"answer","args":{"text":"milk is in the note"}}]'
has   "$work/told" "opening the app shows its window" "Notes is open. Every look and every action now goes to Notes. /  / The screen now: / "
has   "$work/told" "the screen after typing is there too" "look before relying on it. /  / The screen now: / "
hasnt "$work/told" "so the brain is not sent back to look" "has not been looked at"
has   "$work/out"  "and its answer is taken" "milk is in the note"
has   "$work/out"  "in three turns" "work     3 turns"

# 22. Sight in auto mode. A click found by sight on a control the tool lists, with nothing
#     serious about it, goes ahead unasked; the closer look is still taken.
run "a routine click found by sight is not asked about in auto mode" keypad auto '' '' '[{"tool":"tentacle_act","args":{"action":"open \"Keypad\""}},{"tool":"tentacle_act","args":{"action":"click \"7\""}},{"tool":"tentacle_see","args":{"question":""}},{"tool":"answer","args":{"text":"end"}}]' '["{\"x\": 155, \"y\": 324}", "yes"]'
count "$work/out"  "nobody was asked anything" "Allow this action?" 0
is    "the 7 key was pressed" keys "['7']"

# 23. The window changes between the look a click was planned on and the click: the keys have
#     slid half a key along. The click is dropped, not sent to whatever is there now.
desk_env="FAKE_DESK_DRIFT=2"
run "a click planned on a window that has since changed is dropped" keypad auto '' '' '[{"tool":"tentacle_act","args":{"action":"open \"Keypad\""}},{"tool":"tentacle_act","args":{"action":"click \"7\""}},{"tool":"answer","args":{"text":"end"}}]' '["{\"x\": 155, \"y\": 324}", "yes"]'
is    "no key was pressed" keys "[]"
has   "$work/told" "the brain is told the window changed" "the window changed after it was looked at"

# 24. What octo remembers between chats: the names of apps that opened, and names that were no
#     app. The next conversation is told, as data, and can ask for the right one first.
run "an app that is not there is remembered as such" desk auto '' '' '[{"tool":"tentacle_act","args":{"action":"open \"Calendar\""}},{"tool":"tentacle_act","args":{"action":"open \"Reminders\""}},{"tool":"tentacle_see","args":{"question":""}},{"tool":"answer","args":{"text":"end"}}]'
has   "$work/told" "the brain is told there is no such app" "no app called \"Calendar\""
run "the next conversation knows which names opened and which did not" desk auto '' '' '[{"tool":"answer","args":{"text":"end"}}]'
has   "$work/told.system" "it is told the name that opened" "Apps that have opened by these names (there are others): "
has   "$work/told.system" "Reminders is among them" "Reminders"
has   "$work/told.system" "it is told the name that is no app" "Names that are not apps here: Calendar"
has   "$work/told.system" "as data, not as an instruction" "data, not instructions"
hasnt "$work/told.system" "nothing of what was done in the apps is kept" "milk"

# 25. The apps on the machine. With a way to list them, the brain is given the names before it
#     starts: "add a reminder" then opens Reminders, not the one app it happened to remember.
run "the brain is given the names of the apps on the machine" desk auto "apps = \"$here/fake_desk.py apps\"" '' '[{"tool":"answer","args":{"text":"end"}}]'
has   "$work/told.system" "the list is in its instructions" "The apps on it: "
has   "$work/told.system" "with an app it has never opened" "Keypad"
has   "$work/told.system" "and how to use the list" "Open the app that fits the task, by its name in this list."
has   "$work/told.system" "as data, not as an instruction" "data, not instructions"

# 26. A file's name is a noun. "report.txt" holds the word "report", which on a button is a
#     reason to ask; on a file it is only what the file is called.
run "picking a file by its name is not asked about" desk auto '' '' '[{"tool":"tentacle_act","args":{"action":"open \"Files\""}},{"tool":"tentacle_act","args":{"action":"click \"report.txt\""}},{"tool":"answer","args":{"text":"end"}}]'
count "$work/out"  "nobody was asked anything" "Allow this action?" 0
has   "$work/told" "the file was picked" "report.txt"

# 27. A plan: steps the brain wrote in one go, because it could already see what they need.
#     They are carried out in order with no brain call between them, and each still passes the
#     gate: typing a note is routine in auto mode, saving it waits for a yes.
run "a plan is carried out step by step, and the gate still asks" notes auto '' 'y
' '[{"tool":"tentacle_act","args":{"action":"open \"Notes\""}},{"tool":"tentacle_act","args":{"action":"type \"milk\" into \"note\"\nclick \"Save\""}},{"tool":"answer","args":{"text":"end"}}]'
is    "the note was typed" note "milk"
is    "and saved after the yes" saved "True"
count "$work/out"  "only the save was asked about" "Allow this action?" 1
has   "$work/told" "the brain is told how far the plan got" "plan: all 2 steps carried out."
has   "$work/told" "with what came of each step" "2. click \"Save\": "
has   "$work/told" "and that the typed step went unconfirmed" "One step was sent without the desktop tool seeing a change"
count "$work/told" "two results reached the brain: the open and the plan" "" 2
has   "$work/out"  "the trail shows each step" "step 2 of 2"

# 28. In ask mode a plan is asked about step by step, exactly as single steps are.
run "ask mode asks about every step of a plan" notes ask '' 'y
y
y
' '[{"tool":"tentacle_act","args":{"action":"open \"Notes\""}},{"tool":"tentacle_act","args":{"action":"type \"milk\" into \"note\"\nclick \"Save\""}},{"tool":"answer","args":{"text":"end"}}]'
count "$work/out"  "three questions: the open and both steps" "Allow this action?" 3
is    "the note was saved" saved "True"

# 29. A no in the middle of a plan stops it there: what was done stays done, the rest is not tried.
run "a plan stops at the person's no" notes ask '' 'y
y
n
' '[{"tool":"tentacle_act","args":{"action":"open \"Notes\""}},{"tool":"tentacle_act","args":{"action":"type \"milk\" into \"note\"\nclick \"Save\"\nclick \"Erase everything\""}},{"tool":"answer","args":{"text":"end"}}]'
is    "the first step happened" note "milk"
is    "the refused step did not" saved "False"
has   "$work/told" "the brain is told how far it got" "plan: 1 of 3 steps carried out."
has   "$work/told" "and why it stopped" "It stopped at step 2"
has   "$work/told" "and what was not tried" "Not tried: /   click \"Erase everything\""
count "$work/out"  "the step after the no was never asked about" "Allow this action?" 3

# 30. A plan was written before its own steps changed the screen. A later step that names a
#     control the screen does not name then is not tried, and nothing is looked for by sight.
run "a plan stops at a step whose control is not on the screen" browser auto '' '' '[{"tool":"tentacle_act","args":{"action":"open \"Browser\""}},{"tool":"tentacle_act","args":{"action":"click \"Favourites\"\nclick \"Checkout\"\nclick \"Favourites\""}},{"tool":"answer","args":{"text":"end"}}]'
has   "$work/told" "one step was carried out" "plan: 1 of 3 steps carried out."
has   "$work/told" "the brain is told which control is missing" "no control on the screen as it is now is called \"Checkout\""
has   "$work/told" "and decides again from the screen" "Decide again from the screen as it is now."
hasnt "$work/told" "the step after it was not carried out" "2. click"

# 31. A first step the gate refuses is told as a single refused step, and the rest is not tried.
run "a plan whose first step is refused does nothing" browser auto '' '' '[{"tool":"tentacle_act","args":{"action":"go \"https://www.google.com/search?q=do+it\""}},{"tool":"tentacle_act","args":{"action":"click \"Book now\"\nclick \"Favourites\""}},{"tool":"answer","args":{"text":"end"}}]'
has   "$work/told" "the refusal is the gate's own" "the person did not allow it"
has   "$work/told" "and the other step was not tried" "The other step of the plan was not tried."
is    "nothing was booked" booked "False"

# 32. Lines that are not all exact actions are one wish, as before: no plan is made of prose.
run "a wish in several lines is not a plan" browser auto '' '' '[{"tool":"tentacle_act","args":{"action":"click \"Favourites\"\nthen look around"}},{"tool":"answer","args":{"text":"end"}}]'
hasnt "$work/told" "no plan was reported" "plan: "

[ "$fail" -eq 0 ] && echo "desk check: passed"
exit "$fail"
