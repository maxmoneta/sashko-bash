# helpme (installed by sashko-bash). Sourced by common.sh, works in zsh and bash.
#
# helpme          pick a command from a searchable menu (plain list without gum)
# helpme <word>   list the commands that match
# helpme all      list everything
# helpme start    first steps, shown after the install

# Prints "section|command|description" for what is available in this shell, sections together.
_helpme_entries() {
  local idx section cmd desc need f
  set --
  for f in "$HOME/.config/shell/common.sh" "$HOME/.zshrc.local" "$HOME/.bashrc.local"; do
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

_helpme_start() {
  local bold=$'\033[1m' yellow=$'\033[1;33m' cyan=$'\033[36m' dim=$'\033[2m' off=$'\033[0m' n=0 width
  if ! [ -t 1 ]; then bold="" yellow="" cyan="" dim="" off=""; fi
  _helpme_step() { # _helpme_step <program it needs> <what to type> <what happens>
    command -v "$1" >/dev/null 2>&1 || return 0
    n=$((n + 1))
    printf '  %s. %s%-16s%s %s\n' "$n" "$cyan" "$2" "$off" "$3"
  }
  printf '\n%sFirst steps%s\n\n%sTry these now%s\n' "$bold" "$off" "$yellow" "$off"
  _helpme_step gum helpme "a menu of commands: type to search, Enter puts one on your prompt"
  command -v gum >/dev/null 2>&1 || _helpme_step sh helpme "the list of commands; helpme git shows the ones for git"
  _helpme_step fzf "cd, space, Tab" "a list of folders: type to narrow it, Enter to choose"
  _helpme_step fzf Ctrl-R "type part of a command you used before, Enter puts it on your prompt"
  _helpme_step zsh "Right arrow" "accepts the grey text that appears while you type"
  _helpme_step fd proj "pick one of your git projects and go there"
  _helpme_step tldr "tldr tar" "short examples, for any command"
  printf '\n%sEverything in the kit%s\n' "$yellow" "$off"
  width=${COLUMNS:-0}
  [ "$width" -ge 40 ] || width=80
  # One paragraph for each section, wrapped at the window's width.
  _helpme_entries | awk -F'|' -v width="$width" -v cyan="$cyan" -v off="$off" '
    function flush() { if (line != "") print line off; line = "" }
    {
      name = $2
      sub(/ *[<[].*$/, "", name); sub(/ "msg"$/, "", name); gsub(/ \/ /, ", ", name)
      if ($1 != last) { flush(); last = $1; line = sprintf("  %-9s ", $1) cyan; used = 12; first = 1 }
      if (!first && used + length(name) + 2 > width - 1) { flush(); line = sprintf("%12s", "") cyan; used = 12; first = 1 }
      if (!first) { line = line ", "; used += 2 }
      line = line name; used += length(name); first = 0
    }
    END { flush() }'
  printf '  %shelpme docker explains one section, helpme all explains everything%s\n' "$dim" "$off"
  printf '\n%sMake it yours%s\n' "$yellow" "$off"
  printf '  %s%-19s%s %s\n' "$cyan" theme "$off" "fifteen colour themes, with a preview" \
    "$cyan" "~/.zshrc.local" "$off" "your own aliases and settings; updates never touch it" \
    "$cyan" reload "$off" "use your changes right away"
  printf '\n%sSee this again: helpme start%s\n\n' "$dim" "$off"
  unset -f _helpme_step
}

helpme() {
  if [ "${1:-}" = start ]; then _helpme_start; return; fi
  local filter want section cmd desc last="" picked
  local bold="" yellow="" cyan="" dim="" off=""
  filter=$(printf '%s' "${1:-}" | tr '[:upper:]' '[:lower:]')
  if [ -z "$filter" ] && [ -t 0 ] && [ -t 1 ] && command -v gum >/dev/null 2>&1; then
    picked=$(_helpme_entries | while IFS='|' read -r section cmd desc; do
      printf '%-8s %-20s %s\n' "$section" "$cmd" "$desc"
    done | gum filter --height 20 --placeholder "Type to search, Enter to use, Esc twice to close") ||
      { [ $? = 1 ] && printf '\033[A\033[K'; return 0; } # 1: closed without a choice, and gum says so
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
  printf '%sCustom commands on %s%s\n' "$bold" "$(hostname -s 2>/dev/null || hostname)" "$off"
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
