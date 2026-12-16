# Shared aliases and functions, identical on every machine (installed by sashko-bash).
# Sourced by ~/.zshrc and, for bash sessions, by ~/.config/shell/bash.sh.
#
# Lines of the form  "# helpme: Section | command | description [| must-exist]"  feed the
# `helpme` command. An entry is shown only when its command (or the optional must-exist
# name) is available in the current shell. Add your own in ~/.zshrc.local the same way.

# Reads a list, lets you pick one line. A single match for <start text> is taken without asking.
_kit_pick() { # _kit_pick <prompt> [start text]
  fzf --height=40% --reverse --select-1 --exit-0 --prompt "$1 > " --query "${2:-}"
}

# An alias with the name of a function below would break that function.
unalias y proj dsh dlog tm genkey genbase64 helpme theme icons 2>/dev/null || true

# --- Files and folders
# helpme: Files | li | long listing with icons
alias li='eza -l --icons=$KIT_EZA_ICONS'
# helpme: Files | lt | tree view, two levels deep
alias lt='eza -l -T --icons=$KIT_EZA_ICONS --level 2'
# helpme: Files | .. / ... | go up one / two folders
alias ..='cd ..'
alias ...='cd ../..'
# helpme: Files | z <name> | jump to a folder you've been in before
# helpme: Files | zi | pick a visited folder from a list
# helpme: Files | bat <file> | show a file with syntax highlighting
# helpme: Files | fd <name> | find files by name
# helpme: Files | rg <text> | search for text inside files
# helpme: Files | ncdu | see what's using disk space
# helpme: Files | y | file manager with previews; quitting takes you to its folder | yazi
y() {
  local tmp cwd
  tmp=$(mktemp) || return 1
  yazi "$@" --cwd-file="$tmp"
  cwd=$(cat "$tmp")
  command rm -f "$tmp"
  if [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then cd "$cwd" || return 1; fi
}
# helpme: Files | mc | two-pane file manager
# helpme: Files | proj [name] | pick one of your git projects and go there | fd
# It looks five folders deep in $KIT_PROJECTS, or in your home folder when that is not set.
proj() {
  local root="${KIT_PROJECTS:-$HOME}" list dir
  list=$(fd --hidden --no-ignore --type d --max-depth 5 --prune --exclude Library --exclude node_modules \
    --base-directory "$root" '^\.git$' 2>/dev/null |
    sed -E 's#/$##; s#(^|/)\.git$##; s#^\./##; s#^$#.#' | grep -vE '(^|/)\.[^/]' | sort)
  [ -n "$list" ] || { echo "proj: no git projects in $root" >&2; return 1; }
  dir=$(printf '%s\n' "$list" | _kit_pick project "${1:-}") && [ -n "$dir" ] || return 1
  cd "$root/$dir" || return 1
}

# fzf lists files with fd (skips .git, respects .gitignore) and previews them with bat.
if command -v fd >/dev/null 2>&1; then
  export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git'
  export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
  export FZF_ALT_C_COMMAND='fd --type d --hidden --exclude .git'
fi
if command -v bat >/dev/null 2>&1; then
  export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=numbers --line-range=:200 {}'"
fi

# --- Keyboard
# helpme: Keys | Tab | searchable list of completions, with a preview | fzf-tab-complete
# helpme: Keys | Ctrl-R | search your command history | fzf
# helpme: Keys | Ctrl-T | fuzzy-pick a file and paste its path | fzf
# helpme: Keys | Alt-C | fuzzy-pick a subfolder and cd into it | fzf
# helpme: Keys | Right arrow | accept the grey suggestion | _zsh_autosuggest_start

# --- Git (from Oh My Zsh; `alias | grep git` lists all of them)
# helpme: Git | gst | git status
# helpme: Git | ga / gaa | add a file / add everything
# helpme: Git | gcmsg "msg" | commit with a message
# helpme: Git | gp / gl | push / pull
# helpme: Git | gsw / gcb | switch branch / create a new branch
# helpme: Git | gd | show unstaged changes (n / N: next / previous file)
# helpme: Git | glog | history as a compact graph
# helpme: Git | lazygit | full-screen git UI

# --- Docker (from Oh My Zsh)
# helpme: Docker | dps / dpsa | running / all containers
# helpme: Docker | dlo <name> | container logs
# helpme: Docker | dxcit <name> sh | open a shell inside a container
# helpme: Docker | dsh [name] | pick a running container and open a shell in it | docker
dsh() {
  local name
  name=$(_kit_container shell "${1:-}") || return 1
  _kit_docker exec -it "$name" sh -c 'command -v bash >/dev/null && exec bash; exec sh'
}
# helpme: Docker | dlog [name] | pick a running container and follow its logs | docker
dlog() {
  local name
  name=$(_kit_container logs "${1:-}") || return 1
  _kit_docker logs -f --tail 100 "$name"
}
# Through sudo only where Docker refuses your user and sudo asks for no password.
_kit_docker() {
  if ! docker version >/dev/null 2>&1 && sudo -n docker version >/dev/null 2>&1; then
    sudo docker "$@"
  else
    docker "$@"
  fi
}
_kit_container() { # _kit_container <prompt> [start text]
  local list name
  list=$(_kit_docker ps --format '{{.Names}}') || return 1
  [ -n "$list" ] || { echo "No running containers." >&2; return 1; }
  name=$(printf '%s\n' "$list" | sort | _kit_pick "$1" "${2:-}") && [ -n "$name" ] || return 1
  printf '%s\n' "$name"
}
# helpme: Docker | dsts | live CPU and memory per container
# helpme: Docker | dcup / dcupd / dcdn | compose up / up in background / down
# helpme: Docker | dclf | follow compose logs
# helpme: Docker | lazydocker | full-screen Docker UI

# --- System
# helpme: System | btop | system monitor: CPU, memory, disks, network
# helpme: System | htop | process list you can sort and kill from
# helpme: System | tmux | sessions that keep running after you disconnect
# helpme: System | tm [name] | open a tmux session, or create it; without a name, pick one | tmux
tm() {
  local name="${1:-}" list
  if [ -z "$name" ]; then
    list=$(tmux list-sessions -F '#S' 2>/dev/null)
    if [ -z "$list" ]; then name=main; else name=$(printf '%s\n' "$list" | _kit_pick tmux) || return 1; fi
  fi
  name=$(printf '%s' "$name" | tr '.:' '__') # tmux does not allow these two in a name
  if [ -n "${TMUX:-}" ]; then
    tmux has-session -t "=$name" 2>/dev/null || tmux new-session -d -s "$name" || return 1
    tmux switch-client -t "=$name"
  else
    tmux -u new-session -A -s "$name" # -u: keep the icons when the terminal does not say it is UTF-8
  fi
}
# helpme: System | sshm | pick an SSH host from a list

# --- Network
# helpme: Network | myip | this machine's public IP
alias myip='curl -s ifconfig.me; echo'
# helpme: Network | listening | open ports and the process behind each
alias listening='sudo lsof -i -P -n | grep LISTEN'

# --- Secrets
# helpme: Secrets | genkey [bytes] | random URL-safe key (default 32 bytes)
genkey() {
  python3 -c "import secrets; print(secrets.token_urlsafe(${1:-32}))"
}
# helpme: Secrets | genbase64 | random 32-byte key, base64-encoded
genbase64() {
  python3 -c "import base64, os; print(base64.urlsafe_b64encode(os.urandom(32)).decode())"
}
# helpme: Secrets | genpass [bytes] | same as genkey
alias genpass='genkey'

# --- Shell
# helpme: Shell | tldr <command> | short examples for a command
# helpme: Shell | reload | reload the shell after editing its config
if [ -n "${ZSH_VERSION:-}" ]; then alias reload='exec zsh'; else alias reload='source ~/.bashrc'; fi
# helpme: Shell | venv | activate ./.venv in the current folder
alias venv='source .venv/bin/activate'
# helpme: Shell | sashko [word] | the menu of all commands; add a word to list the matches
# helpme: Shell | sashko start | a tour of everything in the kit
# helpme: Shell | sashko update | update the kit, and the programs it installed
# helpme: Shell | helpme / help | the same as sashko
alias help='helpme' sashko='helpme'
# helpme: Shell | theme [name] | switch the colours of all tools; without a name, a menu with a preview
# helpme: Shell | icons [on/off] | prompt with or without icons, for fonts that lack them
. "$HOME/.config/shell/helpme.sh"
. "$HOME/.config/shell/theme.sh"
. "$HOME/.config/shell/ai.sh"

# --- Welcome screen
# helpme: Shell | welcome | this machine at a glance: what it is, its resources, updates and problems
# helpme: Shell | welcome on/always/off | show it at SSH logins (the default), in every terminal, or never
# helpme: Shell | welcome role <role> | mark this machine production, staging, development or test
# helpme: Shell | welcome note <text> | a line of your own under the machine's name
welcome() { KIT_COLUMNS=${COLUMNS:-} bash "$HOME/.config/shell/welcome.sh" "$@"; }
# Once per login: not in `ssh host cmd`, not again in tmux, after reload, or in a shell started from this one.
_kit_login() { if [ -n "${ZSH_VERSION:-}" ]; then [[ -o login ]]; else shopt -q login_shell; fi; }
if [ -z "${KIT_WELCOMED:-}" ] && [ -t 1 ] && [ -f "$HOME/.config/shell/welcome.sh" ]; then
  case $(_kit_state welcome on) in
    always) KIT_WELCOMED=1 && export KIT_WELCOMED && welcome --login ;;
    on)
      if [ -n "${SSH_CONNECTION:-}" ] && [ -z "${TMUX:-}" ] && _kit_login; then
        KIT_WELCOMED=1 && export KIT_WELCOMED && welcome --login
      fi ;;
  esac
fi
