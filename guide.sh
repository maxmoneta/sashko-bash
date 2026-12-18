# The guided part of install.sh, for people who run it in a terminal. Sourced, not run.
# It asks, explains and shows the plan; install.sh does the work. Works with bash 3.2.
# The look follows `helpme`: yellow headings, commands in cyan.

bold=$'\033[1m' yellow=$'\033[1;33m' cyan=$'\033[36m' dim=$'\033[2m' off=$'\033[0m'

title() { printf '\n%s%s%s\n' "$bold" "$*" "$off"; }
heading() { printf '\n%s%s%s\n' "$yellow" "$*" "$off"; }
row() { printf '  %s%-20s%s %s\n' "$cyan" "$1" "$off" "$2"; }
text() { printf '  %s\n' "$@"; }
hint() { printf '  %s%s%s\n' "$dim" "$*" "$off"; }

drain() { while IFS= read -rsn1 -t 1 _; do :; done; } # forget keys pressed while something ran

guide_stop() {
  printf '\033[?25h\033[?7h\n  Stopped. %s\n\n' "${STOP_NOTE:-Nothing was changed.}"
  exit 130
}

# Asks with the arrow keys; the number of the answer, from 1, is left in $CHOICE. A list longer
# than the window scrolls.
menu() { # menu <answer to start on> <answer>...
  local at=$1 n i key rest show top=1
  shift
  n=$#
  show=$(stty size 2>/dev/null | cut -d' ' -f1)
  show=$((${show:-24} - 3))
  [ "$show" -ge 3 ] || show=3
  [ "$show" -le "$n" ] || show=$n
  printf '\n\033[?25l\033[?7l' # hide the cursor, and cut long lines instead of wrapping them
  while :; do
    [ "$at" -ge "$top" ] || top=$at
    [ "$at" -lt $((top + show)) ] || top=$((at - show + 1))
    i=0
    for rest in "$@"; do
      i=$((i + 1))
      [ "$i" -ge "$top" ] && [ "$i" -lt $((top + show)) ] || continue
      if [ "$i" = "$at" ]; then printf '\033[K  %s>%s %s%s%s\n' "$yellow" "$off" "$bold" "$rest" "$off"
      else printf '\033[K    %s\n' "$rest"; fi
    done
    rest="up and down to move, Enter to choose"
    [ "$show" = "$n" ] || rest="$rest ($at of $n)"
    printf '\033[K  %s%s%s' "$dim" "$rest" "$off"
    IFS= read -rsn1 key || guide_stop
    if [ "$key" = $'\033' ]; then IFS= read -rsn2 -t 1 rest || rest=""; key="esc$rest"; fi
    case $key in
      'esc[A' | escOA | k) at=$((at > 1 ? at - 1 : n)) ;;
      'esc[B' | escOB | j) at=$((at < n ? at + 1 : 1)) ;;
      [1-9]) [ "$key" -le "$n" ] && at=$key ;;
      q | esc) guide_stop ;;
      '') break ;;
    esac
    printf '\r\033[%dA' "$show"
  done
  CHOICE=$at
  # Leave only the answer on the screen.
  printf '\r\033[%dA\033[J  %s>%s %s\n\033[?25h\033[?7h' "$show" "$yellow" "$off" "${!at}"
}

purpose() {
  case $1 in
    starship) echo "draws the prompt" ;;
    fzf) echo "the searchable lists behind Tab, proj and dsh" ;;
    zoxide) echo "z: jump to a folder you've been in" ;;
    eza) echo "li and lt: file lists with icons" ;;
    bat) echo "shows files with colours" ;;
    fd) echo "finds files by name" ;;
    rg) echo "searches the text inside files" ;;
    direnv) echo "settings that load when you enter a folder" ;;
    atuin) echo "Ctrl-R: searches your command history" ;;
    delta) echo "readable git diffs" ;;
    gum) echo "the sashko menu" ;;
    tldr) echo "short examples for any command" ;;
    yazi) echo "y: file manager with previews" ;;
    btop) echo "shows what uses CPU and memory" ;;
    lazygit) echo "full-screen git" ;;
    jq) echo "reads the answers of Ollama for ask and models" ;;
    tmux) echo "tm: sessions that survive a disconnect" ;;
  esac
}

guide_welcome() {
  title "sashko-bash on $(uname -n | cut -d. -f1)"
  if [ -f "$DEST/common.sh" ]; then
    text "" "It is already installed here, so this updates it." "You can also change your answers from last time."
  else
    heading "What you get"
    row "Short commands" "dcupd instead of docker compose up -d"
    row "Basic tools" "files, search, git and Docker, ready to use"
    row "AI for your SSH" "put | ask after a command, here or on a server"
    row "sashko" "the menu of all of it, the one word to remember"
  fi
  heading "What happens now"
  row "1. Questions" "a few short ones, about a minute"
  row "2. Your OK" "you see what will change, then say yes or no"
  row "3. Install" "a few minutes, depending on your connection"
  row "4. A tour" "every command, explained"
  echo
  text "Your files are backed up first, and one command puts them back."
  menu 1 "Start" "Quit"
  [ "$CHOICE" = 1 ] || guide_stop
}

# zsh itself and the programs that fetch the rest come from the system.
guide_system() {
  local tool need="" run="" sudo="sudo "
  for tool in zsh git curl; do command -v "$tool" >/dev/null || need="$need $tool"; done
  command -v unzip >/dev/null || command -v python3 >/dev/null || need="$need unzip"
  [ -n "$need" ] || return 0
  need=$(echo $need | sed 's/ /, /g')
  heading "First, your system needs $need"
  if ! command -v apt-get >/dev/null; then
    text "Install $need the usual way for your system, then run this again."
    [ "$(uname)" = Darwin ] && row "xcode-select --install" "installs git"
    guide_stop
  fi
  [ "$(id -u)" = 0 ] && sudo=""
  run="${sudo}apt-get install -y zsh git curl unzip tmux"
  text "This is the only step for the whole system, so it may ask for your password:" ""
  text "${cyan}${sudo}apt-get update && $run${off}"
  menu 1 "Run it now" "Stop here, I'll do it myself"
  [ "$CHOICE" = 1 ] || guide_stop
  echo
  if ! { ${sudo}apt-get -qq update && DEBIAN_FRONTEND=noninteractive $run -qq >/dev/null; }; then
    STOP_NOTE="Those programs could not be installed; nothing else was changed."
    guide_stop
  fi
  drain
  STOP_NOTE="Only zsh, git, curl, unzip and tmux were installed."
  text "Done: zsh, git, curl, unzip and tmux are here."
}

guide_icons() {
  local start=1
  heading "Icons"
  text "The prompt can show small pictures. Your terminal's font must have them." ""
  # A branch, a folder, a clock and Apple/Ubuntu logos, in octal so that bash 3.2 prints them.
  printf '      \357\220\230   \357\204\225   \357\220\272   \363\260\200\265   \363\260\225\210\n'
  echo
  text "Do you see five pictures?"
  [ "$(cat "$DEST/state/icons" 2>/dev/null)" = off ] && start=2
  menu $start "Yes, five pictures" "No, I see boxes, question marks or gaps"
  if [ "$CHOICE" = 1 ]; then ICONS=on; return; fi
  ICONS=off
  echo
  # Here, at the computer itself, the kit can install the font and often choose it too.
  if [ -z "${SSH_CONNECTION:-}" ] && font_here; then
    text "The kit can install the font they need, the $FONT_NAME."
    menu 1 "Install the font and show the pictures" "No pictures"
    if [ "$CHOICE" = 1 ]; then
      FONT=1 ICONS=on
      if [ -z "$(term_fonts)" ] && ! { [ "$(uname)" = Darwin ] && [ "${TERM_PROGRAM:-}" = ghostty ]; }; then
        echo
        text "After the install, choose \"$FONT_NAME\" in your terminal's settings."
      fi
      return 0
    fi
    echo
  fi
  text "Fine, you get the same prompt without pictures. To have them later:"
  row "1. On your computer" "install the JetBrainsMono Nerd Font from nerdfonts.com"
  row "2. In its terminal" "choose that font in the settings"
  row "3. In this shell" "type: icons on"
  [ -n "${SSH_CONNECTION:-}" ] && hint "The font goes on the computer in front of you, not on this server."
  return 0
}

guide_theme() {
  local name colours names="" current start=1 n=0
  heading "Colours"
  text "The last three are for terminals with a light background." \
    "You can switch at any time by typing ${cyan}theme${off}."
  current=$(cat "$DEST/state/theme" 2>/dev/null || echo gruvbox)
  set --
  while IFS=$'\t' read -r name colours; do
    set -- "$@" "$name$off$colours"
    name=${name%% *} n=$((n + 1))
    names="$names $name"
    [ "$name" = "$current" ] && start=$n
  done < <(SHELL_KIT="$KIT/shell" bash -c '. "$SHELL_KIT/theme.sh"; _kit_theme_rows')
  menu "$start" "$@"
  THEME=$(echo $names | cut -d' ' -f"$CHOICE")
}

guide_programs() {
  local tool list="" count=0
  heading "Programs"
  for tool in $(installable); do list="$list $tool" count=$((count + 1)); done
  if [ "$count" = 0 ]; then
    text "You already have every program the kit can install here."
    return
  fi
  if [ "$(uname)" = Darwin ] && ! command -v brew >/dev/null; then
    text "The kit works best with some small programs, which come from Homebrew." \
      "You don't have Homebrew. Get it at https://brew.sh, then run this again." \
      "Until then the kit works, with fewer features."
    menu 1 "Continue without them" "Stop here"
    [ "$CHOICE" = 1 ] || guide_stop
    return 0
  fi
  text "The kit uses these, and they are not here yet:" ""
  for tool in $list; do row "$tool" "$(purpose "$tool")"; done
  echo
  if [ "$(uname)" = Darwin ]; then
    text "Homebrew installs them. It may also update programs you already have."
  else
    text "They go in ~/.local/bin, for your user only. No password needed."
  fi
  menu 1 "Install all $count" "Skip, the kit works with fewer features"
  [ "$CHOICE" = 1 ] && TOOLS=1
  return 0
}

guide_settings() {
  local lines count rest
  [ -s "$HOME/.zshrc" ] && ! grep -q 'on every machine (installed by' "$HOME/.zshrc" || return 0
  lines=$(own_settings)
  heading "Your current settings"
  text "The kit brings its own ~/.zshrc. The one you have now goes to the backup."
  [ -n "$lines" ] || { text "It has no simple settings of your own to bring along."; return 0; }
  count=$(printf '%s\n' "$lines" | wc -l | tr -d ' ')
  text "These lines in it look like your own:" ""
  # Names only: a value can be a password.
  printf '%s\n' "$lines" | sed -E 's/^(alias|export) +(-[a-z] +)?([^=]+)=.*/\1 \3/; s/^(export PATH|PATH.*|path.*)$/PATH/' |
    cut -c1-70 | sort | uniq | head -n 14 | while IFS= read -r rest; do text "${cyan}${rest}${off}"; done
  [ "$count" -gt 14 ] && hint "and more, $count lines in all"
  echo
  text "They can move to ~/.zshrc.local, your own file, which updates never touch." \
    "Anything longer, such as functions, you can copy from the backup later."
  menu 1 "Bring them along" "Start clean"
  [ "$CHOICE" = 1 ] && CARRY=1
  return 0
}

# Answers "what will change" from the installer's own dry run.
guide_plan() {
  local plan n
  plan=$(DRY=1; install_kit 2>&1) || true
  has() { printf '%s\n' "$plan" | grep -qE -- "$1"; }
  if has '^Nothing to change'; then
    heading "Nothing to change"
    text "Everything is up to date."
    return 1
  fi
  heading "Ready to install"
  has ' ~/\.zshrc$' && if [ -e "$HOME/.zshrc" ]; then row "Replace" "~/.zshrc"; else row "Add" "~/.zshrc"; fi
  has '~/\.zshrc\.local' && row "Add lines" "~/.zshrc.local, the settings you bring along"
  has '~/\.bashrc' && row "Add a line" "~/.bashrc, so bash has the same commands"
  has '~/\.gitconfig' && row "Add a line" "~/.gitconfig, for the diff colours"
  has '~/\.config/(shell|btop)/|~/\.atuin|Application Support|theme:|icons:' &&
    row "Add or update" "the kit's files and your choices in ~/.config/shell"
  has "^  add +$FONT_NAME" && row "Install" "the $FONT_NAME, for the pictures in the prompt"
  has '^  set +the font of' && row "Change" "your terminal's font to it; restore.sh puts the old one back"
  n=$(printf '%s\n' "$plan" | sed -n '/^Tools:/,/^Plugins:/p' | grep -c '^  add ' || true)
  [ "$n" -gt 0 ] && row "Install" "$n programs"
  has '\.oh-my-zsh' && row "Download" "Oh My Zsh and its plugins to ~/.oh-my-zsh"
  has 'zsh history into atuin' && row "Copy" "your command history into Ctrl-R, on this machine only"
  echo
  row "Backup" "~/.config/shell-backups"
  row "To undo" "$(home_path "$KIT")/restore.sh"
  while :; do
    menu 1 "Install" "Show every change" "Cancel"
    case $CHOICE in
      1) return 0 ;;
      2) echo; printf '%s\n' "$plan" | grep -vE '^(Dry run|Not installed)' | sed 's/^/  /' ;;
      3) guide_stop ;;
    esac
  done
}

home_path() { case $1 in "$HOME"/*) printf '~%s\n' "${1#"$HOME"}" ;; *) printf '%s\n' "$1" ;; esac; }

guide_finish() {
  heading "Your new shell is ready"
  if ! command -v zsh >/dev/null; then text "Open a new terminal and type: sashko start"; return; fi
  text "The tour explains every command, a page at a time." "Type ${cyan}sashko start${off} to see it again."
  menu 1 "Show me around" "Open the new shell" "Later, I'll open a new terminal"
  echo
  [ "$CHOICE" = 3 ] && return
  trap - INT
  cleanup
  if [ "$CHOICE" = 1 ]; then zsh -ic 'helpme start' || true; fi
  exec zsh -l
}

guide() {
  trap guide_stop INT
  guide_welcome
  guide_system
  guide_icons
  guide_theme
  guide_programs
  guide_settings
  if guide_plan; then
    trap - INT
    heading "Installing"
    install_kit # not in a condition: that would let it run on after an error
    trap guide_stop INT
    drain
    STOP_NOTE="The kit is installed."
  fi
  guide_finish
}
