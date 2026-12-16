#!/usr/bin/env bash
# Downloads sashko-bash to ~/sashko-bash, or updates the copy that is there, and starts its installer:
#
#   curl -fsSL https://raw.githubusercontent.com/strtp-org/sashko-bash/main/get.sh | bash
#
# The installer explains and asks before it changes anything. Its options go at the end:
#
#   curl -fsSL https://raw.githubusercontent.com/strtp-org/sashko-bash/main/get.sh | bash -s -- --tools
#
# Works on macOS and Linux. Everything is in a function that the last line calls, so a download
# that stops half-way runs nothing.
set -euo pipefail

get() {
  local repo=https://github.com/strtp-org/sashko-bash dir="$HOME/sashko-bash" old
  stop() { printf '%s\n' "$@" >&2; exit 1; }

  # On a Mac without Apple's developer tools, `git` only opens a window that offers them.
  if [ "$(uname)" = Darwin ] && ! xcode-select -p >/dev/null 2>&1; then
    stop "Your Mac needs Apple's command line tools first, for git. Type this, then try again:" \
      "  xcode-select --install"
  fi

  if [ -d "$dir/.git" ]; then
    echo "Updating ~/sashko-bash"
    # The repository moved; a copy from the old address follows it.
    case $(git -C "$dir" remote get-url origin 2>/dev/null) in
      https://github.com/maxmoneta/sashko-bash | https://github.com/maxmoneta/sashko-bash.git) git -C "$dir" remote set-url origin "$repo.git" ;;
    esac
    git -C "$dir" pull -q --ff-only ||
      stop "Could not update ~/sashko-bash, see above. If you changed files there, move the folder away and try again."
  else
    if [ -e "$dir" ]; then
      [ -f "$dir/.downloaded" ] || stop "There is already something else in ~/sashko-bash. Move it away and try again."
    fi
    echo "Downloading sashko-bash to ~/sashko-bash"
    rm -rf "$dir.new"
    if command -v git >/dev/null; then
      git clone -q "$repo.git" "$dir.new"
    else
      # A new Linux may not have git yet; the installer offers to add it.
      mkdir "$dir.new"
      if command -v curl >/dev/null; then curl -fsSL "$repo/archive/refs/heads/main.tar.gz"
      else wget -qO- "$repo/archive/refs/heads/main.tar.gz"; fi | tar -xz --strip-components 1 -C "$dir.new"
      touch "$dir.new/.downloaded"
    fi
    if [ -e "$dir" ]; then
      old="$HOME/.config/shell-backups/sashko-bash-$(date +%Y%m%d-%H%M%S)"
      mkdir -p "${old%/*}"
      mv "$dir" "$old"
    fi
    mv "$dir.new" "$dir"
  fi

  # This script came in through the pipe, so the installer gets its answers from the terminal.
  if [ $# = 0 ] && [ -t 1 ] && (: </dev/tty) 2>/dev/null; then exec "$dir/install.sh" </dev/tty; fi
  exec "$dir/install.sh" "$@" </dev/null
}

get "$@"
