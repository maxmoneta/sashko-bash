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
# helpme: AI | ask --use claude | answers from your Claude account; without Claude Code, it shows how to get it | _kit_ask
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
# Ollama's answer to one call, as JSON. A failure is reported, and the status is 1.
_kit_ollama_call() { # _kit_ollama_call <path> [curl options]
  local out err
  if ! out=$(_kit_ollama "$@" 2>&1); then
    printf 'ask: no answer from Ollama at %s. %s\n' "$(_kit_ollama_url)" "${out#curl: }" >&2
    return 1
  fi
  err=$(printf '%s' "$out" | jq -r 'if type == "object" then .error // empty else "an unexpected answer" end' 2>/dev/null) ||
    err="an answer that is not from Ollama: $(printf '%s' "$out" | head -c 80)"
  if [ -n "$err" ]; then printf 'Ollama: %s\n' "$err" >&2; return 1; fi
  printf '%s\n' "$out"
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
  local tags
  tags=$(_kit_ollama_call tags) || return 1
  printf '%s' "$tags" | jq -r '.models // [] | sort_by(.name)[] | "\(.name)\t\(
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

# The commands that get an AI tool and sign in to it, ready to copy.
_kit_ask_setup() { # _kit_ask_setup <claude|codex|gemini>
  local title get login
  case $1 in
    claude) title="Claude Code" get='curl -fsSL https://claude.ai/install.sh | bash' login='claude auth login' ;;
    codex) title="Codex" get='npm install -g @openai/codex' login='codex login' ;;
    gemini) title="Gemini CLI" get='npm install -g @google/gemini-cli' login='gemini' ;;
    *) return 1 ;;
  esac
  printf '%s is not installed here. To answer from your own account, run these three:\n\n  %s\n  %s\n  ask --use %s\n\n' \
    "$title" "$get" "$login" "$1" >&2
  [ -z "${SSH_CONNECTION:-}" ] || [ "$1" != claude ] ||
    echo "On a server, open the link it shows on your own computer, sign in, and paste the code back here." >&2
}
# Is Claude Code signed in? Unknown counts as yes, so that ask can still try.
_kit_claude_signed_in() {
  command claude auth status --json 2>/dev/null | grep -q '"loggedIn": *false' && return 1
  return 0
}

_kit_ask_use() { # _kit_ask_use [name]: saves who answers
  local list name="${1:-}"
  case $name in
    claude | codex | gemini) command -v "$name" >/dev/null 2>&1 || { _kit_ask_setup "$name"; return 1; } ;;
  esac
  list=$(_kit_ask_services)
  if [ -z "$list" ]; then
    echo "Nobody to ask yet. Ollama, Claude Code, Codex or Gemini CLI can answer." >&2
    if [ -n "${SSH_CONNECTION:-}" ]; then _kit_ssh_hint; echo "Or use your Claude here:" >&2; else echo "With your Claude account:" >&2; fi
    _kit_ask_setup claude 2>&1 | sed 1d >&2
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
  if [ "$name" = claude ] && ! _kit_claude_signed_in; then
    echo "Claude Code is not signed in yet. Sign in with: claude auth login" >&2
    [ -z "${SSH_CONNECTION:-}" ] || echo "On a server, open the link it shows on your own computer, sign in, and paste the code back here." >&2
  fi
  return 0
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
  if ! [ -t 0 ] && [ -z "$input" ]; then
    if [ -z "$question" ]; then echo "ask: nothing came through the pipe, and there is no question." >&2; return 1; fi
    echo "ask: nothing came through the pipe, so only the question goes along. Errors need 2>&1 before the |." >&2
  fi
  if [ -z "$question" ] && [ -z "$input" ]; then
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
  about="You answer one question in a terminal. Answer in one to three short sentences when that is enough. Use plain text, not Markdown, and put a command on a line of its own. The person uses $about."

  case $who in
    claude | codex | gemini)
      if ! command -v "$who" >/dev/null 2>&1; then
        _kit_ask_setup "$who"
        echo "Or choose someone else with: ask --use" >&2
        return 1
      fi ;;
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
  # The status says whether an answer came: 0 yes, 1 no, 130 after Ctrl-C.
  (
    set -o pipefail
    case $who in
      claude | codex | gemini) _kit_ask_tool "$who" "$about" "$prompt" ;;
      *) _kit_ask_ollama "$who" "$about" "$prompt" ;;
    esac | _kit_ask_show
  )
}

# Streams the answer of a model in Ollama. Errors go to stderr, and the status is 1, also when the
# connection breaks off or the answer is empty.
_kit_ask_ollama() ( # _kit_ask_ollama <model> <instructions> <prompt>
  set -o pipefail
  trap 'exit 130' INT
  printf '%s' "$3" | jq -Rs --arg model "$1" --arg about "$2" \
    '{model: $model, options: {num_ctx: 8192}, messages: [{role: "system", content: $about}, {role: "user", content: .}]}' |
    { _kit_ollama chat -N -d @- 2>/dev/null ||
        printf '\n{"error": "the connection to %s broke off (curl error %s)"}\n' "$(_kit_ollama_url)" "$?"; } |
    jq -nRrj --unbuffered '
      foreach ((inputs | select(length > 0) | (fromjson? // {error: "an answer that is not from Ollama: \(.[0:80])"})), {end: true}) as $m (0;
        . + ($m.message.content // "" | length);
        if $m.error then "Ollama: \($m.error)\n" | halt_error(1)
        elif $m.end then (if . > 0 then "\n" else "ask: the answer came back empty.\n" | halt_error(1) end)
        else $m.message.content // "" end)' && exit 0
  [ $? -eq 130 ] && exit 130
  echo "Or choose someone else with: ask --use" >&2
  exit 1
)

# Prints an answer for reading, while it arrives: lines break between words, and what Markdown is
# left becomes colour. In a file or a pipe the answer stays as it is.
_kit_ask_show() {
  local columns
  if ! [ -t 1 ] || ! perl -MEncode -e 1 >/dev/null 2>&1; then cat; return; fi
  columns=$(stty size 2>/dev/null </dev/tty | cut -d' ' -f2)
  KIT_COLUMNS=${columns:-80} perl -CO -MEncode -e '
    use strict;
    my $width = $ENV{KIT_COLUMNS} || 80;
    $width = 80 if $width < 20;
    $width = 100 if $width > 100;
    my ($bold, $cyan, $off) = ("\e[1m", "\e[36m", "\e[0m");
    my ($gap, $word, $first) = ("", "", 1);           # spaces and the word being read
    my ($col, $hang) = (0, 0);                         # where we are, and where a broken line goes on
    my ($fence, $raw, $head, $strong, $code, $skip) = (0) x 6;
    $| = 1;

    sub style { $off . ($strong || $head ? $bold : "") . ($code ? $cyan : "") }
    sub size { my $t = shift; length($t) + (() = $t =~ /\p{East_Asian_Width=Wide}/g) }
    sub end_word {
      return if $word eq "";
      if ($first) {
        $first = 0;
        $gap =~ s/\t/    /g;
        if ($word =~ /^(```|~~~)/) { $fence = !$fence; $skip = 1; $word = $gap = ""; return }
        if ($fence) { $raw = 1; print $cyan, $gap, $word; $word = $gap = ""; return }
        if ($word =~ /^\|/) { $raw = 1; print $gap, $word; $word = $gap = ""; return }
        if ($word =~ /^#{2,6}$/) { $head = 1; print $bold; $word = $gap = ""; $first = 2; return }
        $hang = length $gap;
        $hang = 0 if $hang > $width / 2;
        $word = "-" if $word eq "*" || $word eq "+";
        $hang += length($word) + 1 if $word =~ /^(-|\x{2022}|\d+[.)])$/;
      }
      # Markers become styles; what is inside `code` is left alone.
      my ($shown, $plain) = ("", "");
      my @parts = split /(`+|\*\*)/, $word;
      for my $i (0 .. $#parts) {
        my $part = $parts[$i];
        # Not every ** is bold: src/**/*.js
        my $opens = $plain !~ /\w$/ && (($parts[$i + 1] // "") . ($parts[$i + 2] // "")) =~ /^["(\w`]/;
        if ($part =~ /^`/) { $code = !$code; $shown .= style() }
        elsif ($part eq "**" && !$code && ($strong || $opens)) { $strong = !$strong; $shown .= style() }
        else { $shown .= $part; $plain .= $part }
      }
      my $n = size($plain);
      if ($col && $col + length($gap) + $n > $width) { print "\n", " " x $hang; $col = $hang }
      else { print $gap; $col += length $gap }
      print $shown;
      $col += $n;
      $word = $gap = "";
    }
    sub end_line {
      end_word();
      print $off if $raw || $head || $strong || $code;
      print "\n" unless $skip;
      ($gap, $word, $first, $col, $hang) = ("", "", 1, 0, 0);
      $raw = $head = $strong = $code = $skip = 0;
    }
    my ($bytes, $started) = ("", 0);
    while (sysread STDIN, $bytes, 4096, length $bytes) {
      my $text = decode("UTF-8", $bytes, Encode::FB_QUIET);       # keeps half a character for later
      if (length $bytes > 8) { $text .= decode("UTF-8", $bytes); $bytes = "" }
      $text =~ tr/\x{2011}\x{202f}\x{a0}/-  /;                     # or a copied command would not work
      $text =~ s/[\x00-\x08\x0b-\x1f\x7f-\x9f]//g;
      for my $c (split //, $text) {
        next if !$started && $c =~ /\s/;
        $started = 1;
        if ($c eq "\n") { end_line() }
        elsif ($skip) { }
        elsif ($raw) { print $c }
        elsif ($c =~ /\s/) { end_word(); $gap .= $c unless $skip || $raw || $first == 2; print $c if $raw; $first = 0 if $first == 2 }
        else { $word .= $c }
      }
    }
    end_line() if $col || $word ne "" || $raw;
  '
}

# The tools run in an empty folder and without permission to change anything, so they only answer.
_kit_ask_tool() ( # _kit_ask_tool <tool> <instructions> <prompt>
  tmp=$(mktemp -d) || exit 1
  trap 'command rm -rf "$tmp"' EXIT
  trap 'exit 130' INT
  mkdir "$tmp/empty" && cd "$tmp/empty" || exit 1
  unset CLAUDECODE
  set -o pipefail
  case $1 in
    claude) printf '%s' "$3" | command claude -p --safe-mode --tools "" --no-session-persistence --system-prompt "$2" 2>"$tmp/log" | tee "$tmp/answer" ;;
    codex)
      printf '%s\n\n%s' "$2" "$3" | command codex exec --skip-git-repo-check --sandbox read-only -o "$tmp/answer" - >"$tmp/log" 2>&1 &&
        [ -s "$tmp/answer" ] && cat "$tmp/answer" && echo ;;
    gemini) printf '%s\n\n%s' "$2" "$3" | command gemini -p "" 2>"$tmp/log" | tee "$tmp/answer" ;;
  esac
  rc=$?
  [ $rc -eq 130 ] && exit 130
  if [ $rc -eq 0 ] && grep -q '[^[:space:]]' "$tmp/answer" 2>/dev/null; then exit 0; fi
  if [ $rc -eq 0 ]; then printf 'ask: the answer from %s came back empty.\n' "$1" >&2
  else printf 'ask: %s did not answer.\n' "$1" >&2; fi
  tail -n 2 "$tmp/log" | cut -c1-300 >&2
  case $1 in claude) row="claude auth login" ;; codex) row="codex login" ;; *) row=$1 ;; esac
  printf 'If you are not signed in: type %s, sign in, and ask again. Or choose someone else with: ask --use\n' "$row" >&2
  exit 1
)

# zsh would look for files that match a ? in the question.
if [ -n "${ZSH_VERSION:-}" ]; then alias ask='noglob _kit_ask'; else ask() { _kit_ask "$@"; }; fi

# --- models
models() {
  local list loaded row name action get="+ download a model"
  _kit_ollama_up || { _kit_ollama_help; return 1; }
  loaded=$(_kit_ollama_call ps | jq -r '.models // [] | .[].name') || return 1
  list=$(_kit_ollama_models) || return 1
  list=$(printf '%s\n' "$list" | grep . | while IFS=$'\t' read -r name row; do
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
      _kit_ollama_call generate -d "$(jq -n --arg m "$name" '{model: $m, keep_alive: 0}')" >/dev/null || return 1
      printf '%s is out of memory.\n' "$name" ;;
    delete)
      printf 'Delete %s? You would have to download it again. [y/N] ' "$name"
      read -r action
      case $action in y | Y | yes) ;; *) echo "Kept."; return 0 ;; esac
      _kit_ollama_call delete -X DELETE -d "$(jq -n --arg m "$name" '{model: $m}')" >/dev/null || return 1
      printf 'Deleted %s.\n' "$name" ;;
  esac
}
_kit_models_get() {
  local name
  printf 'Names are at https://ollama.com/library, for example qwen3:4b. A model needs about its size in memory.\nDownload: '
  read -r name
  [ -n "$name" ] || return 0
  (
    set -o pipefail
    trap 'exit 130' INT
    { _kit_ollama pull -N -d "$(jq -n --arg m "$name" '{model: $m}')" 2>/dev/null ||
        printf '\n{"error": "the connection to %s broke off (curl error %s)"}\n' "$(_kit_ollama_url)" "$?"; } |
      jq -nRrj --unbuffered '
        foreach ((inputs | select(length > 0) | (fromjson? // {error: "an answer that is not from Ollama"})), {end: true}) as $m (null;
          if $m.status then $m.status else . end;
          "\r\u001b[K" + if $m.error then "Ollama: \($m.error)\n" | halt_error(1)
            elif $m.end then (if . == "success" then "Downloaded.\n" else "The download stopped before the end.\n" | halt_error(1) end)
            elif $m.total then "downloading: \(($m.completed // 0) * 100 / $m.total | floor)% of \($m.total / 1e8 | round / 10) GB"
            else $m.status // "" end)'
  )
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
