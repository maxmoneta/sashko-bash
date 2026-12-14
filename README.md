# sashko-bash

A ready-made terminal setup for macOS and Linux, on your laptop and on your servers. You get a
clear prompt, searchable lists behind Tab and Ctrl-R, 15 colour themes that apply to every tool at
once, AI from your prompt, and `helpme`, a menu of commands for when you forget one.

zsh is the main shell. Bash gets the same prompt, commands and colours.

```bash
curl -fsSL https://raw.githubusercontent.com/maxmoneta/sashko-bash/main/get.sh | bash
```

![What the kit does: a prompt labelled with user, folder, git branch, language and time; the helpme menu; ask explaining why a container stops; Ctrl-R searching the history; and the prompt in five themes](docs/overview.png)

[Install](#install) · [What you get](#what-you-get) · [All commands](#all-commands) ·
[Make it yours](#make-it-yours) · [Undo](#undo) · [Good to know](#good-to-know)

## Install

One command, the same on macOS and Linux. Type it again later to update.

```bash
curl -fsSL https://raw.githubusercontent.com/maxmoneta/sashko-bash/main/get.sh | bash
```

On a Linux that has `wget` but not `curl`:

```bash
wget -qO- https://raw.githubusercontent.com/maxmoneta/sashko-bash/main/get.sh | bash
```

It puts the kit in `~/sashko-bash` and starts the installer. To read it first, see [get.sh](get.sh),
or clone the repository and run `install.sh` yourself:

```bash
git clone https://github.com/maxmoneta/sashko-bash.git ~/sashko-bash && ~/sashko-bash/install.sh
```

**On a Mac**, the programs come from [Homebrew](https://brew.sh), so install that first. **On Linux**
they go in `~/.local/bin`, and need no password. On a Linux
without `apt`, such as Fedora, install `zsh`, `git` and `curl` yourself first.

The installer explains each step and asks before it changes anything:

1. **A few questions**, answered with the arrow keys: whether your font has icons, which colours you
   like, whether to install the programs, and which of your own settings to keep.
2. **Your OK.** You see what will change and can list every file. Nothing in your setup is replaced
   before you say yes. On a new Ubuntu it first asks to install `zsh`, `git`, `curl`, `unzip` and
   `tmux` with `sudo`.
3. **The install**, with a backup of every file it changes.
4. **A tour** that explains every command, a page at a time. `helpme start` shows it again.

Terminals that were already open keep the old setup. Open a new one, or type `exec zsh`.

### The icon font

The prompt shows small icons, which need a [Nerd Font](https://www.nerdfonts.com). Install it on the
computer you sit at, not on servers, and choose "JetBrainsMono Nerd Font" in your terminal's settings:

```bash
brew install --cask font-jetbrains-mono-nerd-font
```

Without the font, answer "No" when the installer asks about icons, or type `icons off` later. The
prompt then shows the same information without them.

### Servers and scripts

With an option, or without a terminal, the installer asks nothing. This installs everything:

```bash
curl -fsSL https://raw.githubusercontent.com/maxmoneta/sashko-bash/main/get.sh | bash -s -- --tools
```

| Option | What it does |
|---|---|
| `--yes` | Installs the kit and lists the programs that are missing |
| `--tools` | Installs the missing programs too |
| `--dry-run` | Shows what would change; add `--tools` to include the programs |

### Update

```bash
curl -fsSL https://raw.githubusercontent.com/maxmoneta/sashko-bash/main/get.sh | bash
```

Your theme, your icon choice and `~/.zshrc.local` stay as they are.

## What you get

### A menu of commands: `helpme`

![The helpme menu, with a search field and a list of commands](docs/helpme.png)

Type a few letters to search. Enter puts the command on your prompt, where you can finish it before
you run it. It lists only what works on the machine you are on.

| Type | What it does |
|---|---|
| `helpme` | The menu |
| `helpme git` | Lists the commands that match a word |
| `helpme start` | The tour: what to try first, then every command explained |
| `helpme all` | Lists everything with explanations |

`sashko` is a second name for `helpme`, so `sashko start` and `sashko git` work too.

![One page of the tour, with the file, keyboard and git commands explained](docs/tour.png)

### AI from your prompt

| Type | What it does |
|---|---|
| `ask how do I unpack a tar.gz` | One question, one answer |
| `docker logs web 2>&1 \| ask why does it restart` | The same, about the text you pipe in |
| `ask --use` | Choose who answers |
| `models` | Your [Ollama](https://ollama.com) models: chat, download, free memory, delete |
| `agents` | Pick an installed coding agent, such as Claude Code or Codex, and open it in this folder |

`ask` uses what you already have: a local Ollama model, or Claude Code, Codex or Gemini CLI with the
account they are signed in to. The kit asks for no keys and stores none. The first time, you choose
who answers, and nothing is sent before that.

A local Ollama model keeps your question on your machine. The other three send it to Anthropic, OpenAI
or Google. Before that, `ask` hides what looks like a password or a key. It can't recognise every kind,
so look at what you pipe in.

Ollama can also run on another computer. Put its address in `~/.zshrc.local`:

```sh
export OLLAMA_HOST=http://192.168.1.20:11434
```

### A prompt that tells you where you are

![A prompt with the folder and git branch, a file list with icons, and a coloured git diff](docs/prompt.png)

It shows the system, user, folder, git branch and state, the language version of the project, and the
time. The git and language sections appear only in folders that have them, and after a failed command
the arrow turns red.

### Lists instead of guessing

![Tab after cd shows a list of folders, with a preview of the selected one](docs/tab.png)

| Key | What it does |
|---|---|
| Tab | Searchable list of completions, with a preview of folders and files |
| Ctrl-R | Search every command you have typed |
| Ctrl-T | Pick a file and put its path on the prompt |
| Alt-C | Pick a folder and go there |
| Right arrow | Accept the grey suggestion that appears while you type |

Commands are coloured as you type, so a mistyped name is visible before you press Enter. When you
type something that has a shorter alias, the kit tells you.

### 15 themes for all tools together

![The theme menu, with a preview of each theme](docs/themes.png)

`theme` opens a menu with a preview, and `theme nord` switches directly. One choice recolours the
prompt, the lists, `bat`, git diffs, `btop` and Ghostty.

- **Dark:** gruvbox (the default), catppuccin, tokyonight, dracula, nord, onedark, rosepine,
  everforest, kanagawa, solarized, monokai, github
- **Light:** catppuccin-latte, solarized-light, github-light

Your terminal's own background does not change, except in Ghostty. Choose the matching theme in its
settings; `theme` tells you the name.

### Shortcuts for daily work

- **`proj`** lists your git projects; pick one and you are in its folder.
- **`dsh`** lists the running containers; pick one and you have a shell in it. **`dlog`** does the
  same for logs.
- **`tm work`** opens the tmux session "work", or creates it. `tm` alone lets you pick.
- **`y`** opens a file manager with previews. When you quit, you are in the folder you were looking at.
- **`z web`** jumps to a folder you have been in before, by part of its name.

`proj`, `dsh` and `dlog` also take part of a name, such as `dsh web`, and skip the list when only one
matches.

### The same on every machine

The kit works the same on a Mac and on Linux, with Intel and ARM processors. Where bash is the login
shell, a login hands over to zsh, so you don't have to change your login shell. Scripts and
`ssh host command` still run in bash.

## All commands

`helpme` shows the ones that work on your machine. Docker commands, for example, appear only where
Docker is installed. The installer doesn't install `ncdu`, `mc`, `htop`, `lazydocker`, `sshm`, Ollama
or the coding agents; they are listed if you have them.

**Files**

| Type | What it does |
|---|---|
| `li` | Long listing with icons |
| `lt` | Tree view, two levels deep |
| `..` / `...` | Go up one / two folders |
| `z <name>` | Jump to a folder you've been in before |
| `zi` | Pick a visited folder from a list |
| `bat <file>` | Show a file with syntax highlighting |
| `fd <name>` | Find files by name |
| `rg <text>` | Search for text inside files |
| `ncdu` | See what's using disk space |
| `y` | File manager with previews; quitting takes you to its folder |
| `mc` | Two-pane file manager |
| `proj [name]` | Pick one of your git projects and go there |

**Git**

| Type | What it does |
|---|---|
| `gst` | Git status |
| `ga` / `gaa` | Add a file / add everything |
| `gcmsg "msg"` | Commit with a message |
| `gp` / `gl` | Push / pull |
| `gsw` / `gcb` | Switch branch / create a new branch |
| `gd` | Show unstaged changes (n / N: next / previous file) |
| `glog` | History as a compact graph |
| `lazygit` | Full-screen git UI |

**Docker**

| Type | What it does |
|---|---|
| `dps` / `dpsa` | Running / all containers |
| `dlo <name>` | Container logs |
| `dxcit <name> sh` | Open a shell inside a container |
| `dsh [name]` | Pick a running container and open a shell in it |
| `dlog [name]` | Pick a running container and follow its logs |
| `dsts` | Live CPU and memory per container |
| `dcup` / `dcupd` / `dcdn` | Compose up / up in background / down |
| `dclf` | Follow compose logs |
| `lazydocker` | Full-screen Docker UI |

**System**

| Type | What it does |
|---|---|
| `btop` | System monitor: CPU, memory, disks, network |
| `htop` | Process list you can sort and kill from |
| `tmux` | Sessions that keep running after you disconnect |
| `tm [name]` | Open a tmux session, or create it; without a name, pick one |
| `sshm` | Pick an SSH host from a list |

**Network**

| Type | What it does |
|---|---|
| `myip` | This machine's public IP |
| `listening` | Open ports and the process behind each |

**Secrets**

| Type | What it does |
|---|---|
| `genkey [bytes]` | Random URL-safe key (default 32 bytes) |
| `genbase64` | Random 32-byte key, base64-encoded |
| `genpass [bytes]` | Same as genkey |

**Shell**

| Type | What it does |
|---|---|
| `tldr <command>` | Short examples for a command |
| `reload` | Reload the shell after editing its config |
| `venv` | Activate ./.venv in the current folder |
| `sashko` / `help` | Same as helpme, for example: sashko start |
| `helpme [word]` | Find a command; add a word to list the matches |
| `helpme start` | A tour of everything in the kit |
| `theme [name]` | Switch the colours of all tools; without a name, a menu with a preview |
| `icons [on/off]` | Prompt with or without icons, for fonts that lack them |

**AI**

| Type | What it does |
|---|---|
| `ask <question>` | Answer a question; piped text goes along with it |
| `ask` | Type the question on a line of its own, where ' and " are safe |
| `ask --use` | Choose who answers: an Ollama model, Claude, Codex or Gemini |
| `models` | Ollama models: chat, download, free memory, delete |
| `agents [name]` | Pick an installed coding agent and open it in this folder |
| `ollama run <model>` | Chat with a local model |
| `ollama ps` | Models in memory now |
| `claude` | Claude Code, a coding agent |
| `claude -c` | Continue your last Claude Code conversation in this folder |
| `codex` | Codex, OpenAI's coding agent |
| `codex resume` | Continue an earlier Codex conversation |
| `gemini` | Gemini CLI, Google's coding agent |
| `opencode` | OpenCode, a coding agent for many models |
| `aider` | Aider, pair programming that commits to git |

## The programs

The kit works without them, with fewer features. The installer offers the ones you don't have:

| Program | What the kit uses it for |
|---|---|
| [starship](https://starship.rs) | Draws the prompt |
| [fzf](https://github.com/junegunn/fzf) | The searchable lists |
| [zoxide](https://github.com/ajeetdsouza/zoxide) | `z`: jump to a folder you have been in |
| [eza](https://github.com/eza-community/eza) | `li` and `lt`: file lists with icons |
| [bat](https://github.com/sharkdp/bat) | Shows files with colours |
| [fd](https://github.com/sharkdp/fd) | Finds files by name |
| [ripgrep](https://github.com/BurntSushi/ripgrep) | `rg`: searches the text inside files |
| [direnv](https://direnv.net) | Settings that load when you enter a folder |
| [atuin](https://atuin.sh) | Ctrl-R: searches your command history |
| [delta](https://github.com/dandavison/delta) | Readable git diffs |
| [gum](https://github.com/charmbracelet/gum) | The `helpme` menu |
| [tealdeer](https://github.com/tealdeer-rs/tealdeer) | `tldr`: short examples for any command |
| [yazi](https://yazi-rs.github.io) | `y`: file manager with previews |
| [btop](https://github.com/aristocratos/btop) | Shows what uses CPU and memory |
| [lazygit](https://github.com/jesseduffield/lazygit) | Full-screen git |
| [jq](https://jqlang.org) | `ask` and `models`: reads Ollama's answers |
| [tmux](https://github.com/tmux/tmux) | `tm`: sessions that survive a disconnect |

**On Linux** they go in `~/.local/bin`, for your user only, without `sudo`. Each is pinned to one
release, and the download is checked against the SHA-256 in [`tools.txt`](tools.txt). tmux is the
exception: it comes from your system.

**On macOS** they come from [Homebrew](https://brew.sh), which may also update programs you already
have.

Programs you already have are left alone, except an fzf older than 0.48, which gets a newer copy
beside it. The zsh plugins are pinned to exact commits in [`plugins.txt`](plugins.txt).

## Make it yours

**Your own settings** go in `~/.zshrc.local`. The kit loads it on every start, and updates never
change it.

**Your own commands** can appear in `helpme`. Put a line like this above an alias in `~/.zshrc.local`:

```sh
# helpme: Work | deploy | deploy the current branch
alias deploy='./scripts/deploy.sh'
```

**Where `proj` looks** is your home folder, five levels deep. To narrow it, add
`KIT_PROJECTS="$HOME/code"` to `~/.zshrc.local`.

**Your own theme:** copy a file in `shell/themes/`, give it a new name, change the colours and run
the installer. `theme` then lists it.

## Undo

```bash
~/sashko-bash/restore.sh
```

This undoes the last install: your old files come back, and the ones the kit added move to the backup
folder. Every install has its own backup in `~/.config/shell-backups/`; give `restore.sh` a folder
there to undo that one. Command history and the programs' caches stay, and so does anything installed
with `apt` or Homebrew.

## Good to know

- **Your old `~/.zshrc` is replaced.** The installer offers to move its aliases, exports and `PATH`
  lines to `~/.zshrc.local`. Longer pieces, such as functions, stay in the backup for you to copy.
- **Your command history stays on the machine.** atuin can sync it, but that needs an account and is
  off.
- **`myip`** asks the website ifconfig.me for your address.
- **Passwords in history:** atuin does not save commands that look like they hold a password or token.
  zsh's own `~/.zsh_history` has no such filter. Type a space before a command to keep it out of both.
- **Docker with `sudo`:** where Docker refuses your user, `dsh` and `dlog` go through `sudo`, but only
  if it asks for no password.
- **Ghostty over SSH:** many servers don't know its terminal type, which breaks colours and keys. The
  kit falls back to `xterm-256color` there.

Used every day on macOS 27 and on Ubuntu 24.04 and 26.04. The install is also tested on Debian 12 and
Fedora 41.

## What is in this repository

| Path | Contents |
|---|---|
| `get.sh` | What the one-line install runs: downloads or updates the kit, then starts the installer |
| `install.sh`, `guide.sh` | The installer, and the questions and explanations it shows |
| `restore.sh` | Undoes an install |
| `zsh/zshrc` | Becomes `~/.zshrc`: plugins, completion, history |
| `shell/` | Aliases, `helpme`, `theme`, the AI commands, the bash setup, and one file per theme |
| `prompt/` | The prompt, with icons and without |
| `config/` | Settings for Ghostty, git (delta) and atuin |
| `plugins.txt`, `tools.txt` | The pinned zsh plugins and Linux programs |

## Thanks

The kit puts together the work of others: [Oh My Zsh](https://ohmyz.sh), [Starship](https://starship.rs)
and its Gruvbox Rainbow preset,
[zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions),
[zsh-syntax-highlighting](https://github.com/zsh-users/zsh-syntax-highlighting),
[zsh-completions](https://github.com/zsh-users/zsh-completions),
[fzf-tab](https://github.com/Aloxaf/fzf-tab),
[you-should-use](https://github.com/MichaelAquilina/zsh-you-should-use), the programs above, and the
authors of the colour themes.

## License

[MIT](LICENSE)
