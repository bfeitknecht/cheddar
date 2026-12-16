# cheddar

Set up a new Apple Silicon Mac for development, with Homebrew.

## Run

Open the Terminal app and paste:

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/bfeitknecht/cheddar/master/install.sh)"
```

Type your Mac password when it asks. Have your GitHub login ready for Tailscale at the end.
The script tells you each step and each command. It is safe to run again.

## What it does

1. Installs the Xcode Command Line Tools and Homebrew.
2. Installs the apps and tools in `~/.config/homebrew/Brewfile`:
   Ghostty, Zed, Tailscale, OrbStack, Vorssaint, Proton Mail, Proton Pass;
   zsh, bash, git, gh, delta, Neovim (LazyVim), uv, bun, ripgrep, fd, eza, bat,
   Claude Code, OpenCode, and more.
3. Makes Homebrew zsh your login shell, with Zim, starship, zoxide, direnv and
   television.
4. Writes the configs to `~/.config` (XDG), so your home folder stays clean.
5. Turns on Touch ID for `sudo` and sends screenshots to the clipboard.
6. Writes rules for AI coding agents to `~/.config/agents/AGENTS.md`.

## Later

| Task               | Command                                                    |
| ------------------ | ---------------------------------------------------------- |
| Update everything  | `brew update && brew upgrade`                              |
| Add a tool         | Edit `~/.config/homebrew/Brewfile`, then `brew bundle --global` |
| See all the tools  | `brew bundle list --global`                                |

## Development

`nix develop` (or direnv) gives shellcheck, shfmt and Tart. Test in a clean macOS VM:

```sh
tart clone ghcr.io/cirruslabs/macos-golden-gate-vanilla:latest cheddar-test
tart run cheddar-test
```
