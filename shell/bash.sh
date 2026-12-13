# Bash setup, identical on every machine (installed by sashko-bash). Sourced from ~/.bashrc.
#
# zsh is the main shell. Where bash is the login shell, a terminal login
# hands over to zsh. Scripts, `ssh host cmd`, a plain `bash` and AI agents stay in bash.
# To stay in bash for one login:  ssh -t <host> NO_ZSH=1 bash -l

case $- in *i*) ;; *) return ;; esac

if shopt -q login_shell && [ -t 0 ] && [ -t 1 ] && [ -z "${NO_ZSH:-}${CLAUDECODE:-}" ]; then
  # In a dev container a rebuild removes apt packages. List the ones to put back in
  # ~/.config/shell/apt-packages.
  if ! command -v zsh >/dev/null && [ -s ~/.config/shell/apt-packages ] && sudo -n true 2>/dev/null; then
    pkgs=$(tr '\n' ' ' <~/.config/shell/apt-packages)
    echo "Container was rebuilt; reinstalling $pkgs(about 30 seconds)..."
    sudo apt-get -qq update >/dev/null &&
      sudo DEBIAN_FRONTEND=noninteractive apt-get -qq install -y $pkgs >/dev/null
    unset pkgs
  fi
  if command -v zsh >/dev/null; then
    SHELL=$(command -v zsh)
    export SHELL
    exec zsh -l
  fi
fi

# A terminal this machine has no description of (Ghostty over SSH, for one) breaks colours and keys.
case "${TERM:-dumb}" in
  dumb | linux | xterm | xterm-256color) ;;
  *) infocmp "$TERM" >/dev/null 2>&1 || export TERM=xterm-256color ;;
esac

# Still in bash: same aliases, prompt, fzf keys, z and direnv as in zsh.
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) PATH="$HOME/.local/bin:$PATH" ;; esac
[ "${HISTSIZE:-0}" -ge 100000 ] 2>/dev/null || { HISTSIZE=100000; HISTFILESIZE=100000; }
. ~/.config/shell/common.sh
if command -v fzf >/dev/null; then
  if fzf --bash >/dev/null 2>&1; then
    eval "$(fzf --bash)"
  elif [ -f /usr/share/doc/fzf/examples/key-bindings.bash ]; then
    . /usr/share/doc/fzf/examples/key-bindings.bash
  fi
fi
if command -v zoxide >/dev/null; then eval "$(zoxide init bash)"; fi
if command -v direnv >/dev/null; then eval "$(direnv hook bash)"; fi
if command -v starship >/dev/null; then eval "$(starship init bash)"; fi
