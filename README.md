# cheddar

Set up a new Apple Silicon Mac for development, with Homebrew.

## Run

Open the Terminal app and paste:

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/bfeitknecht/cheddar/main/install.sh)"
```

Type your Mac password when it asks. Have your GitHub login ready for Tailscale at the end.
The script tells you each step and each command. It is safe to run again: every step
checks first and skips what is done. A changed file goes to `<file>.backup-<date>`
before the new file goes in.

## Overview

The script runs 12 steps:

| Step | What it does |
| ---- | ------------ |
| 1. Preflight | Stops on a non-Mac, an Intel Mac, or a run with `sudo`. Asks for the password once and keeps `sudo` alive. |
| 2. Xcode Command Line Tools | Installs them through Software Update, without a dialog. Falls back to the Apple installer. |
| 3. Homebrew | Runs the official installer from brew.sh. |
| 4. XDG base directories | Makes `~/.config`, `~/.local/share`, `~/.local/state`, `~/.cache`, `~/.local/bin`. Writes `~/.zshenv`. |
| 5. Brewfile | Writes `~/.config/homebrew/Brewfile` and runs `brew bundle --global`. |
| 6. Login shell | Adds Homebrew zsh to `/etc/shells` and makes it the login shell. |
| 7. zsh config | Writes `.zprofile`, `.zshrc`, `.zimrc` and a bash rc. Installs the Zim modules. |
| 8. git | Sets name, email, `main` as default branch, delta as pager. |
| 9. Neovim | Copies the LazyVim starter and installs its plugins headless. |
| 10. App configs | Ghostty, Vorssaint, tldr pages, AI agent rules. |
| 11. macOS settings | Touch ID for `sudo`, screenshots to the clipboard. |
| 12. Done | Opens Tailscale, OrbStack, Vorssaint, Ghostty. Prints the steps to do by hand. |

### Installed

| Kind | Packages |
| ---- | -------- |
| Shell and git | zsh, bash, git, gh, git-delta |
| Shell setup | zimfw, starship, zoxide, direnv, television |
| Editor | neovim (LazyVim), tree-sitter-cli |
| Command line | ripgrep, fd, eza, bat, dust, bottom, jq, yq, tealdeer, lazygit, lazydocker, shellcheck |
| Languages | uv (Python), bun (JavaScript, TypeScript) |
| AI agents | Claude Code, OpenCode |
| Apps | Ghostty, Zed, Tailscale, OrbStack, Vorssaint, Proton Mail, Proton Pass |
| Font | JetBrains Mono Nerd Font |

## Final state

### Files

```text
~/.zshenv                           XDG variables, ZDOTDIR (the one zsh file in ~)
~/.config/
  homebrew/Brewfile                 everything Homebrew installs
  zsh/.zprofile                     Homebrew, ~/.local/bin, bun, OrbStack on PATH
  zsh/.zshrc                        history, Zim, zoxide, direnv, tv, starship, aliases
  zsh/.zimrc                        Zim modules
  bash/bashrc                       bash history and starship
  git/config                        name, email, delta, zdiff3, push.autoSetupRemote
  git/ignore                        .DS_Store, .direnv/
  nvim/                             LazyVim starter
  ghostty/config                    font, light and dark theme, padding
  vorssaint/settings.plist          clipboard history, CPU, memory, network in menu bar
  agents/AGENTS.md                  rules for AI agents
  claude/CLAUDE.md   -> agents/AGENTS.md
  codex/AGENTS.md    -> agents/AGENTS.md
  opencode/AGENTS.md -> agents/AGENTS.md
~/.local/share/zim/                 Zim modules
~/.local/share/nvim/                Neovim plugins
~/.local/state/cheddar/             a log of each run
~/.local/state/{zsh,bash,less,python,node}/   shell and REPL history
```

### System

| Setting | Value |
| ------- | ----- |
| Login shell | `/opt/homebrew/bin/zsh` (also in `/etc/shells`) |
| Touch ID for `sudo` | on, in `/etc/pam.d/sudo_local` (macOS updates keep it) |
| Screenshots | to the clipboard (`com.apple.screencapture target`) |

### Outside XDG

Some apps write to the home folder. The script accepts this.

| Path | Written by | Why it stays |
| ---- | ---------- | ------------ |
| `~/.docker/` | OrbStack | Docker context `orbstack` and the buildx and compose plugins. `docker` finds them only there. |
| `~/.orbstack/`, `~/OrbStack/` | OrbStack | Engine data and the machine files. |
| `~/.ssh/config` | OrbStack | One `Include ~/.orbstack/ssh/config` line. |
| `~/.zprofile` | OrbStack | Its PATH line. zsh skips this file; the cheddar `.zprofile` has the same line. |

### By hand, after the script

1. Tailscale: log in with GitHub. Allow the VPN configuration.
2. OrbStack: finish its setup window. Then `docker` works.
3. Vorssaint: grant the permissions it asks for.
4. Use Ghostty as the terminal from now on.
5. Run `gh auth login`.
6. Run `nvim` once.
7. Run `claude` or `opencode` once and log in.

## Later

| Task               | Command                                                         |
| ------------------ | --------------------------------------------------------------- |
| Update everything  | `brew update && brew upgrade`                                   |
| Add a tool         | Edit `~/.config/homebrew/Brewfile`, then `brew bundle --global` |
| See all the tools  | `brew bundle list --global`                                     |

## Development

`nix develop` (or direnv) gives shellcheck, shfmt and nixfmt. On macOS it also gives
Tart and sshpass. Test in a clean macOS VM on an Apple Silicon Mac:

```sh
tart clone ghcr.io/cirruslabs/macos-golden-gate-vanilla:latest cheddar-test
tart run cheddar-test &
sshpass -p admin ssh -t -o StrictHostKeyChecking=no admin@"$(tart ip cheddar-test)" \
  'CHEDDAR_GIT_NAME="Test User" CHEDDAR_GIT_EMAIL=test@example.com /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/bfeitknecht/cheddar/main/install.sh)"'
```

The VM user is `admin`, password `admin`. Delete the VM after the test:
`tart delete cheddar-test`.
