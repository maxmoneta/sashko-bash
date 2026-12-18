#!/usr/bin/env bash
# Installs sashko-bash for the current user: config files, zsh plugins, the settings of the
# programs it uses and, when asked, the programs.
#
#   ./install.sh             explains and asks first; without a terminal it is the same as --yes
#   ./install.sh --yes       back up, then install, without questions
#   ./install.sh --tools     the same, and install missing programs, and the icon font (as --font)
#   ./install.sh --font      the same as --yes, and the icon font, on a computer with a screen
#   ./install.sh --dry-run   show what would change; can be combined with --tools and --font
#   ./restore.sh             put the files back as they were before the last install
#
# Programs go in ~/.local/bin on Linux, and come from Homebrew on macOS.
# Works with bash 3.2 (macOS) and later. Only the guide can use sudo, and it asks first.
set -euo pipefail

KIT=$(cd "$(dirname "$0")" && pwd)
DRY=""
TOOLS=""
FONT=""
THEME=""   # a theme name, on or off, and 1: the answers from the guide
ICONS=""
CARRY=""
GUIDE=""
[ $# = 0 ] && [ -t 0 ] && [ -t 1 ] && GUIDE=1
for arg in "$@"; do
  case $arg in
    --dry-run) DRY=1 ;;
    --tools) TOOLS=1 FONT=1 ;;
    --font) FONT=1 ;;
    --yes) ;;
    *) sed -n '2,16p' "$0"; exit 2 ;;
  esac
done

CONFIG="$HOME/.config"
DEST="$CONFIG/shell"
STAMP=$(date +%Y%m%d-%H%M%S)
BACKUP="$CONFIG/shell-backups/$STAMP"
CHANGED=0
FAILED=""
PLANNED=""
PATH="$HOME/.local/bin:$PATH" # as in the shells the kit sets up

say() { printf '%s\n' "$@"; }
# In a dry run, a program that would be installed counts as present.
have() { command -v "$1" >/dev/null || case " $PLANNED " in *" $1 "*) ;; *) return 1 ;; esac; }

# A minimal Linux can lack cmp.
command -v cmp >/dev/null || cmp() { [ "$(cat "$2" 2>/dev/null && echo x)" = "$(cat "$3" 2>/dev/null && echo x)" ]; }

# Copies what is there now to the backup, or notes that there was nothing.
backup() { # backup <path under $HOME>
  mkdir -p "$BACKUP/files"
  if grep -qxF -e "had $1" -e "new $1" "$BACKUP/manifest" 2>/dev/null; then return; fi
  if [ -e "$HOME/$1" ]; then
    mkdir -p "$BACKUP/files/$(dirname "$1")"
    cp -pR "$HOME/$1" "$BACKUP/files/$1"
    printf 'had %s\n' "$1" >>"$BACKUP/manifest"
  else
    printf 'new %s\n' "$1" >>"$BACKUP/manifest"
  fi
}

put() { # put <file in the kit> <path under $HOME>
  if cmp -s "$KIT/$1" "$HOME/$2"; then return; fi
  CHANGED=$((CHANGED + 1))
  if [ -e "$HOME/$2" ]; then say "  update  ~/$2"; else say "  add     ~/$2"; fi
  [ -n "$DRY" ] && return
  backup "$2"
  mkdir -p "$(dirname "$HOME/$2")"
  cat "$KIT/$1" >"$HOME/$2" # keeps the file's permissions, and its target if it is a link
}

add_line() { # add_line <line> <path under $HOME>
  if grep -qF -- "$1" "$HOME/$2" 2>/dev/null; then return; fi
  CHANGED=$((CHANGED + 1))
  say "  add a line to ~/$2"
  [ -n "$DRY" ] && return
  backup "$2"
  mkdir -p "$(dirname "$HOME/$2")"
  printf '\n%s\n' "$1" >>"$HOME/$2"
}

# Simple lines of the user's own in ~/.zshrc: aliases, exports, PATH, and loading other tools.
# What the kit sets up itself is left out, and completions, which would load too early.
own_settings() {
  local line
  grep -E '^(alias |export |PATH=|path\+?=\(|eval "\$\(|(source|\.|\\\.) |\[\[? -[a-z] .*&& *(source|\\?\.) )' "$HOME/.zshrc" 2>/dev/null |
    grep -vE 'ZSH|oh-my-zsh|p10k|powerlevel|starship|zoxide|atuin|direnv|fzf|zsh-(auto|syntax|comp)|complet|/_|zshrc' |
    grep -vE '^alias (-. )?(y|proj|dsh|dlog|tm|theme|icons|help|helpme|sashko|genkey|genbase64|ask|models|agents)=' |
    while IFS= read -r line; do
      # Part of a longer command does not parse on its own.
      if printf '%s\n' "$line" | zsh -fn 2>/dev/null && [ "${line%\\}" = "$line" ]; then printf '%s\n' "$line"; fi
    done
}

carry_over() {
  local line new=""
  while IFS= read -r line; do
    grep -qxF -- "$line" "$HOME/.zshrc.local" 2>/dev/null || new="$new$line
"
  done <<<"$(own_settings)"
  [ -n "${new%
}" ] || return 0
  CHANGED=$((CHANGED + 1))
  say "  add     ~/.zshrc.local: $(printf '%s' "$new" | wc -l | tr -d ' ') lines from your ~/.zshrc"
  [ -n "$DRY" ] && return
  backup .zshrc.local
  [ -e "$HOME/.zshrc.local" ] || (umask 077; : >"$HOME/.zshrc.local")
  printf '\n# From your earlier ~/.zshrc\n%s' "$new" >>"$HOME/.zshrc.local"
}

choose() { # choose <theme or icons> <value>: saves an answer the way `theme` and `icons` do
  local f
  [ -n "$2" ] || return 0
  f=$(cat "$DEST/state/$1" 2>/dev/null) || case $1 in theme) f=gruvbox ;; icons) f=on ;; esac
  [ "$f" = "$2" ] && return
  CHANGED=$((CHANGED + 1))
  say "  $1: $2"
  [ -n "$DRY" ] && return
  backup .config/shell/state
  # The theme is also written into these.
  for f in prompt/icons.toml prompt/plain.toml ghostty.conf; do
    if [ -f "$DEST/$f" ]; then backup ".config/shell/$f"; fi
  done
  mkdir -p "$DEST/state"
  printf '%s\n' "$2" >"$DEST/state/$1"
}

# Programs the kit uses, by command, and the ones --tools can add on this machine.
PROGRAMS="starship fzf zoxide eza bat fd rg direnv atuin delta gum tldr yazi btop lazygit tmux jq"
installable() {
  local tool
  for tool in $PROGRAMS; do
    if [ "$(uname)" = Linux ]; then
      grep -qE "^$tool +$(uname -m) " "$KIT/tools.txt" || continue
      # An fzf too old for the kit gets a newer one beside it.
      [ "$tool" = fzf ] && command -v fzf >/dev/null && ! fzf --zsh >/dev/null 2>&1 && { echo fzf; continue; }
    fi
    command -v "$tool" >/dev/null || echo "$tool"
  done
}

brew_tools() {
  local tool formulas=""
  if ! command -v brew >/dev/null; then say "  skipped: Homebrew is not installed, see https://brew.sh"; FAILED=" brew"; return; fi
  for tool in $(installable); do
    say "  add     $tool"
    CHANGED=$((CHANGED + 1))
    PLANNED="$PLANNED $tool"
    case $tool in
      rg) tool=ripgrep ;;
      delta) tool=git-delta ;;
      tldr) tool=tealdeer ;;
    esac
    formulas="$formulas $tool"
  done
  [ -n "$formulas" ] && [ -z "$DRY" ] || return 0
  brew install $formulas || say "  Homebrew reported a problem, see above"
  hash -r
  for tool in $PLANNED; do command -v "$tool" >/dev/null || FAILED="$FAILED $tool"; done
  PLANNED=""
}

# Programs from tools.txt. One that is already installed is left alone, unless the kit put it
# there and now pins another release, or it is an fzf too old for the kit's colours and keys.
unpack() { # unpack <file> <folder> <name for a file that is the program itself>
  case $1 in
    *.tar.gz) tar -xzf "$1" -C "$2" 2>/dev/null ;;
    *.zip)
      if command -v unzip >/dev/null; then unzip -q "$1" -d "$2"
      elif command -v python3 >/dev/null; then python3 -I -m zipfile -e "$1" "$2"
      else say "          needs unzip or python3"; return 1; fi ;;
    *) mv "$1" "$2/$3" ;;
  esac
}

install_tool() { # install_tool <name> <sha256> <url>
  local name=$1 sha=$2 url=$3 tmp="$WORK/$1" file bin extra
  if command -v "$name" >/dev/null; then
    if grep -qxF "$name $sha" "$DEST/state/tools" 2>/dev/null; then return; fi
    if ! grep -q "^$name " "$DEST/state/tools" 2>/dev/null; then
      [ "$name" = fzf ] && ! fzf --zsh >/dev/null 2>&1 || return 0
    fi
  fi
  if [ -n "$GUIDE" ]; then say "  add     $name"; else say "  add     $name  (${url#https://github.com/})"; fi
  CHANGED=$((CHANGED + 1))
  if [ -n "$DRY" ]; then PLANNED="$PLANNED $name"; return; fi
  mkdir -p "$tmp/out"
  file="$tmp/${url##*/}"
  if ! curl -fsSL --proto '=https' --retry 2 -o "$file" "$url"; then
    say "          could not download it"; FAILED="$FAILED $name"; return
  fi
  if ! printf '%s  %s\n' "$sha" "$file" | sha256sum -c --status; then
    say "          wrong checksum, not installed"; FAILED="$FAILED $name"; return
  fi
  if ! unpack "$file" "$tmp/out" "$name"; then
    say "          could not unpack it"; FAILED="$FAILED $name"; return
  fi
  for extra in "$name" $([ "$name" = yazi ] && echo ya); do
    bin=$(find "$tmp/out" -type f -name "$extra" | head -n 1)
    [ -n "$bin" ] && chmod 755 "$bin"
    if [ -z "$bin" ] || ! "$bin" --version >/dev/null 2>&1; then
      say "          $extra does not run on this machine, not installed"; FAILED="$FAILED $name"; return
    fi
    backup ".local/bin/$extra"
    mkdir -p "$HOME/.local/bin"
    # A new file moved into place, so a running copy of the old one is not disturbed.
    cp "$bin" "$HOME/.local/bin/.$extra.new"
    mv -f "$HOME/.local/bin/.$extra.new" "$HOME/.local/bin/$extra"
  done
  backup .config/shell/state
  mkdir -p "$DEST/state"
  { grep -v "^$name " "$DEST/state/tools" 2>/dev/null || true; echo "$name $sha"; } >"$WORK/tools"
  cat "$WORK/tools" >"$DEST/state/tools"
}

# The icon font goes on a computer with a screen, where the terminal window is: a Mac, or a Linux
# with a desktop. Servers get none: over SSH, the font of the computer in front of you counts.
FONT_NAME="JetBrainsMono Nerd Font"
font_here() {
  local f
  [ "$(uname)" = Darwin ] && return 0
  command -v fc-list >/dev/null || return 1
  for f in /usr/share/xsessions/*.desktop /usr/share/wayland-sessions/*.desktop; do
    [ -e "$f" ] && return 0
  done
  return 1
}

has_font() { # in a dry run, a font that would be installed counts as present
  case " $PLANNED " in *" font "*) return 0 ;; esac
  # grep reads to the end: with -q it would stop early, and with pipefail the list's broken pipe
  # would count as no font.
  if [ "$(uname)" = Darwin ]; then
    ls "$HOME/Library/Fonts" /Library/Fonts 2>/dev/null | grep -iE '^JetBrainsMono(NL)?NerdFont' >/dev/null
  else
    fc-list : family 2>/dev/null | grep -F "$FONT_NAME" >/dev/null
  fi
}

# On Linux, from tools.txt into ~/.local/share/fonts, for this user only.
font_download() {
  local dir=.local/share/fonts/JetBrainsMonoNerdFont tmp sha url
  read -r _ _ sha url <<<"$(grep -E '^font ' "$KIT/tools.txt")"
  if ! command -v curl >/dev/null || ! command -v xz >/dev/null; then
    say "          needs curl and xz"; FAILED="$FAILED font"; return
  fi
  [ -n "$WORK" ] || WORK=$(mktemp -d)
  tmp="$WORK/font"
  mkdir -p "$tmp/out"
  if ! curl -fsSL --proto '=https' --retry 2 -o "$tmp/font.tar.xz" "$url"; then
    say "          could not download it"; FAILED="$FAILED font"; return
  fi
  if ! printf '%s  %s\n' "$sha" "$tmp/font.tar.xz" | sha256sum -c --status; then
    say "          wrong checksum, not installed"; FAILED="$FAILED font"; return
  fi
  if ! tar -xJf "$tmp/font.tar.xz" -C "$tmp/out" 2>/dev/null; then
    say "          could not unpack it"; FAILED="$FAILED font"; return
  fi
  backup "$dir"
  rm -rf "${HOME:?}/$dir"
  mkdir -p "$HOME/$dir"
  find "$tmp/out" -type f -name '*.ttf' -exec cp {} "$HOME/$dir/" \;
  fc-cache -f "$HOME/$dir" >/dev/null 2>&1 || true
  has_font || { say "          installed, but the system does not see it"; FAILED="$FAILED font"; }
}

# GNOME Terminal and Ptyxis, Ubuntu's terminals, keep their font in dconf, so the kit can choose
# the icon font there. Only a font without icons is replaced; restore.sh puts the old one back.
term_dconf() { DBUS_SESSION_BUS_ADDRESS=${DBUS_SESSION_BUS_ADDRESS:-unix:path=/run/user/$(id -u)/bus} "$@"; }
term_fonts() { # lines of: <terminal> <font key> <use-system-font key>
  local id
  [ "$(uname)" = Linux ] && command -v dconf >/dev/null || return 0
  [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ] || [ -S "/run/user/$(id -u)/bus" ] || return 0
  if command -v gnome-terminal >/dev/null; then
    id=$(term_dconf dconf read /org/gnome/terminal/legacy/profiles:/default 2>/dev/null | tr -d "'")
    # Until a profile is changed in the settings, GNOME Terminal uses its built-in one.
    [ -n "$id" ] || id=b1dcc9dd-5262-4d8d-a863-c897e6d979b9
    echo "GNOME-Terminal /org/gnome/terminal/legacy/profiles:/:$id/font /org/gnome/terminal/legacy/profiles:/:$id/use-system-font"
  fi
  if command -v ptyxis >/dev/null; then
    echo "Ptyxis /org/gnome/Ptyxis/font-name /org/gnome/Ptyxis/use-system-font"
  fi
}

backup_dconf() { # backup_dconf <key> <value now, empty when not set>
  mkdir -p "$BACKUP"
  grep -q "^dconf $1\( \|$\)" "$BACKUP/manifest" 2>/dev/null && return
  printf 'dconf %s %s\n' "$1" "$2" >>"$BACKUP/manifest"
}

terminal_font() {
  local app key syskey old oldsys font size
  while read -r app key syskey; do
    [ -n "$app" ] || continue
    old=$(term_dconf dconf read "$key" 2>/dev/null || true)
    oldsys=$(term_dconf dconf read "$syskey" 2>/dev/null || true)
    if [ "$oldsys" = false ] && [ -n "$old" ]; then
      font=$old
    else # the system's monospace font, which both use until told otherwise
      font=$(term_dconf gsettings get org.gnome.desktop.interface monospace-font-name 2>/dev/null || echo "'Monospace 11'")
    fi
    case $font in *"Nerd Font"*) continue ;; esac
    size=$(printf '%s\n' "$font" | tr -d "'" | awk '{print $NF}')
    case $size in "" | *[!0-9.]*) size=11 ;; esac
    say "  set     the font of ${app/-/ } to $FONT_NAME Mono $size (was $(printf '%s' "$font" | tr -d "'"))"
    CHANGED=$((CHANGED + 1))
    [ -n "$DRY" ] && continue
    backup_dconf "$key" "$old"
    backup_dconf "$syskey" "$oldsys"
    if ! { term_dconf dconf write "$key" "'$FONT_NAME Mono $size'" && term_dconf dconf write "$syskey" false; }; then
      say "          could not change it; choose $FONT_NAME Mono in its settings"
    fi
  done <<<"$(term_fonts)"
}

install_font() {
  if ! has_font; then
    say "  add     $FONT_NAME"
    CHANGED=$((CHANGED + 1))
    if [ -n "$DRY" ]; then
      PLANNED="$PLANNED font"
    elif [ "$(uname)" = Darwin ]; then
      if ! command -v brew >/dev/null; then
        say "          needs Homebrew, see https://brew.sh"; FAILED="$FAILED font"
      else
        brew install --cask font-jetbrains-mono-nerd-font || say "  Homebrew reported a problem, see above"
        has_font || FAILED="$FAILED font"
      fi
    else
      font_download
    fi
  fi
  has_font && terminal_font
  return 0
}

install_kit() {
  if [ -n "$FONT" ] && font_here; then
    say "Font:"
    install_font
  fi

  if [ -n "$TOOLS" ]; then
    say "Tools:"
    if [ "$(uname)" = Darwin ]; then
      brew_tools
    elif ! command -v curl >/dev/null; then
      say "  skipped: curl is not installed"; FAILED=" curl"
    else
      WORK=$(mktemp -d)
      while read -r name machine sha url; do
        case $name in "" | "#"*) continue ;; esac
        [ "$machine" = "$(uname -m)" ] && install_tool "$name" "$sha" "$url" </dev/null
      done <"$KIT/tools.txt"
      if [ -z "$DRY" ] && command -v tldr >/dev/null && ! tldr tar >/dev/null 2>&1; then
        tldr --update >/dev/null 2>&1 || say "  tldr has no pages yet; run: tldr --update"
      fi
    fi
  fi

  # Downloads come before the files: without a connection your current setup stays as it is.
  say "Plugins:"
  OMZ="$HOME/.oh-my-zsh"
  fetch() { # fetch <folder> <repository> <commit>
    say "  add     ${1#"$HOME"/}"
    CHANGED=$((CHANGED + 1))
    [ -n "$DRY" ] && return
    backup "${1#"$HOME"/}"
    # Put in place only when complete, so a lost connection leaves nothing half-done.
    rm -rf "$1.new"
    git init -q "$1.new"
    git -C "$1.new" remote add origin "$2"
    git -C "$1.new" fetch -q --depth 1 origin "$3"
    git -C "$1.new" -c advice.detachedHead=false checkout -q FETCH_HEAD
    mv "$1.new" "$1"
  }
  if ! command -v git >/dev/null; then
    say "  skipped: git is not installed"
  else
    # Oh My Zsh updates itself, so its own checkout is left alone when it is already there.
    [ -d "$OMZ" ] || fetch "$OMZ" https://github.com/ohmyzsh/ohmyzsh 8e3f188f0163b652e8c899bc47aae5ba66cfce45
    while read -r name repo commit; do
      case $name in "" | "#"*) continue ;; esac
      [ -d "$OMZ/custom/plugins/$name" ] || fetch "$OMZ/custom/plugins/$name" "$repo" "$commit"
    done <"$KIT/plugins.txt"
  fi

  say "Files:"
  [ -n "$CARRY" ] && carry_over
  choose theme "$THEME"
  choose icons "$ICONS"
  put zsh/zshrc .zshrc
  for f in common.sh bash.sh helpme.sh theme.sh ai.sh welcome.sh; do put "shell/$f" ".config/shell/$f"; done
  for f in "$KIT"/shell/themes/*.sh; do put "shell/themes/${f##*/}" ".config/shell/themes/${f##*/}"; done

  # The prompt and Ghostty files carry the chosen theme, so compare them without that line.
  themed() { # themed <file in the kit> <path under $HOME>
    if [ -f "$HOME/$2" ] &&
      cmp -s <(grep -vE '^(color_[a-z0-9]+|theme) = ' "$KIT/$1") <(grep -vE '^(color_[a-z0-9]+|theme) = ' "$HOME/$2"); then
      return
    fi
    put "$1" "$2"
  }
  themed prompt/icons.toml .config/shell/prompt/icons.toml
  themed prompt/plain.toml .config/shell/prompt/plain.toml

  # On Linux the welcome screen replaces the system's login message, which ~/.hushlogin hides.
  # Not when the welcome screen is off, or when an earlier ~/.hushlogin of the kit's was removed.
  if [ "$(uname)" = Linux ] && [ ! -e "$HOME/.hushlogin" ] &&
    [ "$(cat "$DEST/state/welcome" 2>/dev/null)" != off ] && [ ! -s "$DEST/state/hushlogin" ]; then
    CHANGED=$((CHANGED + 1))
    say "  add     ~/.hushlogin (the welcome screen replaces the system's login message)"
    if [ -z "$DRY" ]; then
      backup .hushlogin
      backup .config/shell/state
      : >"$HOME/.hushlogin"
      mkdir -p "$DEST/state"
      printf 'made\n' >"$DEST/state/hushlogin"
    fi
  fi

  grep -qF '. ~/.config/shell/bash.sh' "$HOME/.bashrc" 2>/dev/null ||
    add_line '[ -f ~/.config/shell/bash.sh ] && . ~/.config/shell/bash.sh   # sashko-bash' .bashrc

  # atuin reads ~/.atuin/config.toml, or ~/.config/atuin/config.toml when only that one exists.
  # It writes a default file by itself; only such an untouched default is replaced.
  if have atuin; then
    if [ -f "$HOME/.atuin/config.toml" ]; then
      # $(...) drops the trailing newline, the only difference between the two.
      if [ "$(atuin default-config 2>/dev/null)" = "$(cat "$HOME/.atuin/config.toml")" ]; then
        put config/atuin.toml .atuin/config.toml
      fi
    elif [ ! -f "$CONFIG/atuin/config.toml" ]; then
      put config/atuin.toml .atuin/config.toml
    fi
  fi
  # Ctrl-R moves from zsh's history to atuin's, so start atuin's with the commands already there.
  if have atuin && [ -s "$HOME/.zsh_history" ] &&
    entries=$(command -v atuin >/dev/null || exit 0; ATUIN_SESSION=00000000000000000000000000000000 atuin history list --cmd-only 2>/dev/null) &&
    [ -z "$entries" ]; then
    CHANGED=$((CHANGED + 1))
    say "  copy your zsh history into atuin, on this machine only"
    if [ -z "$DRY" ]; then
      HISTFILE="$HOME/.zsh_history" atuin import zsh >/dev/null 2>&1 || say "  not copied; try: atuin import zsh"
    fi
  fi

  # git: one include at the top of ~/.gitconfig, so the user's own settings below it win.
  if have git && have delta; then
    put config/gitconfig .config/shell/gitconfig
    if ! git config --file "$HOME/.gitconfig" --get-all include.path 2>/dev/null | grep -qxF '~/.config/shell/gitconfig'; then
      CHANGED=$((CHANGED + 1))
      say "  add a line to ~/.gitconfig"
      if [ -z "$DRY" ]; then
        backup .gitconfig
        old=""
        [ -f "$HOME/.gitconfig" ] && old=$(cat "$HOME/.gitconfig")
        printf '[include]\n\tpath = ~/.config/shell/gitconfig\n%s\n' "$old" >"$HOME/.gitconfig"
      fi
    fi
  fi

  # Ghostty (macOS): its config includes ours. Ghostty reads an included file last, so the kit's
  # theme and font win over ones set in the main file.
  if [ "$(uname)" = Darwin ]; then
    ghostty="Library/Application Support/com.mitchellh.ghostty/config"
    if [ -f "$HOME/$ghostty" ]; then
      themed config/ghostty.conf .config/shell/ghostty.conf
      add_line "config-file = ?$DEST/ghostty.conf" "$ghostty"
    fi
  fi

  if [ -z "$DRY" ] && [ "$CHANGED" -gt 0 ]; then
    # Put the saved theme into the files that were just written, and into btop's settings.
    if command -v btop >/dev/null || [ -f "$CONFIG/btop/btop.conf" ]; then
      backup .config/btop/btop.conf
      backup .config/btop/themes/sashko-bash.theme
    fi
    backup .config/shell/state
    KIT_QUIET=$(bash -c '. "$HOME/.config/shell/theme.sh"; theme "$(_kit_state theme gruvbox)"' 2>&1) ||
      say "Theme not applied: $KIT_QUIET"
  fi

  # Where the kit came from, and which commit of it is installed: for `sashko update`, and for the
  # welcome screen, which says when there is a newer one.
  if [ -z "$DRY" ]; then
    mkdir -p "$DEST/state"
    printf '%s\n' "$KIT" >"$DEST/state/source"
    if [ -d "$KIT/.git" ] && commit=$(git -C "$KIT" rev-parse HEAD 2>/dev/null); then
      printf '%s\n' "$commit" >"$DEST/state/commit"
    else
      rm -f "$DEST/state/commit"
    fi
  fi

  missing=""
  for tool in zsh $PROGRAMS; do
    have "$tool" || missing="$missing $tool"
  done
  [ -n "$missing" ] && say "Not installed (the kit works without them):$missing"
  [ -n "$FAILED" ] && say "Could not install:$FAILED. Run this again to retry."

  if [ "$CHANGED" = 0 ]; then
    say "Nothing to change."
  elif [ -n "$DRY" ]; then
    say "Dry run: nothing was changed."
  else
    say "Done. Backup: $BACKUP"
    [ -n "$GUIDE" ] || say "Open a new terminal, or type: exec zsh. Then: sashko start"
  fi
  FINISHED=1
}

cleanup() { # runs at every exit, also when a command failed half-way
  [ -n "$WORK" ] && rm -rf "$WORK"
  if [ -z "$FINISHED" ] && [ -d "$BACKUP" ]; then
    say "" "The install did not finish. Run it again, or undo it with $KIT/restore.sh"
  fi
}
WORK=""
FINISHED=""
trap cleanup EXIT

if [ -n "$GUIDE" ]; then
  . "$KIT/guide.sh"
  guide
else
  install_kit
fi
[ -z "$FAILED" ]
