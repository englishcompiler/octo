#!/bin/sh
# Draw the pictures in docs/media from their sources here. Each .py writes a page of HTML and
# SVG; a headless Chrome turns the page into a PNG. Needs python3 and Google Chrome.
#   sh docs/media/src/render.sh
set -eu
cd "$(dirname "$0")"
chrome="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"; rm -f ./*.html' EXIT
shot() {  # shot NAME WIDTH HEIGHT SCALE
    "$chrome" --headless=new --disable-gpu --hide-scrollbars --no-first-run --user-data-dir="$tmp" \
        --force-device-scale-factor="$4" --window-size="$2,$3" --screenshot="$(pwd)/../$1.png" "file://$(pwd)/$1.html" > /dev/null 2>&1
    echo "  $1.png"
}
for page in anatomy task memory setup hero; do python3 "$page.py" > /dev/null; done
shot hero 1600 700 1
shot anatomy 1600 1290 1
shot task 1600 1300 1
shot memory 1600 930 1
shot setup 1600 1010 1
