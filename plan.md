# cheddar: plan

One script sets up a new Mac for a friend. Homebrew manages all apps and tools,
also git, zsh and bash. Configs follow the XDG base directories, so `~` stays clean.
The friend runs one command, answers the password prompts, and logs in to Tailscale
at the end. Finder and System Settings stay his own, with two exceptions: Touch ID
for `sudo`, and screenshots to the clipboard.

## How the friend runs it

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/bfeitknecht/cheddar/master/install.sh)"
```

This is the same pattern Homebrew uses:

- The script runs only after the full download. A broken connection cannot run half a script.
- `sudo` and the Homebrew installer can read the keyboard (stdin is not the pipe).

## What the script does, in order

Each step prints a header like `==> [3/12] Homebrew`, then every command
before it runs (`+ brew install …`). A full log goes to
`~/.local/state/cheddar/install.log`. The script is safe to run again: each step
checks first and skips what is done. Existing files are never overwritten: the
script moves them to `<file>.backup-<date>` first.

| #   | Step                     | Detail                                                                                                           |
| --- | ------------------------ | ---------------------------------------------------------------------------------------------------------------- |
| 1   | Preflight                | Check macOS and Apple Silicon. Ask for the password once (`sudo -v`) and keep it alive while the script runs.    |
| 2   | Xcode Command Line Tools | Through `softwareupdate`, as Homebrew does: no dialog. Fallback: `xcode-select --install` and wait.              |
| 3   | Homebrew                 | Run the official installer.                                                                                      |
| 4   | XDG base                 | Write `~/.zshenv` (see below). Create `~/.config`, `~/.local/share`, `~/.local/state`, `~/.cache`.               |
| 5   | Brewfile                 | Write `~/.config/homebrew/Brewfile`. Run `brew bundle --global` (it finds that path through `XDG_CONFIG_HOME`).  |
| 6   | Login shell              | Homebrew zsh: add `/opt/homebrew/bin/zsh` to `/etc/shells`, run `chsh -s /opt/homebrew/bin/zsh`.             |
| 7   | zsh + Zim + starship     | Write `~/.config/zsh/.zprofile`, `.zshrc`, `zimrc`. Starship with its default look (no config file).             |
| 8   | git                      | Write `~/.config/git/config` (delta as pager) and `~/.config/git/ignore`. Ask for his name and email.            |
| 9   | Neovim + LazyVim         | Clone the LazyVim starter into `~/.config/nvim` and remove its `.git`. The first `nvim` start installs plugins.  |
| 10  | App configs              | Ghostty, Vorssaint, `tldr --update`, `AGENTS.md` for AI agents (linked for Claude Code, Codex, OpenCode).       |
| 11  | macOS (two settings)     | Touch ID for `sudo`: `/etc/pam.d/sudo_local` (survives macOS updates). Screenshots to the clipboard.             |
| 12  | Summary                  | Open Tailscale, OrbStack, Vorssaint, Ghostty. Print the manual steps that are left.                              |

## XDG: what goes where

zsh reads `~/.zshenv` before anything else. That file is the one dotfile left in `~`.
It sets the base directories and moves zsh into `~/.config/zsh`:

```sh
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_STATE_HOME="$HOME/.local/state"
export XDG_CACHE_HOME="$HOME/.cache"
export ZDOTDIR="$XDG_CONFIG_HOME/zsh"
```

| Would clutter `~`     | Goes to                        | How                                                        |
| --------------------- | ------------------------------ | ---------------------------------------------------------- |
| `.zshrc`, `.zprofile` | `~/.config/zsh/`               | `ZDOTDIR`                                                  |
| `.zsh_history`        | `~/.local/state/zsh/history`   | `HISTFILE` in `.zshrc`                                     |
| `.zcompdump`          | `~/.cache/zsh/zcompdump`       | `zstyle ':zim:completion' dumpfile`                        |
| `.zim/`               | `~/.local/share/zim`           | `ZIM_HOME`                                                 |
| `.zsh_sessions/`      | (none)                         | `SHELL_SESSIONS_DISABLE=1` (only Terminal.app makes it)    |
| `.gitconfig`          | `~/.config/git/config`         | git reads it natively                                      |
| `.Brewfile`           | `~/.config/homebrew/Brewfile`  | `brew bundle --global` reads it natively                   |
| `.lesshst`            | `~/.local/state/less/history`  | `LESSHISTFILE`                                             |
| `.bash_history`       | `~/.local/state/bash/history`  | `HISTFILE` in `~/.config/bash/bashrc` (see below)          |
| `.python_history`, `.node_repl_history`, `.wget-hsts` | `~/.local/state/…` | env vars, so later installs stay clean too  |

Already XDG with the variables set: nvim, Zed, Ghostty, lazygit, lazydocker, direnv,
television, bat, eza, gh, uv, starship (cache). Homebrew writes to `/opt/homebrew`
and `~/Library/Caches`.

Bash has no XDG support. Homebrew bash is for scripts (bash 5 instead of the macOS
bash 3.2); scripts read no config files. For bash by hand, a `bash` alias in
`.zshrc` passes `--rcfile ~/.config/bash/bashrc`. No `~/.bashrc`.

What stays in `~`: `.zshenv`, `.ssh/`, `.docker/` and `.orbstack/` (OrbStack needs them; `DOCKER_CONFIG` would hide its docker context), the
macOS folders, and the three XDG folders.

## The Brewfile

All names checked against Homebrew on 2026-12-16.

**Formulae**

| Brew name         | Note                                         |
| ----------------- | -------------------------------------------- |
| `git`             | Newer than the Xcode git.                    |
| `gh`              | `gh auth login` also sets up git over HTTPS. |
| `git-delta`       | git pager: side by side, line numbers.       |
| `zsh`             | Login shell after `chsh` (step 6).           |
| `bash`            | bash 5 for scripts.                          |
| `zimfw`           |                                              |
| `starship`        | Prompt, default look.                        |
| `neovim`          | For LazyVim.                                 |
| `tree-sitter-cli` | LazyVim wants it.                            |
| `lazygit`         |                                              |
| `lazydocker`      | With OrbStack.                               |
| `zoxide`          |                                              |
| `television`      | Command is `tv`.                             |
| `bottom`          | Command is `btm`.                            |
| `ripgrep`         |                                              |
| `fd`              |                                              |
| `dust`            |                                              |
| `eza`             |                                              |
| `bat`             |                                              |
| `jq`              |                                              |
| `yq`              |                                              |
| `tealdeer`        | Command is `tldr`.                           |
| `direnv`          |                                              |
| `uv`              | Python versions and packages.                |
| `bun`             | JavaScript and TypeScript runtime and packages. `BUN_INSTALL` in `~/.local/share/bun`. |
| `shellcheck`      |                                              |
| `opencode`        | AI coding agent (terminal).                  |

**Casks**

| Brew name                       | Note                                                     |
| ------------------------------- | -------------------------------------------------------- |
| `zed`                           |                                                          |
| `ghostty`                       |                                                          |
| `tailscale-app`                 | GUI app. The `tailscale` formula is only the CLI daemon. |
| `orbstack`                      | Docker and Linux VMs.                                    |
| `vorssaint`                     | Menu bar stats and clipboard history.                    |
| `proton-mail`                   |                                                          |
| `proton-pass`                   |                                                          |
| `claude-code`                   | AI coding agent (terminal).                              |
| `font-jetbrains-mono-nerd-font` | For Ghostty, Zed and LazyVim icons.                      |

## Shell config (`~/.config/zsh/.zshrc`)

- Zim modules: `environment`, `input`, `completion`, `zsh-autosuggestions`,
  `zsh-syntax-highlighting` (as in omni). No Zim prompt module: starship draws the prompt.
- `zoxide init zsh --cmd cd`: `cd proj` jumps to `~/Projects/proj`.
- `direnv hook zsh`, `tv init zsh`, `starship init zsh`.
- `tv init zsh`: Ctrl-T finds files, Ctrl-R searches history.
- Aliases: `ls` as `eza`, `cat` stays `cat` (`bat` by name).

## Vorssaint

Vorssaint reads `~/.config/vorssaint/settings.plist` at every launch and applies
only the keys in it (omni does the same). The script can write a small file:
clipboard history on, and CPU, memory and network in the menu bar. All other
features stay at the app defaults. He grants the permissions it asks for in the
GUI, with the guide below.

## Manual steps at the end (the script prints these)

1. Tailscale: allow the VPN configuration in System Settings. Log in with GitHub.
2. OrbStack: open it once, accept the helper install.
3. Vorssaint: grant the permissions it asks for. Check the menu bar shows CPU, memory, network.
4. Ghostty: open it. From now on, use it as the terminal.
5. `gh auth login`.
6. `nvim`: start it once and wait for the plugins to install.
7. How to update everything later: `brew update && brew upgrade`.
   How to add a tool: edit `~/.config/homebrew/Brewfile`, then `brew bundle --global`.

## Repository layout

```
cheddar/
  install.sh      the script (bash 3.2, set -euo pipefail, shellcheck clean)
  README.md       the one command, and what it does
  flake.nix       devShell with shellcheck, for you
  flake.lock
  .envrc          use flake
```

The Brewfile and the dotfiles live inside `install.sh` as heredocs. One file to
download, nothing to fetch in the middle of the run.

## Testing

A clean Mac is the only real test. Options:

- A macOS VM with Tart on your MacBook (`nix run nixpkgs#tart`). Recommended.
- Run it on his Mac with you on a call.

## Decisions (settled)

1. Login shell: Homebrew zsh, set with `chsh`.
2. Font: JetBrains Mono Nerd Font.
3. Vorssaint: the script writes the small settings file.
4. Repository: public GitHub repo `cheddar` under your account, created after a VM test.
