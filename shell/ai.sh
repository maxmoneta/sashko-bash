# Commands for AI (installed by sashko-bash). Sourced by common.sh, works in zsh and bash.
#
# ask <question>   a short answer and commands to choose from: from an Ollama model, or from Claude
#                  Code, Codex or Gemini with the account they are signed in to. It knows your
#                  recent commands and remembers the conversation for an hour. The kit keeps no keys.
# models           the models in Ollama: chat, download, free memory, delete
# agents           pick an installed coding agent and open it in this folder
#
# On a server, the Ollama of your own computer can answer: ssh -R 11434:localhost:11434 <server>
# It can also run on another machine: put  export OLLAMA_HOST=http://<machine>:11434
# in ~/.zshrc.local.

unalias ask models agents 2>/dev/null || true

# helpme: AI | ask <question> | a short answer, then commands to pick with ↑↓: Enter puts one on your prompt
# helpme: AI | ask | type the question on a line of its own, where ' and " are safe | _kit_ask
# helpme: AI | ask --new | start a new conversation: ask remembers the last questions for an hour | _kit_ask
# helpme: AI | ask --context off | keep your recent commands here; by default they go along | _kit_ask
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

# --- The conversation: ask remembers the last questions and answers for an hour.
_kit_ask_memory() { printf '%s\n' "${XDG_STATE_HOME:-$HOME/.local/state}/sashko-bash/ask"; }
_kit_ask_forget() { command rm -rf "$(_kit_ask_memory)"; }
# The earlier turns, oldest first: the .q file of each, one per line. An hour after the last answer
# they are forgotten.
_kit_ask_turns() {
  local mem
  mem=$(_kit_ask_memory)
  [ -d "$mem" ] || return 0
  if ! find "$mem" -name '*.a' -mmin -60 2>/dev/null | grep -q .; then _kit_ask_forget; return 0; fi
  find "$mem" -name '*.q' 2>/dev/null | sort | tail -n 6
}

# The commands typed before this ask, oldest first, and how the last one ended.
_kit_ask_recent() { # _kit_ask_recent <status of the last command>
  local list last
  list=$(fc -ln -30 -1 2>/dev/null | sed 's/^[[:space:]]*//' | grep .)
  last=$(printf '%s\n' "$list" | tail -n 1)
  case $last in ask | ask\ *) list=$(printf '%s\n' "$list" | sed '$d') ;; esac # the ask being run
  last=$(printf '%s\n' "$list" | tail -n 1)
  list=$(printf '%s\n' "$list" | grep -vE '(^|[[:space:]|;&=])ask([[:space:]]|$)' | tail -n 12 | cut -c1-300) # those are remembered
  [ -n "$list" ] || return 0
  printf 'The commands they ran before asking, oldest first:\n%s\n' "$list"
  case $last in ask | ask\ * | '') ;; *) [ "$1" = 0 ] || printf 'The last one, %s, ended with exit status %s.\n' "$last" "$1" ;; esac
}

# What the AI is told about its job and about this machine.
_kit_ask_about() {
  local os sh where=""
  if [ "$(uname)" = Darwin ]; then os="macOS $(sw_vers -productVersion 2>/dev/null), where sed, date and find are the BSD versions"
  else os=$(. /etc/os-release 2>/dev/null; printf '%s' "${PRETTY_NAME:-Linux}"); fi
  if [ -n "${ZSH_VERSION:-}" ]; then sh="zsh $ZSH_VERSION"; else sh="bash $BASH_VERSION"; fi
  [ -z "${SSH_CONNECTION:-}" ] || where=" They are logged in over SSH."
  { [ -f /.dockerenv ] || [ -f /run/.containerenv ]; } && where="$where This machine is a container."
  [ "$(id -u)" = 0 ] && where="$where They are root, so sudo is not needed."
  cat <<ABOUT
You are the AI in a terminal. The person typed ask and a question at their shell prompt, and reads your reply there, in a narrow column.
Their system: $os. Shell: $sh. Folder: $PWD.$where

You see the commands they ran, not what those commands printed. When the answer depends on output you do not have, say so in a few words and suggest that command piped into ask with their question, for example: df -h | ask is any disk getting full

Write the reply first, in the language of the question. Get to the point: one to four short sentences, or a few lines that start with "- " when steps or a list read better. Give the reason or the fact that matters, and say what is risky. Use plain text: no headings, no bold, no tables, no code blocks.

Then suggest the commands they are most likely to want to run next: at most four, the most useful first, each on a line of its own in exactly this form:
\$ <command>  # <what it does, in a few words>
These lines are shown as a list they choose from with the arrow keys, and the chosen command lands on their prompt, so:
- each command is one line that runs as it is, in their shell, on their system;
- it uses the names, paths and values from the conversation and their recent commands; write <like-this> only for a value nobody can know;
- commands that only show or check come before ones that change things, and a command that deletes, overwrites, restarts or needs sudo says so in its note;
- a command goes only on these lines, never inside the reply;
- when no command would help, suggest none.
ABOUT
}

_kit_ask() {
  local rc=$? question input="" who prompt out limit=100000 hidden="" dim="" off="" mem turns n=0 recent earlier="" q
  local picks chosen now
  case ${1:-} in
    --use) shift; _kit_ask_use "$@"; return ;;
    --new) shift; _kit_ask_forget; [ $# -gt 0 ] || [ ! -t 0 ] || { echo "ask: the conversation is forgotten; the next question starts a new one." >&2; return 0; } ;;
    --context)
      case ${2:-} in
        on | off) mkdir -p "$HOME/.config/shell/state" && printf '%s\n' "$2" >"$HOME/.config/shell/state/ask-context"
          [ "$2" = on ] && echo "ask: your recent commands go along with each question." >&2 ||
            echo "ask: your recent commands stay here." >&2
          return 0 ;;
        *) printf 'ask: recent commands go along: %s. Change it with: ask --context on|off\n' "$(_kit_state ask-context on)" >&2; return 0 ;;
      esac ;;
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
  case $who in claude | codex | gemini) hidden=1 ;; *) _kit_is_local "$who" || hidden=1 ;; esac

  # This question, with the commands before it, and what was piped in.
  recent=""
  [ "$(_kit_state ask-context on)" = off ] || ! [ -t 0 ] || recent=$(_kit_ask_recent "$rc")
  prompt="${recent:+$recent

}${question:-Explain this.}"
  [ -z "$input" ] || prompt="$prompt

The text it is about:
$input"

  # The earlier turns: for Ollama as messages, for the others as text before the question.
  turns=$(_kit_ask_turns)
  [ -z "$turns" ] || n=$(printf '%s\n' "$turns" | wc -l | tr -d ' ')
  case $who in
    claude | codex | gemini)
      if [ "$n" -gt 0 ]; then
        earlier=$(printf '%s\n' "$turns" | while IFS= read -r q; do
          printf 'They asked: %s\nYou answered:\n%s\n\n' "$(cat "$q")" "$(cat "${q%.q}.a" 2>/dev/null)"
        done)
        prompt="Earlier in this conversation, oldest first:

$earlier

Now they ask:
$prompt"
      fi
      earlier="" ;;
    *)
      earlier=$(printf '%s\n' "$turns" | grep . | while IFS= read -r q; do
        if [ -n "$hidden" ]; then
          jq -n --arg q "$(_kit_hide_secrets <"$q")" --arg a "$(_kit_hide_secrets <"${q%.q}.a" 2>/dev/null)" \
            '[{role: "user", content: $q}, {role: "assistant", content: $a}]'
        else
          jq -n --rawfile q "$q" --rawfile a "${q%.q}.a" '[{role: "user", content: $q}, {role: "assistant", content: $a}]'
        fi
      done | jq -cs 'add // []' 2>/dev/null) || earlier='[]' ;;
  esac
  if [ -n "$hidden" ]; then
    out=$(printf '%s' "$prompt" | _kit_hide_secrets) && [ -n "$out" ] || { echo "ask: could not check the text for passwords, so nothing was sent." >&2; return 1; }
    [ "$out" = "$prompt" ] || echo "ask: hid what looks like a password or key." >&2
    prompt=$out
  fi

  mem=$(_kit_ask_memory)
  mkdir -p "$mem" && chmod 700 "$mem" 2>/dev/null # questions can hold what is private
  now=$(date +%s)$$
  picks="$mem/$now.picks"
  if [ -t 2 ]; then dim=$'\033[2m' off=$'\033[0m'; fi
  if [ "$n" -gt 0 ]; then
    printf '%s%s, remembering %s earlier %s · ask --new starts over%s\n' "$dim" "$who" "$n" \
      "$([ "$n" = 1 ] && echo question || echo questions)" "$off" >&2
  else
    printf '%s%s%s\n' "$dim" "$who" "$off" >&2
  fi
  # The status says whether an answer came: 0 yes, 1 no, 130 after Ctrl-C. What goes wrong is told
  # after the spinner is gone.
  (
    set -o pipefail
    case $who in
      claude | codex | gemini) _kit_ask_tool "$who" "$(_kit_ask_about)" "$prompt" ;;
      *) _kit_ask_ollama "$who" "$(_kit_ask_about)" "$prompt" "$earlier" ;;
    esac 2>"$mem/$now.err" | tee "$mem/$now.a" | KIT_ASK_PICKS=$picks KIT_ASK_WAIT="$who is thinking" _kit_ask_show
  )
  rc=$?
  cat "$mem/$now.err" >&2 2>/dev/null
  command rm -f "$mem/$now.err"
  [ $rc -eq 0 ] || { command rm -f "$mem/$now.a" "$picks"; return $rc; }

  # Remembered: the question as it was asked, and the answer.
  { printf '%s' "${question:-Explain this.}"
    [ -z "$input" ] || printf '\n\nThe text it was about (its end):\n%s' "$(printf '%s' "$input" | tail -c 3000)"
  } >"$mem/$now.q"
  find "$mem" -name '*.q' | sort | awk -v keep=6 '{ l[NR] = $0 } END { for (i = 1; i <= NR - keep; i++) print l[i] }' |
    while IFS= read -r q; do command rm -f "$q" "${q%.q}.a"; done

  # The suggested commands: choose one with the arrow keys, and it waits on the prompt.
  [ -s "$picks" ] && [ -t 1 ] && [ -r /dev/tty ] || { command rm -f "$picks"; return 0; }
  chosen=$(_kit_ask_pick "$picks")
  command rm -f "$picks"
  [ -n "$chosen" ] || return 0
  printf '\n(They chose to run: %s)\n' "$chosen" >>"$mem/$now.a"
  if [ -n "${ZSH_VERSION:-}" ]; then
    print -rz -- "$chosen"
  else # bash: in the history of the shell itself, also when ask ran at the end of a pipe
    printf '%s\n' "$chosen" >"$mem/next"
    printf '%sPress ↑ to bring it to your prompt.%s\n' "$dim" "$off" >&2
  fi
  return 0
}
# Streams the answer of a model in Ollama. Errors go to stderr, and the status is 1, also when the
# connection breaks off or the answer is empty.
_kit_ask_ollama() ( # _kit_ask_ollama <model> <instructions> <prompt> [earlier messages, as JSON]
  set -o pipefail
  trap 'exit 130' INT
  printf '%s' "$3" | jq -Rs --arg model "$1" --arg about "$2" --argjson earlier "${4:-[]}" \
    '{model: $model, options: {num_ctx: 8192}, messages: ([{role: "system", content: $about}] + $earlier + [{role: "user", content: .}])}' |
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

# The theme's colours, for the reply and the list of commands.
_kit_ask_palette() {
  [ -t 2 ] && [ -z "${NO_COLOR:-}" ] && [ "${TERM:-}" != dumb ] || return 0
  (
    KIT_PALETTE=""
    theme=$(_kit_state theme gruvbox)
    [ -f "$HOME/.config/shell/themes/$theme.sh" ] && . "$HOME/.config/shell/themes/$theme.sh" >/dev/null 2>&1
    printf '%s\n' "${KIT_PALETTE:-info:#83a598 muted:#928374}"
  )
}

# Prints an answer for reading, while it arrives: lines break between words, and what Markdown is
# left becomes colour. Lines that start with "$ " are the suggested commands: they go to the file
# in KIT_ASK_PICKS instead. Until the answer starts, a spinner says who is thinking. In a file or a
# pipe the answer stays as it is.
_kit_ask_show() {
  local columns
  if ! [ -t 1 ] || ! perl -MEncode -e 1 >/dev/null 2>&1; then cat; return; fi
  columns=$(stty size 2>/dev/null </dev/tty | cut -d' ' -f2)
  KIT_COLUMNS=${columns:-80} KIT_PALETTE=$(_kit_ask_palette) perl -CO -MEncode -e '
    use strict;
    my $width = $ENV{KIT_COLUMNS} || 80;
    $width = 80 if $width < 20;
    $width = 100 if $width > 100;
    my %hex = ($ENV{KIT_PALETTE} // "") =~ /(\w+):#([0-9a-fA-F]{6})/g;
    sub rgb { my $h = $hex{$_[0]} // return ""; sprintf "\e[38;2;%d;%d;%dm", map { hex } unpack "(A2)3", $h }
    my ($bold, $off) = ("\e[1m", "\e[0m");
    my $cyan = rgb("info") || "\e[36m";
    my ($gap, $word, $first) = ("", "", 1);           # spaces and the word being read
    my ($col, $hang) = (0, 0);                         # where we are, and where a broken line goes on
    my ($fence, $raw, $head, $strong, $code, $skip, $cap) = (0) x 7;
    my ($capline, $fline, $printed, $blank, $any) = ("", "", 0, 0, 0);
    my (@picks, @fenced);
    $| = 1;

    # Before any lines are printed, an empty line is only remembered: empty lines at the end, and
    # the one before the commands, are left out.
    sub out { if ($blank) { print "\n"; $blank = 0 } $printed = $any = 1; print @_ }
    sub style { $off . ($strong || $head ? $bold : "") . ($code ? $cyan : "") }
    sub size { my $t = shift; length($t) + (() = $t =~ /\p{East_Asian_Width=Wide}/g) }
    sub end_word {
      return if $word eq "";
      if ($first) {
        $first = 0;
        $gap =~ s/\t/    /g;
        if ($word eq "\$") { $cap = 1; $capline = ""; $word = $gap = ""; return }
        if ($word =~ /^(```|~~~)/) { $fence = !$fence; $skip = 1; $word = $gap = ""; return }
        if ($fence) { $raw = 1; $fline = $word; out($cyan, $gap, $word); $word = $gap = ""; return }
        if ($word =~ /^\|/) { $raw = 1; out($gap, $word); $word = $gap = ""; return }
        if ($word =~ /^#{2,6}$/) { $head = 1; out($bold); $word = $gap = ""; $first = 2; return }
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
      if ($col && $col + length($gap) + $n > $width) { out("\n", " " x $hang); $col = $hang }
      else { out($gap); $col += length $gap }
      out($shown);
      $col += $n;
      $word = $gap = "";
    }
    sub end_line {
      end_word();
      if ($cap) {
        $capline =~ s/^\s+|\s+$//g;
        $capline =~ s/^`([^`]+)`(?=\s|$)/$1/;
        push @picks, $capline if length $capline;
      } elsif ($printed) {
        print $off if $raw || $head || $strong || $code;
        print "\n";
        push @fenced, $fline if $fence && $raw;
      } elsif (!$skip && $any) { $blank = 1 }
      ($gap, $word, $first, $col, $hang, $capline, $fline, $printed) = ("", "", 1, 0, 0, "", "", 0);
      $raw = $head = $strong = $code = $skip = $cap = 0;
    }

    # A spinner until the first part of the answer arrives.
    my @spin = map { chr } 0x280b, 0x2819, 0x2839, 0x2838, 0x283c, 0x2834, 0x2826, 0x2827, 0x2807, 0x280f;
    my $wait = $ENV{KIT_ASK_WAIT};
    if ($wait && -t STDOUT) {
      local $SIG{INT} = sub { print "\r\e[K\e[?25h"; exit 130 };
      my ($rin, $i, $t0) = ("", 0, time);
      vec($rin, fileno(STDIN), 1) = 1;
      print "\e[?25l";
      while (select(my $r = $rin, undef, undef, 0.1) == 0) {
        my $s = time - $t0;
        print "\r", rgb("muted") || "\e[2m", $spin[$i++ % @spin], " $wait", ($s >= 2 ? " ${s}s" : ""), $off, "\e[K";
      }
      print "\r\e[K\e[?25h";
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
        elsif ($cap) { $capline .= $c }
        elsif ($skip) { }
        elsif ($raw) { out($c); $fline .= $c }
        elsif ($c =~ /\s/) { end_word(); $gap .= $c unless $skip || $raw || $cap || $first == 2; out($c) if $raw; $first = 0 if $first == 2 }
        else { $word .= $c }
      }
    }
    end_line() if $col || $word ne "" || $raw || $cap;
    # A model that put its commands in a code block instead: those lines are the commands.
    @picks = grep { length($_) && length($_) < 300 } map { my $x = $_; $x =~ s/^\s*\$\s+//; $x =~ s/\s+$//; $x } @fenced
      if !@picks && @fenced && @fenced <= 6;
    if ($ENV{KIT_ASK_PICKS} && @picks && open my $f, ">:encoding(UTF-8)", $ENV{KIT_ASK_PICKS}) {
      print $f "$_\n" for @picks[0 .. ($#picks > 5 ? 5 : $#picks)];
    }
  '
}

# A list of commands to choose from with the arrow keys, drawn on the terminal. The chosen command is
# printed; Esc or q prints nothing. The list stays on the screen, dimmed, with the choice marked.
_kit_ask_pick() { # _kit_ask_pick <file with one command a line, each with an optional "  # note">
  local columns
  columns=$(stty size 2>/dev/null </dev/tty | cut -d' ' -f2)
  KIT_COLUMNS=${columns:-80} KIT_PALETTE=$(_kit_ask_palette) perl -MEncode -e '
    use strict;
    open my $in, "<:encoding(UTF-8)", $ARGV[0] or exit 1;
    my @items;
    while (<$in>) {
      chomp;
      next unless /\S/;
      my ($cmd, $note) = /^(.*?\S)\s+#\s+(.*)$/ ? ($1, $2) : ($_, "");
      push @items, [$cmd, $note];
    }
    exit 0 unless @items;
    open my $tty, ">", "/dev/tty" or exit 1;   # the screen, and the keys apart: sysread needs bytes
    open my $keys, "<", "/dev/tty" or exit 1;
    binmode $tty, ":encoding(UTF-8)";
    $tty->autoflush(1);
    my $width = ($ENV{KIT_COLUMNS} || 80) - 1;
    my %hex = ($ENV{KIT_PALETTE} // "") =~ /(\w+):#([0-9a-fA-F]{6})/g;
    my $color = exists $hex{info} || $ENV{KIT_PALETTE};
    sub rgb { my $h = $hex{$_[0]} // return ""; sprintf "\e[38;2;%d;%d;%dm", map { hex } unpack "(A2)3", $h }
    my ($on, $dim, $bold, $off) = $color ? (rgb("info") || "\e[36m", rgb("muted") || "\e[2m", "\e[1m", "\e[0m") : ("", "", "", "");
    my $mark = $color ? "\x{276f}" : ">";
    my $wide = 0;
    for (@items) { $wide = length $_->[0] if length $_->[0] > $wide }
    $wide = int($width / 2) if $wide > $width / 2;
    sub cut { my ($t, $n) = @_; $n < 1 ? "" : length $t > $n ? substr($t, 0, $n - 1) . "\x{2026}" : $t }
    sub row {
      my ($i, $state) = @_;                     # state: 1 is the one under the cursor, 2 the one chosen
      my ($cmd, $note) = @{ $items[$i] };
      my $c = cut($cmd, $width - 4);
      my $room = $width - 4 - (length $c > $wide ? length $c : $wide) - 2;
      my $n = $note eq "" || $room < 14 ? "" : "  " . " " x ($wide - length $c > 0 ? $wide - length $c : 0) . cut($note, $room);
      return "  $on$bold$mark $c$off$dim$n$off" if $state == 1;
      return "  $on\x{2192} $c$off$dim$n$off" if $state == 2;
      return "    $c$dim$n$off" if $state == 0;
      return "  $dim  $c$n$off";
    }
    my $help = $color
      ? "    $dim\x{2191}\x{2193} choose \x{b7} enter puts it on your prompt \x{b7} esc closes$off"
      : "    up/down choose, enter puts it on your prompt, esc closes";
    my $rows = @items + 1;
    my $cur = 0;
    my $saved = `stty -g </dev/tty`;
    chomp $saved;
    my $done = sub {
      my $pick = shift;
      print $tty "\r", ($rows > 1 ? "\e[" . ($rows - 1) . "A" : ""), "\e[J";
      print $tty join("\n", map { row($_, defined $pick && $_ == $pick ? 2 : 3) } 0 .. $#items), "\n\e[?25h";
      system "stty $saved </dev/tty";
      print encode("UTF-8", $items[$pick][0]) if defined $pick;
      exit 0;
    };
    $SIG{INT} = $SIG{TERM} = $SIG{HUP} = sub { $done->(undef) };
    system "stty -icanon -echo min 1 time 0 </dev/tty";
    print $tty "\e[?25l";
    my $draw = sub {
      my $first = shift;
      print $tty "\r", ($rows > 1 ? "\e[" . ($rows - 1) . "A" : "") unless $first;
      print $tty join("\n", (map { row($_, $_ == $cur ? 1 : 0) . "\e[K" } 0 .. $#items), $help . "\e[K");
    };
    print $tty "\n";                            # a line between the reply and the list
    $draw->(1);
    my $rin = "";
    vec($rin, fileno($keys), 1) = 1;
    while (1) {
      my $key;
      sysread($keys, $key, 1) or $done->(undef);
      if ($key eq "\e") {
        if (select(my $r = $rin, undef, undef, 0.05) > 0) { sysread($keys, my $more, 2); $key .= $more }
      }
      if ($key =~ /^\e[\[O]A$/ || $key eq "k" || $key eq "\x10") { $cur = ($cur - 1) % @items }
      elsif ($key =~ /^\e[\[O]B$/ || $key eq "j" || $key eq "\x0e" || $key eq "\t") { $cur = ($cur + 1) % @items }
      elsif ($key eq "\r" || $key eq "\n") { $done->($cur) }
      elsif ($key =~ /^[1-9]$/ && $key <= @items) { $done->($key - 1) }
      elsif ($key eq "\e" || $key eq "q" || $key eq "\x03" || $key eq "\x04") { $done->(undef) }
      else { next }
      $draw->(0);
    }
  ' "$1"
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

if [ -n "${BASH_VERSION:-}" ]; then
  _kit_ask_next() { # keeps $?, which the prompt shows
    local rc=$? f="${XDG_STATE_HOME:-$HOME/.local/state}/sashko-bash/ask/next"
    if [ -f "$f" ]; then history -s -- "$(cat "$f")"; command rm -f "$f"; fi
    return $rc
  }
  case ";${PROMPT_COMMAND:-};" in
    *";_kit_ask_next;"*) ;;
    *) PROMPT_COMMAND="_kit_ask_next${PROMPT_COMMAND:+;$PROMPT_COMMAND}" ;;
  esac
fi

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
