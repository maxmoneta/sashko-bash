# Colours and icons (installed by sashko-bash). Sourced by common.sh, works in zsh and bash.
#
# theme [name]     switch the prompt, fzf, bat, delta, btop and Ghostty together; a menu without a name
# icons [on|off]   use the prompt with Nerd Font icons, or the plain one
#
# The choice is kept in ~/.config/shell/state/. A theme is a file in ~/.config/shell/themes/.

SHELL_KIT="${SHELL_KIT:-$HOME/.config/shell}"

_kit_state() { # _kit_state <name> <default>
  if [ -s "$SHELL_KIT/state/$1" ]; then head -n 1 "$SHELL_KIT/state/$1"; else printf '%s\n' "$2"; fi
}

# Loads a theme file. It names the bat and Ghostty themes and has the colours the rest is made from.
_kit_load() { # _kit_load <theme>
  [ -f "$SHELL_KIT/themes/$1.sh" ] || return 1
  KIT_FZF_COLORS=""
  . "$SHELL_KIT/themes/$1.sh"
}
_kit_color() { # _kit_color <name>: its #rrggbb in the loaded theme
  local rest=" $KIT_PALETTE "
  case $rest in *" $1:"*) rest=${rest#*" $1:"}; printf '%s\n' "${rest%% *}" ;; *) return 1 ;; esac
}

# The loaded theme's name in bat. bat got Catppuccin in 0.25, and Ubuntu 24.04 has 0.24:
# an older bat gets the closest one it has, because it warns on every use of a name it doesn't know.
_kit_bat_theme() {
  case $KIT_BAT_THEME in
    Catppuccin*)
      if command -v bat >/dev/null 2>&1 && ! bat --list-themes --color=never 2>/dev/null | grep -F -- "$KIT_BAT_THEME" >/dev/null; then
        case $KIT_BAT_THEME in *Latte) printf 'OneHalfLight\n' ;; *) printf 'OneHalfDark\n' ;; esac
        return
      fi ;;
  esac
  printf '%s\n' "$KIT_BAT_THEME"
}

# Sets the environment of this shell from the saved choice.
_kit_apply() {
  local icons hl
  icons=${KIT_ICONS:-$(_kit_state icons on)} # set KIT_ICONS=off in ~/.zshrc.local for one machine
  [ "${TERM:-}" = linux ] && icons=off       # the text console has no icon font
  _kit_load "$(_kit_state theme gruvbox)" || _kit_load gruvbox || return 1
  BAT_THEME=$(_kit_bat_theme)
  export BAT_THEME # delta reads it too
  if [ -z "$KIT_FZF_COLORS" ]; then
    hl=$(_kit_color hl) || hl=$(_kit_color yellow)
    KIT_FZF_COLORS="fg:-1,bg:-1,hl:$hl,fg+:$(_kit_color fg),bg+:$(_kit_color bg1),hl+:$hl,info:$(_kit_color info)"
    KIT_FZF_COLORS="$KIT_FZF_COLORS,prompt:$(_kit_color orange),pointer:$(_kit_color red),marker:$(_kit_color green)"
    KIT_FZF_COLORS="$KIT_FZF_COLORS,spinner:$(_kit_color red),header:$(_kit_color muted),border:$(_kit_color bg3)"
  fi
  export FZF_DEFAULT_OPTS="--height=60% --layout=reverse --border --color=$KIT_FZF_COLORS"
  if [ "$icons" = off ]; then
    export STARSHIP_CONFIG="$SHELL_KIT/prompt/plain.toml" KIT_EZA_ICONS=never
  else
    export STARSHIP_CONFIG="$SHELL_KIT/prompt/icons.toml" KIT_EZA_ICONS=auto
  fi
}

# Replaces the file's content but keeps the file itself, so links and permissions survive.
_kit_sed() { # _kit_sed <expression> <file>
  local tmp
  tmp=$(mktemp) || return 1
  if sed "$1" "$2" >"$tmp" && [ -s "$tmp" ]; then cat "$tmp" >"$2"; fi
  command rm -f "$tmp"
}

# The themes, the best known first, then any you added.
_kit_themes() {
  local f name known="gruvbox catppuccin tokyonight dracula nord onedark rosepine everforest kanagawa solarized monokai github catppuccin-latte solarized-light github-light"
  printf '%s\n' "$known" | tr ' ' '\n'
  for f in "$SHELL_KIT"/themes/*.sh; do
    name=${f##*/}
    name=${name%.sh}
    case " $known " in *" $name "*) ;; *) printf '%s\n' "$name" ;; esac
  done
}

_kit_part() { # _kit_part <background> <text colour> <text>
  local b f
  b=$(_kit_color "$1") f=$(_kit_color "$2")
  printf '\033[48;2;%d;%d;%d;38;2;%d;%d;%dm %s ' \
    "0x${b:1:2}" "0x${b:3:2}" "0x${b:5:2}" "0x${f:1:2}" "0x${f:3:2}" "0x${f:5:2}" "$3"
}

# A small prompt in the theme's colours.
_kit_swatch() { # _kit_swatch <theme>
  _kit_load "$1" || return 1
  _kit_part orange on "${USER:-you}"
  _kit_part yellow on '~/code'
  _kit_part aqua on main
  _kit_part blue on v22
  _kit_part bg1 fg 12:30
  printf '\033[0m'
}

_kit_theme_rows() { # one line for each theme: its name, a tab, its colours
  local name
  _kit_themes | while read -r name; do
    [ -f "$SHELL_KIT/themes/$name.sh" ] && printf '%-17s\t%s\n' "$name" "$(_kit_swatch "$name")"
  done
  return 0
}

_kit_preview() { # _kit_preview <theme>: what the theme menu shows beside the list
  local name
  _kit_load "$1" || return 1
  printf '\n  '
  head -n 1 "$SHELL_KIT/themes/$1.sh" | sed 's/^# //'
  printf '\n  %s\n\n  ' "$(_kit_swatch "$1")"
  for name in red orange yellow green aqua blue purple; do _kit_part "$name" on "$name"; done
  printf '\033[0m\n\n'
  if command -v bat >/dev/null 2>&1; then
    printf '%s\n' '# Greets everyone in a file' 'def greet(path: str, times: int = 1) -> None:' \
      '    for name in open(path):' '        if name.strip() != "nobody":' \
      '            print(f"Hello, {name}!" * times)' '' 'greet("friends.txt", times=2)' |
      bat --language python --style=plain --color=always --theme="$(_kit_bat_theme)" | sed 's/^/  /'
  fi
}

# btop has few of these themes, and none at all on Linux, so it gets one made from the palette.
_kit_btop() {
  local dir="${XDG_CONFIG_HOME:-$HOME/.config}/btop" key
  command -v btop >/dev/null 2>&1 || [ -f "$dir/btop.conf" ] || return 0
  mkdir -p "$dir/themes"
  {
    printf '# Made by the sashko-bash `theme` command\n'
    printf 'theme[%s]="%s"\n' main_bg "" main_fg "$(_kit_color fg)" title "$(_kit_color fg)" \
      hi_fg "$(_kit_color orange)" selected_bg "$(_kit_color bg3)" selected_fg "$(_kit_color fg)" \
      inactive_fg "$(_kit_color muted)" graph_text "$(_kit_color muted)" meter_bg "$(_kit_color bg1)" \
      proc_misc "$(_kit_color aqua)" div_line "$(_kit_color bg3)"
    for key in cpu_box mem_box net_box proc_box; do printf 'theme[%s]="%s"\n' "$key" "$(_kit_color bg3)"; done
    for key in temp cpu used process; do
      printf 'theme[%s]="%s"\n' "${key}_start" "$(_kit_color green)" "${key}_mid" "$(_kit_color yellow)" "${key}_end" "$(_kit_color red)"
    done
    for key in free cached available download upload; do
      printf 'theme[%s]="%s"\n' "${key}_start" "$(_kit_color blue)" "${key}_mid" "$(_kit_color aqua)" "${key}_end" "$(_kit_color purple)"
    done
  } >"$dir/themes/sashko-bash.theme"
  # btop writes its settings when it quits, so a running btop would undo this.
  if [ -s "$dir/btop.conf" ]; then _kit_sed 's/^color_theme = .*/color_theme = "sashko-bash"/' "$dir/btop.conf"
  else printf 'color_theme = "sashko-bash"\n' >"$dir/btop.conf"; fi
}

theme() {
  local name="${1:-}" current f key rows at
  current=$(_kit_state theme gruvbox)
  if [ -z "$name" ]; then
    rows=$(_kit_theme_rows)
    if [ -t 0 ] && [ -t 1 ] && command -v fzf >/dev/null 2>&1; then
      # The preview goes where the window has room for it.
      f=hidden
      if [ "${COLUMNS:-80}" -ge 100 ]; then f=right,50%,border-left
      elif [ "${LINES:-24}" -ge 36 ]; then f=down,16,border-top; fi
      at=$(_kit_themes | grep -nxF -- "$current" | cut -d: -f1)
      name=$(printf '%s\n' "$rows" | SHELL_KIT="$SHELL_KIT" SHELL="$(command -v bash)" fzf --ansi --delimiter='\t' --nth=1 \
        --height=~100% --prompt 'theme > ' --header "now: $current" --bind "load:pos(${at:-1})" \
        --preview '. "$SHELL_KIT/theme.sh"; _kit_preview $(echo {1})' \
        --preview-window "$f") || return 0
      name=${name%% *}
    else
      [ -t 1 ] || rows=$(_kit_themes) # names only in a file or a pipe
      printf 'Theme: %s\n%s\nSwitch with: theme <name>\n' "$current" "$rows"
      return 0
    fi
  fi
  case $name in
    */* | .*) printf 'theme: not a theme name: %s\n' "$name" >&2; return 1 ;;
  esac
  if [ ! -f "$SHELL_KIT/themes/$name.sh" ]; then
    printf 'theme: no theme called %s. Available: %s\n' "$name" "$(_kit_themes | tr '\n' ' ')" >&2
    return 1
  fi
  mkdir -p "$SHELL_KIT/state"
  printf '%s\n' "$name" >"$SHELL_KIT/state/theme"
  _kit_apply
  f=""
  for key in on fg bg1 bg3 info blue aqua green orange purple red yellow; do
    f="${f}s/^color_$key = .*/color_$key = '$(_kit_color "$key")'/;"
  done
  _kit_sed "$f" "$SHELL_KIT/prompt/icons.toml"
  _kit_sed "$f" "$SHELL_KIT/prompt/plain.toml"
  if [ -f "$SHELL_KIT/ghostty.conf" ]; then
    _kit_sed "s/^theme = .*/theme = $KIT_GHOSTTY_THEME/" "$SHELL_KIT/ghostty.conf"
  fi
  _kit_btop
  printf 'Theme: %s. ' "$name"
  if [ "${TERM_PROGRAM:-}" = ghostty ]; then
    printf 'Press Cmd-Shift-, to recolour Ghostty. '
  else
    printf "Your terminal's own background stays: choose %s in its settings to match. " "$KIT_GHOSTTY_THEME"
  fi
  printf 'Other open shells: type reload.\n'
}

icons() {
  case "${1:-}" in
    on | off)
      mkdir -p "$SHELL_KIT/state"
      printf '%s\n' "$1" >"$SHELL_KIT/state/icons"
      unset KIT_ICONS
      _kit_apply
      ;;
    *)
      printf 'Icons: %s. Use: icons on | icons off\n' "${KIT_ICONS:-$(_kit_state icons on)}"
      # A branch, a folder, a clock and Apple/Ubuntu logos, in octal so that bash 3.2 prints them.
      printf 'These five should be pictures, not boxes:  \357\220\230  \357\204\225  \357\220\272  \363\260\200\265  \363\260\225\210\n'
      ;;
  esac
}

_kit_apply
