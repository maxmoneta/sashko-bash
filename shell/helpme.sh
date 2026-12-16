# helpme (installed by sashko-bash). Sourced by common.sh, works in zsh and bash.
#
# helpme          pick a command from a searchable menu (plain list without fzf or gum)
# helpme <word>   list the commands that match
# helpme all      list everything
# helpme start    a tour: what you get, what to try, and every command explained

# Prints "section|command|description" for what is available in this shell, sections together.
_helpme_entries() {
  local idx section cmd desc need f
  set --
  for f in "$HOME/.config/shell/common.sh" "$HOME/.config/shell/ai.sh" "$HOME/.zshrc.local" "$HOME/.bashrc.local"; do
    [ -f "$f" ] && set -- "$@" "$f"
  done
  # Number each section by first appearance so entries from ~/.zshrc.local join their section.
  awk '
    /^[[:space:]]*# helpme:/ {
      sub(/^[[:space:]]*# helpme:[[:space:]]*/, "")
      n = split($0, f, "|")
      for (i = 1; i <= 4; i++) { if (i > n) f[i] = ""; gsub(/^[[:space:]]+|[[:space:]]+$/, "", f[i]) }
      if (!(f[1] in order)) order[f[1]] = ++sections
      printf "%d|%s|%s|%s|%s\n", order[f[1]], f[1], f[2], f[3], f[4]
    }' "$@" | sort -s -t'|' -k1,1n |
  while IFS='|' read -r idx section cmd desc need; do
    [ -n "$need" ] || need=${cmd%% *}
    # A key or plugin entry names a zsh line-editor widget instead of a command.
    if ! type "$need" >/dev/null 2>&1; then
      [ -n "${ZSH_VERSION:-}" ] || continue
      eval '(( $+widgets[$need] ))' || continue
    fi
    printf '%s|%s|%s\n' "$section" "$cmd" "$desc"
  done
}

# In the Sashko app (it sends LC_TERMINAL=Sashko over SSH) a command on the screen is a link:
# clicking it types the command into the same tab and presses Return. Each link carries the key
# Sashko gave this host (LC_SASHKO_LINKS), so links in other output do nothing. A command that still needs a
# name or a choice ("dlo <name>", "icons on/off") is typed without Return (enter=no); on the
# tour's own screen the link also says which key closes the tour first (leave=q).
# Callers print into $(...), so whether the output is a terminal is decided where it starts:
# _kit_nolinks=1 there when it is not.
_kit_links() {
  [ "${LC_TERMINAL:-}" = Sashko ] && [ -z "${_kit_nolinks:-}" ] &&
    case ${LC_SASHKO_LINKS:-} in "" | *[!0-9a-f]*) ;; *) echo "$LC_SASHKO_LINKS" ;; esac
}
_kit_link_awk='BEGIN { for (i = 32; i < 127; i++) ord[sprintf("%c", i)] = i }
  function enc(s,   i, c, o) {
    o = ""
    for (i = 1; i <= length(s); i++) { c = substr(s, i, 1); o = o (c ~ /[A-Za-z0-9._~\/-]/ ? c : sprintf("%%%02X", ord[c])) }
    return o
  }
  # runlink <command as listed> <text to show> <key that closes this screen, or "">
  function runlink(cmd, text, leave,   c, w, n, i, out, enter, params) {
    if (!links) return text
    c = cmd; sub(/ \/ .*/, "", c)
    n = split(c, w, " ")
    if (!n || w[1] ~ /^[~\/]/) return text
    out = w[1]; enter = 1
    for (i = 2; i <= n; i++) { if (w[i] ~ /^[<\["]/ || w[i] ~ /\//) { enter = 0; break }; out = out " " w[i] }
    params = "key=" links (leave != "" ? ":leave=" leave : "") (enter ? "" : ":enter=no")
    return sprintf("\033]8;%s;x-sashko-run:%s\033\\%s\033]8;;\033\\", params, enc(out), text)
  }'
_kit_link() { # _kit_link <command> [<text>]: the text, a link that runs the command in Sashko
  awk -v links="$(_kit_links)" -v cmd="$1" -v text="${2:-$1}" -v leave="${_helpme_leave:-}" \
    "$_kit_link_awk"' BEGIN { printf "%s", runlink(cmd, text, leave) }'
}

# The tour. Each page is printed by _helpme_page; in a terminal you turn the pages with the keys,
# and in a pipe they follow each other.
_helpme_row() { printf '  %s%-20s%s %s\n' "$cyan" "$1" "$off" "$2"; }
_helpme_run() { # like _helpme_row, for a command the person can click in Sashko
  local pad=$((20 - ${#1}))
  [ "$pad" -gt 0 ] || pad=0
  printf '  %s%s%s%*s %s\n' "$cyan" "$(_kit_link "$1")" "$off" "$pad" "" "$2"
}
_helpme_try() { # _helpme_try <program it needs> <what to type> <what happens>
  command -v "$1" >/dev/null 2>&1 && "${4:-_helpme_row}" "$2" "$3"
  return 0
}
_helpme_first() {
  printf '%sWhat you get%s\n' "$yellow" "$off"
  _helpme_row "Short commands" "for long ones: glog, dlog, dcupd, listening"
  _helpme_row "Basic tools" "files, search, git and Docker, ready to use"
  _helpme_row "AI for your SSH" "put | ask after a command, here or on a server"
  _helpme_run "sashko" "the menu of all of it, the one word to remember"
  printf '\n%sTry these first%s\n' "$yellow" "$off"
  if _helpme_menu_ready; then _helpme_run sashko "a menu of commands; Enter puts one on your prompt"
  else _helpme_run "sashko git" "the commands for git"; fi
  _helpme_try jq "df -h | ask full?" "AI reads the output; the first time you choose which AI" _helpme_run
  _helpme_run "ask --use claude" "answers from your Claude account, also on a server"
  _helpme_try fzf "cd, space, Tab" "a list of folders"
  _helpme_try fzf Ctrl-R "type part of a command you used before"
  _helpme_try zsh "Right arrow" "accepts the grey text that appears while you type"
  _helpme_try fd proj "pick one of your git projects and go there" _helpme_run
  _helpme_try tldr "tldr tar" "short examples, for any command" _helpme_run
}
_helpme_last() {
  printf '%sMake it yours%s\n' "$yellow" "$off"
  _helpme_run theme "pick your colours, with a preview"
  _helpme_run "icons off" "if you see boxes instead of small pictures in the prompt"
  _helpme_row "~/.zshrc.local" "your own aliases and settings; updates never touch it"
  _helpme_run reload "use your changes right away"
  printf '\n%sFind things again%s\n' "$yellow" "$off"
  _helpme_run sashko "the menu: type to search"
  _helpme_run "sashko docker" "only the commands that match a word"
  _helpme_run "sashko all" "every command in one list"
  _helpme_run "sashko start" "this tour"
}
# An explanation that is too long for the window goes on under itself.
_helpme_wrap='function wrap(text, width,   i, n, word, line, out, count) {
    n = split(text, word, " "); out = ""; line = word[1]; count = 1
    for (i = 2; i <= n; i++) {
      if (length(line) + 1 + length(word[i]) > width) { out = out line "\n" sprintf("%23s", ""); line = word[i]; count++ }
      else line = line " " word[i]
    }
    wrapped = out line
    return count
  }'
# Prints the sections that are numbered <from> to <to>, with every command explained.
_helpme_sections() { # _helpme_sections <from> <to> <columns>; reads the entries
  awk -F'|' -v from="$1" -v to="$2" -v width="$(($3 - 24))" -v yellow="$yellow" -v cyan="$cyan" -v off="$off" \
    -v links="$(_kit_links)" -v leave="${_helpme_leave:-}" "$_helpme_wrap$_kit_link_awk"'
    $1 != last { last = $1; n++; if (n > from && n <= to) print ""; if (n >= from && n <= to) print yellow $1 off }
    n >= from && n <= to {
      wrap($3, width); pad = 20 - length($2); if (pad < 0) pad = 0
      printf "  %s%s%s%" pad "s %s\n", cyan, ($1 == "Keys" ? $2 : runlink($2, $2, leave)), off, "", wrapped
    }'
}
# Puts as many sections on a page as the window has room for: one "from to" line for each page.
_helpme_layout() { # _helpme_layout <rows> <columns>; reads the entries
  awk -F'|' -v rows="$1" -v width="$(($2 - 24))" "$_helpme_wrap"'
    $1 != last { last = $1; size[++n] = 2 }
    { size[n] += wrap($3, width) }
    END {
      from = 1
      for (i = 1; i <= n; i++) {
        if (i > from && used + size[i] > rows) { print from, i - 1; from = i; used = 0 }
        used += size[i]
      }
      if (n) print from, n
    }'
}
_helpme_page() { # _helpme_page <number> <pages> <entries> <layout> <columns>
  if [ "$1" = 1 ]; then _helpme_first
  elif [ "$1" = "$2" ]; then _helpme_last
  else
    set -- $(printf '%s\n' "$4" | sed -n "$(($1 - 1))p" | sed 's/ /\
/') "$3" "$5"
    printf '%s\n' "$3" | _helpme_sections "$1" "$2" "$4"
  fi
}
_helpme_key() { # leaves the key in $key; arrows arrive as three characters
  local rest=""
  if [ -n "${ZSH_VERSION:-}" ]; then
    read -rsk1 key || return 1
    [ "$key" = $'\033' ] && read -rsk2 -t 0.2 rest
  else
    IFS= read -rsn1 key || return 1
    [ "$key" = $'\033' ] && read -rsn2 -t 1 rest
  fi
  case $key in $'\n' | $'\r') key="" ;; $'\033') key="esc$rest" ;; esac
  return 0
}
_helpme_start() {
  local bold=$'\033[1m' yellow=$'\033[1;33m' cyan=$'\033[36m' dim=$'\033[2m' off=$'\033[0m'
  local entries layout pages at=1 rows columns key _kit_nolinks=""
  entries=$(_helpme_entries)
  if ! [ -t 0 ] || ! [ -t 1 ]; then
    [ -t 1 ] || bold="" yellow="" cyan="" dim="" off="" _kit_nolinks=1
    _helpme_first
    printf '\n%sEvery command%s\n\n' "$bold" "$off"
    printf '%s\n' "$entries" | _helpme_sections 1 99 "$([ "${COLUMNS:-0}" -ge 60 ] && echo "$COLUMNS" || echo 100)"
    echo
    _helpme_last
    return 0
  fi
  # On a screen of its own, so that what was in the window comes back. In a subshell, so that
  # Ctrl-C closes the tour and nothing else.
  (
    _helpme_leave=q # a command clicked in Sashko closes the tour first
    trap 'printf "\033[?25h\033[?1049l"' EXIT
    trap 'exit 0' INT TERM
    trap : WINCH
    printf '\033[?1049h\033[?25l'
    while :; do
      rows=$(stty size 2>/dev/null)
      columns=${rows#* } rows=${rows% *}
      [ "${rows:-0}" -gt 0 ] || rows=24
      [ "${columns:-0}" -gt 0 ] || columns=80
      layout=$(printf '%s\n' "$entries" | _helpme_layout $((rows - 4)) "$columns")
      pages=$(($(printf '%s\n' "$layout" | grep -c .) + 2))
      [ "$at" -le "$pages" ] || at=$pages
      printf '\033[H\033[2J%sWelcome to your shell%s  %s%d of %d%s\n\n' "$bold" "$off" "$dim" "$at" "$pages" "$off"
      _helpme_page "$at" "$pages" "$entries" "$layout" "$columns"
      if [ "$at" = "$pages" ]; then key="Enter closes"; else key="Enter for the next page"; fi
      printf '\n%s%s, b goes back, q closes%s' "$dim" "$key" "$off"
      _helpme_key || exit 0
      case $key in
        "" | " " | n | j | l | 'esc[C' | 'esc[B' | 'escOC' | 'escOB' | 'esc[6~') [ "$at" -lt "$pages" ] || exit 0; at=$((at + 1)) ;;
        b | p | k | h | 'esc[D' | 'esc[A' | 'escOD' | 'escOA') [ "$at" = 1 ] || at=$((at - 1)) ;;
        q | Q | esc) exit 0 ;;
      esac
    done
  )
  printf '%sThe tour again: sashko start. Everything in one list: sashko all%s\n' "$dim" "$off"
}

# Updates the kit from the copy it was installed from, and the programs it installed. A Homebrew
# install updates with brew, and one without a git copy downloads the kit again.
_kit_update() {
  local src
  src=$(_kit_state source "$HOME/sashko-bash")
  set -- --yes # zsh would not split a variable into words
  [ -s "$HOME/.config/shell/state/tools" ] && set -- "$@" --tools
  case $src in
    */Cellar/*)
      brew upgrade sashko-bash && sashko-bash --yes
      return ;;
  esac
  if [ -d "$src/.git" ]; then
    printf 'Updating %s\n' "$src"
    git -C "$src" pull -q --ff-only || {
      printf 'sashko update: %s has changes of its own, so git could not bring it up to date.\n' "$src" >&2
      return 1
    }
    bash "$src/install.sh" "$@" || return
  else
    curl -fsSL https://raw.githubusercontent.com/strtp-org/sashko-bash/main/get.sh | bash -s -- "$@" || return
  fi
  rm -f "${XDG_CACHE_HOME:-$HOME/.cache}/sashko-bash/kit" # the welcome screen checks again
}

# The menu: fzf, where the left and right arrows turn a page, else gum, which only scrolls.
_helpme_menu_ready() { command -v fzf >/dev/null 2>&1 || command -v gum >/dev/null 2>&1; }
_helpme_menu() {
  if command -v fzf >/dev/null 2>&1; then
    fzf --height 22 --reverse --no-multi --prompt '> ' \
      --header 'Type to search, Enter to use, left and right turn the page, Esc closes' \
      --bind 'left:page-up,right:page-down'
  else
    gum filter --height 20 --placeholder "Type to search, Enter to use, Esc twice to close" ||
      { [ $? = 1 ] && printf '\033[A\033[K' >&2; return 1; } # 1: closed without a choice, and gum says so
  fi
}

helpme() {
  if [ "${1:-}" = start ]; then _helpme_start; return; fi
  if [ "${1:-}" = update ]; then _kit_update; return; fi
  local filter want section cmd desc last="" picked
  local bold="" yellow="" cyan="" dim="" off=""
  filter=$(printf '%s' "${1:-}" | tr '[:upper:]' '[:lower:]')
  if [ -z "$filter" ] && [ -t 0 ] && [ -t 1 ] && _helpme_menu_ready; then
    picked=$(_helpme_entries | while IFS='|' read -r section cmd desc; do
      printf '%-8s %-20s %s\n' "$section" "$cmd" "$desc"
    done | _helpme_menu) || return 0
    [ -n "$picked" ] || return 0
    section=${picked%% *}
    # Find the entry again: the command itself may contain several spaces.
    cmd=$(_helpme_entries | while IFS='|' read -r section cmd desc; do
      [ "$(printf '%-8s %-20s %s' "$section" "$cmd" "$desc")" = "$picked" ] && printf '%s\n' "$cmd"
    done | head -n 1)
    # Keys are pressed, not typed. Otherwise keep the first form, without its <placeholders>.
    if [ "$section" = Keys ]; then printf '%s\n' "$picked"; return 0; fi
    cmd=${cmd%% / *}
    cmd=$(printf '%s' "$cmd" | sed -E 's/ *[<[].*$//; s/ "msg"$//')
    if [ -n "${ZSH_VERSION:-}" ]; then print -z -- "$cmd "; else printf '%s\n' "$cmd"; fi
    return 0
  fi
  [ "$filter" = all ] && filter=""
  if [ -t 1 ]; then
    bold=$'\033[1m' yellow=$'\033[1;33m' cyan=$'\033[36m' dim=$'\033[2m' off=$'\033[0m'
  fi
  printf '%sCustom commands on %s%s\n' "$bold" "$(uname -n | cut -d. -f1)" "$off"
  _helpme_entries | while IFS='|' read -r section cmd desc; do
    if [ -n "$filter" ]; then
      want=$(printf '%s %s %s' "$section" "$cmd" "$desc" | tr '[:upper:]' '[:lower:]')
      case $want in *"$filter"*) ;; *) continue ;; esac
    fi
    if [ "$section" != "$last" ]; then
      printf '\n%s%s%s\n' "$yellow" "$section" "$off"
      last=$section
    fi
    printf '  %s%-20s%s %s\n' "$cyan" "$cmd" "$off" "$desc"
  done
  printf '\n%sAdd your own: put "# helpme: Section | command | description" above an alias in ~/.zshrc.local%s\n' "$dim" "$off"
}
