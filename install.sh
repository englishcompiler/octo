#!/bin/sh
# dr-octo installer. It puts one program, `octo`, into a folder on your PATH and then runs
# `octo setup`, which looks at this machine, asks one question, and writes a config. Nothing
# else is installed here: `octo setup` asks before it installs a model runtime or downloads a
# model. Skipping it loses nothing: the first `octo` offers the same setup.
#
#   curl -fsSL https://raw.githubusercontent.com/englishcompiler/dr-octo/main/install.sh | sh
#
# Settings, all optional:
#   OCTO_BIN_DIR   where to put octo          (default: ~/.local/bin)
#   OCTO_SRC       build from this checkout   (default: download a release, else clone and build)
#   OCTO_NO_SETUP  set to 1 to skip `octo setup`
set -eu

repo="englishcompiler/dr-octo"
bin_dir="${OCTO_BIN_DIR:-$HOME/.local/bin}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

say() { printf '%s\n' "$*"; }

# A release carries a ready binary only for the systems it was built and tested on.
asset=""
case "$(uname -s)-$(uname -m)" in
  Darwin-arm64) asset="octo-macos-arm64" ;;
esac

got=""
if [ -z "${OCTO_SRC:-}" ] && [ -n "$asset" ]; then
  url="https://github.com/$repo/releases/latest/download/$asset"
  if curl -fsSL "$url" -o "$tmp/$asset" 2>/dev/null && curl -fsSL "$url.sha256" -o "$tmp/$asset.sha256" 2>/dev/null; then
    # The checksum file names the asset, so the check runs next to it.
    if (cd "$tmp" && shasum -a 256 -c "$asset.sha256" >/dev/null 2>&1); then
      mv "$tmp/$asset" "$tmp/octo"
      got="release"
    else
      say "The downloaded binary does not match its checksum. Not installing it."
      exit 1
    fi
  fi
fi

if [ -z "$got" ]; then
  # No ready binary for this system (or no release yet): build from source with Blood.
  if ! command -v blood >/dev/null 2>&1 && [ -x "$HOME/.blood/bin/blood" ]; then PATH="$HOME/.blood/bin:$PATH"; fi
  if ! command -v blood >/dev/null 2>&1; then
    say "There is no ready-made octo for $(uname -s) $(uname -m), and building it needs the Blood toolchain"
    say "(version 0.0.25), which is not installed. Install Blood (https://github.com/anomalyco/blood),"
    say "then run this installer again."
    exit 1
  fi
  src="${OCTO_SRC:-}"
  if [ -z "$src" ]; then
    command -v git >/dev/null 2>&1 || { say "Building from source needs git."; exit 1; }
    say "Getting the source ..."
    git clone --quiet --depth 1 "https://github.com/$repo" "$tmp/src"
    src="$tmp/src"
  fi
  say "Building octo from $src ..."
  (cd "$src" && blood build octo.main.main -o "$tmp/octo" </dev/null >"$tmp/build.log" 2>&1) || { tail -20 "$tmp/build.log"; say "The build failed."; exit 1; }
  got="source"
fi

mkdir -p "$bin_dir"
chmod +x "$tmp/octo"
mv "$tmp/octo" "$bin_dir/octo"
say "Installed $("$bin_dir/octo" --version) to $bin_dir/octo (from $got)."

case ":$PATH:" in
  *":$bin_dir:"*) ;;
  *) say "Note: $bin_dir is not on your PATH. Add it, for example:  export PATH=\"$bin_dir:\$PATH\"" ;;
esac

if [ "${OCTO_NO_SETUP:-}" = "1" ]; then
  say "Next: type  octo  (the first run offers to set the body up)."
  exit 0
fi

# Piped from curl, this script's input is the script itself; setup's questions need the terminal.
if [ -r /dev/tty ]; then
  "$bin_dir/octo" setup </dev/tty || true
else
  say "Next: type  octo  in a terminal (the first run offers to set the body up)."
fi
