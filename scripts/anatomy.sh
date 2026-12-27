#!/bin/sh
# The anatomy check.
#
# Why this exists: octo's one fixed rule is who may do what.
#   brain   may only speak to its model            (Voice)
#   legs    may only speak and look                (Voice, Eyes, Ledger)
#   hands   may speak, look, and ask the gate      (Voice, Eyes, Grip, Ledger)
#   tentacles may speak and ask the desktop's gate (Voice, Desk, Ledger): no Eyes, no Grip,
#           so they can do nothing to the project; and no other part may reach the desktop
#   reflex  may do nothing but compute
# And one sense belongs to the person alone: the ear (voice input). Only main.blood opens it,
# when the person types /listen, passes --listen, or switches the tentacles on in a chat.
# No model has a tool for it.
#
# How the rule is held: in Blood every function lists the services it uses in a
# `needs { ... }` row, and the compiler refuses a function that uses a service it does
# not list. So a part can only gain an ability if someone
#   1. writes a wider `needs` row in that part,
#   2. builds a service inside the part with `provide`, or
#   3. calls C code (`extern`, which needs FFI switched on for the package).
# This script fails if any of the three appears. It reads the source itself, not the
# compiler's public listing, because that listing leaves out private functions.
#
# Run it from the repository root, after `blood check` passes: sh scripts/anatomy.sh
set -eu

fail=0

# Source with comment lines removed and line breaks flattened, so a row that spans
# lines is still seen as one row.
flat() {
    cat "$@" | grep -v -E '^[[:space:]]*//' | tr '\n' ' '
}

check() {
    dir="$1"       # a folder, such as brain
    allowed="$2"   # an extended regular expression of the services that part may need
    all=$(ls "$dir"/*.blood 2>/dev/null || true)
    own=$(printf '%s\n' "$all" | grep -v '_tests\.blood$' || true)
    if [ -z "$own" ]; then
        echo "anatomy: no source found in $dir/"
        fail=1
        return
    fi

    # 1. Every service named in any needs row, in any file of the part (tests included).
    used=$(flat $all | grep -o -E 'needs[[:space:]]*\{[^}]*\}' | sed -E -e 's/needs[[:space:]]*\{//' -e 's/\}//' | tr ',' '\n' | sed -e 's/^ *//' -e 's/ *$//' | grep -v '^$' | sort -u || true)
    bad=$(printf '%s\n' "$used" | grep -v -E "^($allowed)$" | grep -v '^$' || true)
    if [ -n "$bad" ]; then
        echo "anatomy: $dir/ reaches for something it must not have:"
        printf '%s\n' "$bad" | sed 's/^/    needs /'
        fail=1
    fi

    # 2 and 3. The part's own code may not build services or call C. (Tests may `provide` stand-ins.)
    hits=$(grep -n -E '(^|[^A-Za-z0-9_.])(provide|extern)([^A-Za-z0-9_]|$)' $own | grep -v -E '^[^:]+:[0-9]+:[[:space:]]*//' || true)
    if [ -n "$hits" ]; then
        echo "anatomy: $dir/ builds a service or calls C code itself:"
        printf '%s\n' "$hits" | cut -c1-160 | sed 's/^/    /'
        fail=1
    fi

    if [ -z "$bad" ] && [ -z "$hits" ]; then
        n=$(printf '%s\n' "$used" | grep -c . || true)
        echo "anatomy: $dir/ ok (needs: $(printf '%s' "$used" | tr '\n' ' ' | sed 's/ *$//'))" | sed 's/(needs: )/(needs nothing)/'
    fi
}

check brain  'octo\.body\.Voice'
check legs   'octo\.body\.(Voice|Eyes|Ledger)'
check hands  'octo\.body\.(Voice|Eyes|Grip|Ledger)'
check tentacles 'octo\.body\.(Voice|Desk|Ledger)'
check reflex 'NOTHING'
# What the screen shows is decided by pure functions too: they are tested without a terminal.
check term   'NOTHING'

# The model manager's rules (what fits, which body to propose) are pure: the part that
# touches the machine is supply/live.blood, and no limb may call either file.
if flat supply/supply.blood | grep -q -E 'needs[[:space:]]*\{'; then
    echo "anatomy: supply/supply.blood must stay pure, but it has a needs row"
    fail=1
fi
if grep -n 'octo\.supply\.' brain/*.blood legs/*.blood hands/*.blood reflex/*.blood body/*.blood > /dev/null 2>&1; then
    echo "anatomy: a part of the body calls the model manager (octo.supply)"
    fail=1
fi

# Everything live (processes, the terminal, the desktop tool, the microphone) is in the spine.
# A part of the body reaches it only through the services in its needs row, never by name.
if grep -n 'octo\.spine\.' brain/*.blood legs/*.blood hands/*.blood tentacles/*.blood reflex/*.blood body/*.blood term/*.blood > /dev/null 2>&1; then
    echo "anatomy: a part of the body calls the spine by name (octo.spine.)"
    fail=1
fi
# The ear is opened in one place, by the person's own command: once (ear_hear) or to stay
# open (ear_open).
if grep -l -E 'ear_hear|ear_open' *.blood */*.blood | grep -v -E '^(main\.blood|spine/ear\.blood)$' | grep -q .; then
    echo "anatomy: something other than main.blood opens the ear:"
    grep -l -E 'ear_hear|ear_open' *.blood */*.blood | grep -v -E '^(main\.blood|spine/ear\.blood)$' | sed 's/^/    /'
    fail=1
fi

# FFI is a package-wide switch. It stays off.
if grep -n -i 'ffi' package.blood > /dev/null 2>&1; then
    echo "anatomy: package.blood mentions FFI; C calls would bypass every needs row"
    fail=1
fi

[ "$fail" -eq 0 ] && echo "anatomy: intact"
exit "$fail"
