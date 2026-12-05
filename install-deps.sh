#!/usr/bin/env bash
# Installs the commands this config needs at runtime (the status line pipes through jq).
# Runs on Linux, macOS, and Windows (Git Bash). Idempotent: a second run reports only `ok`.
# The setup-claude-code skill (github.com/emepetres/skills) runs it after every sync; running it by hand is fine too.
# Report protocol: one line per dependency, `<status> <item>: <detail>`,
# status in ok | created | failed. Exit 1 on the first `failed`.
set -uo pipefail

# command | winget id | brew | apt | dnf | pacman
DEPS='
jq|jqlang.jq|jq|jq|jq|jq
'

report() { printf '%-8s %s: %s\n' "$1" "$2" "$3"; }
fail() { report failed "$1" "$2"; exit 1; }

case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*) os=windows ;;
  Darwin) os=macos ;;
  *) os=linux ;;
esac

ORIGINAL_PATH="$PATH"
if [ "$os" = windows ] && [ -n "${LOCALAPPDATA:-}" ]; then
  # winget drops portable commands here; look there too, so a package installed earlier counts as installed.
  PATH="$PATH:$(cygpath -u "$LOCALAPPDATA")/Microsoft/WinGet/Links"
fi

# Root without prompting: the caller may be an agent with no terminal to type a password into.
can_root() { [ "$(id -u)" -eq 0 ] || { command -v sudo >/dev/null && sudo -n true 2>/dev/null; }; }
as_root() { if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo -n "$@"; fi; }

# Sets `manager`, `pkg`, `needs_root`, and `manual` (the command a human would type) for this machine.
pick_manager() { # $1 winget id, $2 brew, $3 apt, $4 dnf, $5 pacman
  manager='' needs_root=0
  case "$os" in
    windows) command -v winget >/dev/null && manager=winget pkg="$1" manual="winget install --id $1 --exact" ;;
    macos)   command -v brew   >/dev/null && manager=brew   pkg="$2" manual="brew install $2" ;;
    linux)
      if   command -v brew    >/dev/null; then manager=brew   pkg="$2" manual="brew install $2"
      elif command -v apt-get >/dev/null; then manager=apt    pkg="$3" manual="sudo apt-get update && sudo apt-get install -y $3" needs_root=1
      elif command -v dnf     >/dev/null; then manager=dnf    pkg="$4" manual="sudo dnf install -y $4" needs_root=1
      elif command -v pacman  >/dev/null; then manager=pacman pkg="$5" manual="sudo pacman -S --noconfirm $5" needs_root=1
      fi ;;
  esac
}

run_install() {
  case "$manager" in
    winget) winget install --id "$pkg" --exact --silent --accept-package-agreements --accept-source-agreements ;;
    brew)   brew install "$pkg" ;;
    apt)    as_root apt-get update -qq && as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$pkg" ;;
    dnf)    as_root dnf install -y -q "$pkg" ;;
    pacman) as_root pacman -S --noconfirm --needed "$pkg" ;;
  esac
}

log="$(mktemp)"
trap 'rm -f "$log"' EXIT

while IFS='|' read -r cmd winget_id brew_pkg apt_pkg dnf_pkg pacman_pkg; do
  [ -z "$cmd" ] && continue

  if found="$(command -v "$cmd")"; then
    report ok "$cmd" "$found"
    continue
  fi

  pick_manager "$winget_id" "$brew_pkg" "$apt_pkg" "$dnf_pkg" "$pacman_pkg"
  [ -n "$manager" ] || fail "$cmd" "not found and no supported package manager (winget, brew, apt, dnf, pacman). Install $cmd manually, then rerun."
  if [ "$needs_root" -eq 1 ] && ! can_root; then
    fail "$cmd" "not found; installing needs a sudo password. Run: $manual — then rerun."
  fi

  if ! run_install >"$log" 2>&1; then
    report failed "$cmd" "$manual failed. Last output:"
    tail -n 5 "$log" | sed 's/^/           /'
    exit 1
  fi
  command -v "$cmd" >/dev/null || fail "$cmd" "$manager reported success but $cmd is still not found. Check: $manual"

  if PATH="$ORIGINAL_PATH" command -v "$cmd" >/dev/null; then
    report created "$cmd" "installed with $manager"
  else
    report created "$cmd" "installed with $manager; restart Claude Code (or open a new terminal) to pick it up"
  fi
done <<<"$DEPS"
