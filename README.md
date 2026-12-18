# sashko-bash

**A simpler shell, and AI for your SSH.**

- **Short commands** for the long ones you can never remember: `dcupd`, `glog`, `listening`.
- **A few basic tools**, installed and set up for you: files, search, git, Docker.
- **AI about any output.** Put `| ask` after a command, on your laptop or on a server over SSH.
- **One word to remember.** `sashko` opens the menu of all of it.

```bash
curl -fsSL https://raw.githubusercontent.com/strtp-org/sashko-bash/main/get.sh | bash
```

Or with [Homebrew](https://brew.sh):

```bash
brew install strtp-org/tap/sashko-bash && sashko-bash
```

The same on macOS and Linux, in zsh and bash. It asks before it changes anything, and one command
undoes it.

![A simpler shell, and AI for your SSH. An SSH command that sends a server's log to ask, and the answer; a table of long commands and the short ones that replace them; and the sashko menu](docs/overview.png)

[Short commands](#short-commands-for-long-ones) · [AI for your SSH](#ai-for-your-ssh) ·
[The menu](#one-word-to-remember-sashko) · [Basic tools](#basic-tools-ready-to-use) ·
[Install](#install) · [All commands](#all-commands) · [Make it yours](#make-it-yours) ·
[Undo](#undo) · [Good to know](#good-to-know)

## Short commands for long ones

| Instead of | Type |
|---|---|
| `docker logs -f --tail 100 web` | `dlog web` |
| `docker exec -it web sh` | `dsh web` |
| `docker compose up -d` | `dcupd` |
| `git log --oneline --decorate --graph` | `glog` |
| `git commit --message "fix the door"` | `gcmsg "fix the door"` |
| `tmux new-session -A -s work` | `tm work` |
| `sudo lsof -i -P -n \| grep LISTEN` | `listening` |
| `cd ~/code/clients/weather` | `z weather` |

You don't have to learn them first. When you type a long command that has a short alias, the kit tells
you. Some of them also help you choose:

- **`proj`** lists your git projects; pick one and you are in its folder.
- **`dsh`** lists the running containers; pick one and you have a shell in it. **`dlog`** does the
  same for logs.
- **`tm work`** opens the tmux session "work", or creates it. `tm` alone lets you pick.
- **`y`** opens a file manager with previews. When you quit, you are in the folder you were looking at.
- **`z web`** jumps to a folder you have been in before, by part of its name.

`proj`, `dsh` and `dlog` also take part of a name, such as `dsh web`, and skip the list when only one
matches.

## AI for your SSH

Put `| ask` and a question after any command. The AI reads what came back and answers.

**From your laptop, about a server.** The server needs nothing new, not even this kit:

```bash
ssh garden tail -50 app.log | ask what went wrong
```

```bash
ssh garden df -h | ask is any disk getting full
```

**Inside an SSH session.** Connect like this, and the [Ollama](https://ollama.com) on your laptop also
answers on the server. It needs the kit on both, and no AI on the server:

```bash
ssh -R 11434:localhost:11434 garden
```

![On the laptop, an ssh command with -R. On the server, ask explains a log and says whether the disk is full, answered by the laptop's model](docs/ssh.png)

To have it every time, add it to `~/.ssh/config` on your laptop. Then plain `ssh garden` is enough:

```
Host garden
  RemoteForward 11434 localhost:11434
```

Do this only with servers you trust: while you are connected, other users of that server can use your
Ollama too. If SSH says the forwarding failed, the server has an Ollama of its own, or you are already
connected from another window.

### Use your Claude

With a Claude subscription, `ask` can answer through [Claude Code](https://claude.com/claude-code),
on your laptop or on a server. Run these three where you want to ask, one after another:

```bash
curl -fsSL https://claude.ai/install.sh | bash
```

```bash
claude auth login
```

```bash
ask --use claude
```

The first installs Claude Code in `~/.local/bin`, without sudo. The second signs in: on a server, open
the link it shows on your own computer, sign in there, and paste the code back. With an API key from the
Anthropic Console instead of a subscription, use `claude auth login --console`. The third makes Claude
the one who answers. Then:

```bash
df -h | ask is any disk getting full
```

`ask --use claude` on a machine without Claude Code prints these same steps.

### Who answers

| Type | What it does |
|---|---|
| `ask how do I unpack a tar.gz` | A short answer, then the commands to run next: ↑↓ picks one, Enter puts it on your prompt |
| `docker logs web 2>&1 \| ask why does it restart` | About the text you pipe in. `2>&1` adds the error messages |
| `ask and how do I stop it` | A follow-up: `ask` remembers your last questions and its answers for an hour |
| `ask --new` | Start a new conversation |
| `ask --context off` | Keep your recent commands here. By default the last 12 go along, so the AI knows what you just did |
| `ask --use` | Choose who answers |
| `models` | Your Ollama models: chat, download, free memory, delete |
| `agents` | Pick an installed coding agent, such as Claude Code or Codex, and open it in this folder |

Answers fit your window, and lines break between words. Under the reply come up to four commands
to run next, filled in with the names and paths from what you did. Choose one with ↑↓ or its number,
and Enter puts it on your prompt to check or change before you run it. Esc closes the list. In bash,
↑ brings the chosen command back. Sent to a file or another command, the answer stays as it came.

The AI sees the commands you ran, not what they printed. When it needs the output, it suggests the
command with `| ask` after it.

When no answer comes, `ask` says why and ends with an error status, so scripts can rely on it:
Ollama not running, a model that is not there, a connection that broke off, an empty answer, or an
AI tool that is not signed in. The same goes for downloading, freeing and deleting in `models`.

`ask` uses what you already have: a model in Ollama, or Claude Code, Codex or Gemini CLI with the
account they are signed in to. The kit asks for no keys and stores none. The first time, you choose
who answers, and nothing is sent before that.

With Ollama, your text stays on your own machines. The other three send it to Anthropic, OpenAI
or Google, with your recent commands and the conversation so far. Before that, `ask` hides what looks
like a password or a key. It can't recognise every kind, so look at what you pipe in.

Ollama can also run on another computer in your network. Put its address in `~/.zshrc.local`:

```sh
export OLLAMA_HOST=http://192.168.1.20:11434
```

## One word to remember: `sashko`

![The sashko menu, with a search field and a list of commands](docs/menu.png)

Type a few letters to search. Enter puts the command on your prompt, where you can finish it before
you run it. It lists only what works on the machine you are on.

| Type | What it does |
|---|---|
| `sashko` | The menu |
| `sashko git` | Lists the commands that match a word |
| `sashko start` | The tour: what to try first, then every command explained |
| `sashko all` | Lists everything with explanations |

`helpme` does the same, if that is easier to remember.

![One page of the tour, with the file, keyboard and git commands explained](docs/tour.png)

## Basic tools, ready to use

The kit installs a small set of [programs](#the-programs) and sets them up to work together.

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

### A prompt that tells you where you are

![A prompt with the folder and git branch, a file list with icons, and a coloured git diff](docs/prompt.png)

It shows the system, user, folder, git branch and state, the language version of the project, and the
time. Over SSH it adds the server's name, so you always know which machine you are typing on. The git and language sections appear only in folders that have them, and after a failed command
the arrow turns red.

### A welcome screen on your servers

![The welcome screen: the server's name and kind, uptime, CPU, memory and disk, addresses, Docker, and the updates and restart it waits for](docs/welcome-server.png)

When you log in over SSH, you see which machine this is and what it needs, instead of the
system's long message:

- **What it is:** the name, a role you set (production in red, staging, development, test), a note of
  your own, and the kind of machine: a VM on Google Cloud with its machine type and zone, a Docker
  container and its memory limit, or the hardware it runs on.
- **What it has:** uptime, CPU load, memory and disks as bars, its addresses and Tailscale address,
  and the Docker containers that run, are unhealthy or keep restarting. On a Mac, whether the
  [Sashko](https://sashko.strtp.org) app is installed: a terminal app with Docker, Cloudflare,
  Tailscale and Dokploy support.
- **What it needs:** updates waiting and how many are for security, a restart after a new kernel,
  a new Ubuntu release, failed services, a newer sashko-bash, and an Oh My Zsh update (instead of
  its own reminder at login), each with the command that does it.

In the [Sashko](https://sashko.strtp.org) app these commands are links, and so are the commands
in the tour (`sashko start`): click one and it runs in the same tab. A command that still needs a
name, like `dlo <name>`, is typed for you to finish. Sashko asks first for one that uses sudo or
can lose data. Sashko says it is there with `LC_TERMINAL=Sashko`, which SSH servers accept by
default (`AcceptEnv LANG LC_*`); other terminals see plain text.

It takes about a fifth of a second. The slow checks run in the background and show at the next
login. It appears once per login: not in `ssh host command`, not again in tmux or after `reload`.

```bash
welcome role production                       # mark the machine; the name turns red
welcome note "Billing API, EU customers"      # a line of your own under the name
welcome off                                   # don't show it by itself; `welcome` still shows it
welcome always                                # also in every new terminal on your own computer
```

### 15 themes for all tools together

![The theme menu, with a preview of each theme](docs/themes.png)

`theme` opens a menu with a preview, and `theme nord` switches directly. One choice recolours the
prompt, the lists, `bat`, git diffs, `btop` and Ghostty.

- **Dark:** gruvbox (the default), catppuccin, tokyonight, dracula, nord, onedark, rosepine,
  everforest, kanagawa, solarized, monokai, github
- **Light:** catppuccin-latte, solarized-light, github-light

Your terminal's own background does not change, except in Ghostty. Choose the matching theme in its
settings; `theme` tells you the name.

### The same on every machine

The kit works the same on a Mac and on Linux, with Intel and ARM processors. Where bash is the login
shell, a login hands over to zsh, so you don't have to change your login shell. Scripts and
`ssh host command` still run in bash.

## Install

One command, the same on macOS and Linux. Type it again later to update.

```bash
curl -fsSL https://raw.githubusercontent.com/strtp-org/sashko-bash/main/get.sh | bash
```

On a Linux that has `wget` but not `curl`:

```bash
wget -qO- https://raw.githubusercontent.com/strtp-org/sashko-bash/main/get.sh | bash
```

It puts the kit in `~/sashko-bash` and starts the installer. To read it first, see [get.sh](get.sh),
or clone the repository and run `install.sh` yourself:

```bash
git clone https://github.com/strtp-org/sashko-bash.git ~/sashko-bash && ~/sashko-bash/install.sh
```

### With Homebrew

```bash
brew install strtp-org/tap/sashko-bash && sashko-bash
```

Homebrew installs the kit and the programs it uses. Homebrew may not change files in your home
folder, so the second command does that: it is the same installer, with the same questions and backup.

| Type | What it does |
|---|---|
| `sashko-bash` | The installer, with its questions |
| `sashko-bash --yes` | The same without questions. Run it after `brew upgrade sashko-bash` |
| `sashko-bash restore` | Puts your files back as they were before |

### Without Homebrew

**On a Mac**, the programs come from [Homebrew](https://brew.sh), so install that first. **On Linux**
they go in `~/.local/bin`, and need no password. On a Linux without `apt`, such as Fedora, install
`zsh`, `git` and `curl` yourself first.

The installer explains each step and asks before it changes anything:

1. **A few questions**, answered with the arrow keys: whether your font has icons (if not, it can
   install one), which colours you like, whether to install the programs, and which of your own
   settings to keep.
2. **Your OK.** You see what will change and can list every file. Nothing in your setup is replaced
   before you say yes. On a new Ubuntu it first asks to install `zsh`, `git`, `curl`, `unzip` and
   `tmux` with `sudo`.
3. **The install**, with a backup of every file it changes.
4. **A tour** that explains every command, a page at a time. `sashko start` shows it again.

Terminals that were already open keep the old setup. Open a new one, or type `exec zsh`.

### The icon font

The prompt shows small icons, which need a [Nerd Font](https://www.nerdfonts.com) in the terminal
of the computer you sit at. When the installer asks and you see boxes instead of icons, it offers to
install the JetBrainsMono Nerd Font there:

- **On a Mac** it comes from Homebrew. Ghostty uses it by itself; in other terminals, choose
  "JetBrainsMono Nerd Font" in the settings.
- **On a Linux desktop**, such as Ubuntu, it goes in `~/.local/share/fonts`, for your user only,
  pinned and checked like the programs. GNOME Terminal and Ptyxis are switched to it, at the size
  you had; `restore.sh` puts your old font back.

Servers get no font: over SSH, the icons come from the font of the computer in front of you. To
install it without the questions, or later:

```bash
~/sashko-bash/install.sh --font
```

Without the font, answer "No pictures", or type `icons off` later. The prompt then shows the same
information without them.

### Servers and scripts

With an option, or without a terminal, the installer asks nothing. This installs everything:

```bash
curl -fsSL https://raw.githubusercontent.com/strtp-org/sashko-bash/main/get.sh | bash -s -- --tools
```

| Option | What it does |
|---|---|
| `--yes` | Installs the kit and lists the programs that are missing |
| `--tools` | Installs the missing programs too, and on a computer with a screen the icon font |
| `--font` | Installs the icon font, on a Mac or a Linux desktop; servers are skipped |
| `--dry-run` | Shows what would change; add `--tools` to include the programs |

### Update

```bash
sashko update
```

It updates the kit from the copy it was installed from, and the programs it installed. The welcome
screen says when there is a newer version, after checking once a day. The install line works too:

```bash
curl -fsSL https://raw.githubusercontent.com/strtp-org/sashko-bash/main/get.sh | bash
```

Your theme, your icon choice and `~/.zshrc.local` stay as they are.

## All commands

`sashko` shows the ones that work on your machine. Docker commands, for example, appear only where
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
| `sashko [word]` | The menu of all commands; add a word to list the matches |
| `sashko start` | A tour of everything in the kit |
| `sashko update` | Update the kit, and the programs it installed |
| `helpme` / `help` | The same as sashko |
| `theme [name]` | Switch the colours of all tools; without a name, a menu with a preview |
| `icons [on/off]` | Prompt with or without icons, for fonts that lack them |
| `welcome` | This machine at a glance: what it is, its resources, updates and problems |
| `welcome on/always/off` | Show it at SSH logins (the default), in every terminal, or never |
| `welcome role <role>` | Mark this machine production, staging, development or test |
| `welcome note <text>` | A line of your own under the machine's name |

**AI**

| Type | What it does |
|---|---|
| `ask <question>` | A short answer, then commands to pick with ↑↓: Enter puts one on your prompt |
| `ask` | Type the question on a line of its own, where ' and " are safe |
| `ask --new` | Start a new conversation: `ask` remembers the last questions for an hour |
| `ask --context off` | Keep your recent commands here; by default they go along |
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
| [gum](https://github.com/charmbracelet/gum) | The `sashko` menu |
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

**Your own commands** can appear in the `sashko` menu. Put a line like this above an alias in `~/.zshrc.local`:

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
| `shell/` | Aliases, the `sashko` menu, `theme`, the AI commands, the bash setup, and one file per theme |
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
