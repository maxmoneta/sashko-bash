# Commands for AI (installed by sashko-bash). Sourced by common.sh, works in zsh and bash.
#
# ask <question>   one question, one answer: from an Ollama model, or from Claude Code, Codex or
#                  Gemini with the account they are signed in to. The kit itself keeps no keys.
# models           the models in Ollama: chat, download, free memory, delete
# agents           pick an installed coding agent and open it in this folder
#
# On a server, the Ollama of your own computer can answer: ssh -R 11434:localhost:11434 <server>
# It can also run on another machine: put  export OLLAMA_HOST=http://<machine>:11434
# in ~/.zshrc.local.

unalias ask models agents 2>/dev/null || true

# helpme: AI | ask <question> | answer a question; piped text goes along with it
# helpme: AI | ask | type the question on a line of its own, where ' and " are safe | _kit_ask
# helpme: AI | ask --use | choose who answers: an Ollama model, Claude, Codex or Gemini | _kit_ask
# helpme: AI | models | Ollama models: chat, download, free memory, delete
# helpme: AI | agents [name] | pick an installed coding agent and open it in this folder
# helpme: AI | ollama run <model> | chat with a local model
# helpme: AI | ollama ps | models in memory now
# helpme: AI | claude | Claude Code, a coding agent
# helpme: AI | claude -c | continue your last Claude Code conversation in this folder
# helpme: AI | codex | Codex, OpenAI's coding agent
# helpme: AI | codex resume | continue an earlier Codex conversation
# helpme: AI | gemini | Gemini CLI, Google's coding agent
# helpme: AI | opencode | OpenCode, a coding agent for many models
# helpme: AI | aider | Aider, pair programming that commits to git

# --- Ollama, over its web address, so that its own command is not needed
_kit_ollama_url() {
  local url="${OLLAMA_HOST:-127.0.0.1:11434}"
  case $url in http://* | https://*) ;; *) url="http://$url" ;; esac
  url=${url%/}
  case $url in https://* | http://*:*) ;; *) url="$url:11434" ;; esac
  printf '%s\n' "$url" | sed 's#//0\.0\.0\.0#//127.0.0.1#' # 0.0.0.0 is where it listens
}
_kit_ollama() { # _kit_ollama <path> [curl options]
  local what="$1" # not "path": in zsh that is the list of program folders
  shift
  curl -sS --connect-timeout 3 "$@" "$(_kit_ollama_url)/api/$what"
}
_kit_ollama_up() { command -v jq >/dev/null 2>&1 && _kit_ollama version -m 4 >/dev/null 2>&1; }
_kit_ollama_help() {
  if ! command -v jq >/dev/null 2>&1; then echo "This needs jq: install it with brew or apt." >&2; return; fi
  printf 'No Ollama answers at %s.\n' "$(_kit_ollama_url)" >&2
  if [ -n "${SSH_CONNECTION:-}" ]; then _kit_ssh_hint
  elif command -v ollama >/dev/null 2>&1; then printf 'Start it with: ollama serve\n' >&2
  else printf 'Get it at https://ollama.com, or use one on another machine: set OLLAMA_HOST in ~/.zshrc.local.\n' >&2; fi
}
# On a server, the Ollama of your own computer can answer through the SSH connection.
_kit_ssh_hint() {
  printf 'To use the Ollama on your own computer, connect from there with: ssh -R 11434:localhost:11434 <this server>\n' >&2
}
# One line for each model: name, size, tab-separated.
_kit_ollama_models() {
  _kit_ollama tags | jq -r '.models // [] | sort_by(.name)[] | "\(.name)\t\(
    if .remote_host then "runs in the cloud" elif .size >= 1e9 then "\(.size / 1e8 | round / 10) GB" else "\(.size / 1e6 | round) MB" end)"'
}
_kit_is_local() { # _kit_is_local <model>: does the text stay on this machine?
  case $1 in *cloud) return 1 ;; esac
  case $(_kit_ollama_url) in *//127.0.0.1:* | *//localhost:*) return 0 ;; *) return 1 ;; esac
}

# --- ask
# Who can answer here: the name that --use takes, and an explanation, tab-separated.
_kit_ask_services() {
  local name size where
  if _kit_ollama_up; then
    where="on $(_kit_ollama_url | sed 's#.*//##')"
    _kit_is_local "" && where="on this machine"
    _kit_ollama_models | grep -viE '^[^	]*embed' | while IFS=$'\t' read -r name size; do
      case $size in *cloud*) printf '%s\tOllama, %s\n' "$name" "$size" ;; *) printf '%s\tOllama %s, %s\n' "$name" "$where" "$size" ;; esac
    done
  fi
  command -v claude >/dev/null 2>&1 && printf 'claude\tAnthropic, through Claude Code\n'
  command -v codex >/dev/null 2>&1 && printf 'codex\tOpenAI, through Codex\n'
  command -v gemini >/dev/null 2>&1 && printf 'gemini\tGoogle, through Gemini CLI\n'
  return 0
}

_kit_ask_use() { # _kit_ask_use [name]: saves who answers
  local list name="${1:-}"
  list=$(_kit_ask_services)
  if [ -z "$list" ]; then
    echo "Nobody to ask yet. Install Ollama (https://ollama.com), Claude Code, Codex or Gemini CLI." >&2
    [ -z "${SSH_CONNECTION:-}" ] || _kit_ssh_hint
    return 1
  fi
  if [ -z "$name" ]; then
    if [ -t 2 ] && [ -r /dev/tty ] && command -v fzf >/dev/null 2>&1; then
      name=$(printf '%s\n' "$list" | awk -F'\t' '{ printf "%-24s %s\n", $1, $2 }' |
        fzf --height='~40%' --reverse --prompt 'who answers > ') || return 1
      name=${name%% *}
    else
      printf 'Choose who answers with: ask --use <name>\n%s\n' "$list" >&2
      return 1
    fi
  fi
  if ! printf '%s\n' "$list" | cut -f1 | grep -qxF -- "$name"; then
    printf 'ask: no %s here. There is:\n%s\n' "$name" "$list" >&2
    return 1
  fi
  mkdir -p "$HOME/.config/shell/state"
  printf '%s\n' "$name" >"$HOME/.config/shell/state/ask"
  printf 'ask: %s answers from now on. Change it with: ask --use\n' "$name" >&2
}

# Masks what looks like a password or a key. It cannot know every kind.
_kit_hide_secrets() {
  perl -0777 -pe '
    s/-----BEGIN [A-Z ]*PRIVATE KEY-----.*?(-----END [A-Z ]*PRIVATE KEY-----|\z)/[hidden]/sg;
    s/\b(sk-|gh[pousr]_|github_pat_|glpat-|xox[a-z]-|AKIA|AIza|hf_|npm_)[A-Za-z0-9_\-]{8,}/[hidden]/g;
    s/\beyJ[A-Za-z0-9_\-]+\.[A-Za-z0-9_\-]+\.[A-Za-z0-9_\-]*/[hidden]/g;
    s#(://[^/\s:@]*:)[^/\s@]+@#$1\[hidden]@#g;
    s/\b((?:bearer|basic)\s+)[A-Za-z0-9._~+\/=\-]{8,}/$1\[hidden]/gi;
    s/([A-Za-z0-9_\-]*(?:passw(?:or)?d|passphrase|secret|token(?!s)|api[_\-]?key|private[_\-]?key|credential)[A-Za-z0-9_\-]*["\x27]?\s*[:=]\s*)(?!\[hidden|(?:bearer|basic)\s)("[^"\n]*"|\x27[^\x27\n]*\x27|[^\s,;"\x27]+)/$1\[hidden]/gi;
  '
}

_kit_ask() {
  local question input="" who about prompt out limit=100000 hidden dim="" off=""
  case ${1:-} in
    --use) shift; _kit_ask_use "$@"; return ;;
    -h | --help) helpme ask; return ;;
  esac
  question="$*"
  [ -t 0 ] || input=$(cat)
  if [ -z "$question" ] && [ -z "$input" ]; then
    [ -t 0 ] || return 1
    printf 'Question: '
    IFS= read -r question
    [ -n "$question" ] || return 1
  fi
  who=${KIT_ASK:-$(cat "$HOME/.config/shell/state/ask" 2>/dev/null)}
  if [ -z "$who" ]; then
    _kit_ask_use && who=$(cat "$HOME/.config/shell/state/ask") || return 1
  fi
  if [ "$(uname)" = Darwin ]; then about="macOS $(sw_vers -productVersion 2>/dev/null), where sed, date and find are the BSD versions"
  else about=$(. /etc/os-release 2>/dev/null; printf '%s' "${PRETTY_NAME:-Linux}"); fi
  about="You answer one question in a terminal. Be brief and use plain text, not Markdown. The person uses $about."

  case $who in
    claude | codex | gemini) ;;
    *)
      _kit_ollama_up || { _kit_ollama_help; echo "Or choose someone else with: ask --use" >&2; return 1; }
      limit=20000 ;; # what fits in the context below
  esac
  if [ ${#input} -gt $limit ]; then
    printf 'ask: the text is long, so only its last %s characters go along.\n' $limit >&2
    input=$(printf '%s' "$input" | tail -c $limit)
  fi
  prompt=$question
  [ -z "$input" ] || prompt="${question:-Explain this.}

The text it is about:
$input"
  case $who in claude | codex | gemini) hidden=1 ;; *) _kit_is_local "$who" || hidden=1 ;; esac
  if [ -n "${hidden:-}" ]; then
    out=$(printf '%s' "$prompt" | _kit_hide_secrets) && [ -n "$out" ] || { echo "ask: could not check the text for passwords, so nothing was sent." >&2; return 1; }
    [ "$out" = "$prompt" ] || echo "ask: hid what looks like a password or key." >&2
    prompt=$out
  fi

  if [ -t 2 ]; then dim=$'\033[2m' off=$'\033[0m'; fi
  printf '%s%s:%s\n' "$dim" "$who" "$off" >&2
  case $who in
    claude | codex | gemini) _kit_ask_tool "$who" "$about" "$prompt" ;;
    *)
      printf '%s' "$prompt" | jq -Rs --arg model "$who" --arg about "$about" \
        '{model: $model, options: {num_ctx: 8192}, messages: [{role: "system", content: $about}, {role: "user", content: .}]}' |
        _kit_ollama chat -N -d @- |
        jq --unbuffered -rj 'if .error then "Ollama: " + .error else .message.content // "" end'
      echo ;;
  esac
}

# The tools run in an empty folder and without permission to change anything, so they only answer.
_kit_ask_tool() ( # _kit_ask_tool <tool> <instructions> <prompt>
  tmp=$(mktemp -d) || exit 1
  trap 'command rm -rf "$tmp"' EXIT
  trap 'exit 130' INT
  mkdir "$tmp/empty" && cd "$tmp/empty" || exit 1
  unset CLAUDECODE
  case $1 in
    claude) printf '%s' "$3" | command claude -p --safe-mode --tools "" --no-session-persistence --system-prompt "$2" 2>"$tmp/log" ;;
    codex)
      printf '%s\n\n%s' "$2" "$3" | command codex exec --skip-git-repo-check --sandbox read-only -o "$tmp/answer" - >"$tmp/log" 2>&1 &&
        cat "$tmp/answer" && echo ;;
    gemini) printf '%s\n\n%s' "$2" "$3" | command gemini -p "" 2>"$tmp/log" ;;
  esac && exit 0
  printf 'ask: %s did not answer.\n' "$1" >&2
  tail -n 2 "$tmp/log" | cut -c1-300 >&2
  printf 'If you are not signed in: type %s, sign in, and ask again. Or choose someone else with: ask --use\n' \
    "$([ "$1" = codex ] && echo "codex login" || echo "$1")" >&2
  exit 1
)

# zsh would look for files that match a ? in the question.
if [ -n "${ZSH_VERSION:-}" ]; then alias ask='noglob _kit_ask'; else ask() { _kit_ask "$@"; }; fi

# --- models
models() {
  local list loaded row name action get="+ download a model"
  _kit_ollama_up || { _kit_ollama_help; return 1; }
  loaded=$(_kit_ollama ps | jq -r '.models // [] | .[].name')
  list=$(_kit_ollama_models | while IFS=$'\t' read -r name row; do
    printf '%s\n' "$loaded" | grep -qxF -- "$name" && row="$row, in memory"
    printf '%-28s %s\n' "$name" "$row"
  done)
  if ! [ -t 0 ] || ! [ -t 1 ] || ! command -v fzf >/dev/null 2>&1; then
    printf '%s\n' "${list:-No models yet.}"
    return 0
  fi
  row=$(printf '%s\n' ${list:+"$list"} "$get" | fzf --height='~60%' --reverse --prompt 'model > ' --query "${1:-}") || return 0
  if [ "$row" = "$get" ]; then _kit_models_get; return; fi
  name=${row%% *}
  action=$({
    command -v ollama >/dev/null 2>&1 && echo "chat"
    echo "use for ask"
    [ "${row%in memory}" = "$row" ] || echo "free the memory it uses"
    echo "delete"
  } | fzf --height='~40%' --reverse --prompt "$name > ") || return 0
  case $action in
    chat) OLLAMA_HOST=$(_kit_ollama_url) ollama run "$name" ;;
    use*) _kit_ask_use "$name" ;;
    free*)
      _kit_ollama generate -d "$(jq -n --arg m "$name" '{model: $m, keep_alive: 0}')" >/dev/null && printf '%s is out of memory.\n' "$name" ;;
    delete)
      printf 'Delete %s? You would have to download it again. [y/N] ' "$name"
      read -r action
      case $action in y | Y | yes) ;; *) echo "Kept."; return 0 ;; esac
      row=$(_kit_ollama delete -X DELETE -d "$(jq -n --arg m "$name" '{model: $m}')" | jq -r '.error // empty')
      if [ -n "$row" ]; then printf 'Ollama: %s\n' "$row" >&2; return 1; fi
      printf 'Deleted %s.\n' "$name" ;;
  esac
}
_kit_models_get() {
  local name
  printf 'Names are at https://ollama.com/library, for example qwen3:4b. A model needs about its size in memory.\nDownload: '
  read -r name
  [ -n "$name" ] || return 0
  _kit_ollama pull -N -d "$(jq -n --arg m "$name" '{model: $m}')" | jq --unbuffered -rj '
    "\r\u001b[K" + (if .error then "Ollama: " + .error
      elif .total then "downloading: \((.completed // 0) * 100 / .total | floor)% of \(.total / 1e8 | round / 10) GB" else .status end)'
  echo
}

# --- agents
agents() {
  local list="" cmd label
  while IFS='|' read -r cmd label; do
    command -v "$cmd" >/dev/null 2>&1 && list="$list$(printf '%-14s %s' "$cmd" "$label")
"
  done <<'LIST'
claude|Claude Code
codex|Codex, from OpenAI
gemini|Gemini CLI
opencode|OpenCode
copilot|GitHub Copilot CLI
cursor-agent|Cursor
aider|Aider
amp|Amp
goose|Goose
qwen|Qwen Code
crush|Crush
LIST
  if [ -z "$list" ]; then
    echo "No coding agents here yet. Well-known ones: Claude Code, Codex, Gemini CLI, OpenCode." >&2
    return 1
  fi
  if ! [ -t 0 ] || ! [ -t 1 ] || ! command -v fzf >/dev/null 2>&1; then printf '%s' "$list"; return 0; fi
  cmd=$(printf '%s' "$list" | _kit_pick "agent in ${PWD##*/}" "${1:-}") && [ -n "$cmd" ] || return 0
  "${cmd%% *}"
}
