#!/bin/bash
# cheddar: set up a new Mac with Homebrew. Bash 3.2 (the macOS /bin/bash) is enough.
#
# Run:
#   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/bfeitknecht/cheddar/main/install.sh)"
#
# Safe to run again: every step checks first and skips what is done.
# Changed files are moved to <file>.backup-<date> before the new file goes in.
#
# For a run without questions (a test VM), set CHEDDAR_GIT_NAME and
# CHEDDAR_GIT_EMAIL.

set -euo pipefail

STEPS=12
STEP=0
STAMP=$(date +%Y%m%d-%H%M%S)
BREW=/opt/homebrew/bin/brew
BREW_ZSH=/opt/homebrew/bin/zsh

export XDG_CONFIG_HOME="$HOME/.config"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_STATE_HOME="$HOME/.local/state"
export XDG_CACHE_HOME="$HOME/.cache"

LOG_DIR="$XDG_STATE_HOME/cheddar"
LOG="$LOG_DIR/install-$STAMP.log"

if [ -t 1 ]; then
	BOLD=$(printf '\033[1m')
	DIM=$(printf '\033[2m')
	RED=$(printf '\033[31m')
	RESET=$(printf '\033[0m')
else
	BOLD='' DIM='' RED='' RESET=''
fi

# ---------------------------------------------------------------- helpers

step() {
	STEP=$((STEP + 1))
	printf '\n%s==> [%d/%d] %s%s\n' "$BOLD" "$STEP" "$STEPS" "$1" "$RESET"
}

say() {
	printf '    %s\n' "$*"
}

warn() {
	printf '    %sWARNING: %s%s\n' "$RED" "$*" "$RESET"
}

die() {
	printf '\n%sERROR: %s%s\n' "$RED" "$*" "$RESET"
	exit 1
}

# print a command, then run it
run() {
	printf '    %s+ %s%s\n' "$DIM" "$*" "$RESET"
	"$@"
}

# put FILE < content: write the file. Same content: no change. Other
# content: move the old file to FILE.backup-<date> first.
put() {
	target=$1
	tmp=$(mktemp)
	cat >"$tmp"
	chmod 644 "$tmp"
	mkdir -p "$(dirname "$target")"
	if [ -e "$target" ] || [ -L "$target" ]; then
		if cmp -s "$tmp" "$target"; then
			say "unchanged: $target"
			rm -f "$tmp"
			return
		fi
		say "back up:   $target -> $target.backup-$STAMP"
		mv "$target" "$target.backup-$STAMP"
	fi
	mv "$tmp" "$target"
	say "wrote:     $target"
}

# link TARGET LINK: a symbolic link. Another file at LINK goes to a backup.
link() {
	if [ "$(readlink "$2" 2>/dev/null)" = "$1" ]; then
		say "unchanged: $2 -> $1"
		return
	fi
	mkdir -p "$(dirname "$2")"
	if [ -e "$2" ] || [ -L "$2" ]; then
		say "back up:   $2 -> $2.backup-$STAMP"
		mv "$2" "$2.backup-$STAMP"
	fi
	ln -s "$1" "$2"
	say "linked:    $2 -> $1"
}

# ------------------------------------------------------------------ steps

preflight() {
	step "Preflight"
	[ "$(uname -s)" = Darwin ] || die "This script is for macOS only."
	[ "$(uname -m)" = arm64 ] || die "This script is for Apple Silicon Macs only."
	[ "$(id -u)" -ne 0 ] || die "Do not run this script with sudo. Run it as yourself."
	say "macOS $(sw_vers -productVersion) on $(sysctl -n machdep.cpu.brand_string)"
	say "Log file: $LOG"
	say ""
	say "Some steps need administrator rights (Homebrew, apps, login shell, Touch ID)."
	say "Type your Mac login password once. Nothing shows while you type."
	run sudo -v
	# keep sudo alive until the script ends (not on the log pipe: tee would wait for it)
	(while kill -0 "$$" 2>/dev/null; do
		sudo -n true
		sleep 50
	done) >/dev/null 2>&1 &
}

xcode_tools() {
	step "Xcode Command Line Tools (compilers, git, make)"
	if xcode-select -p >/dev/null 2>&1; then
		say "Already installed at $(xcode-select -p)."
		return
	fi
	say "Install through Software Update. This takes a few minutes."
	# the same way the Homebrew installer does it: no dialog to click
	flag=/tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress
	run touch "$flag"
	label=$(softwareupdate -l 2>/dev/null |
		grep -B 1 -E 'Command Line Tools' |
		awk -F'*' '/^ *\*/ {print $2}' |
		sed -e 's/^ *Label: //' -e 's/^ *//' |
		sort -V | tail -n 1)
	if [ -n "$label" ]; then
		run sudo softwareupdate --install "$label" --verbose
	fi
	rm -f "$flag"
	if ! xcode-select -p >/dev/null 2>&1; then
		say "Software Update did not install them. Opening the Apple installer."
		say "Click 'Install' in the dialog. The script waits."
		run xcode-select --install || true
		until xcode-select -p >/dev/null 2>&1; do
			sleep 5
		done
	fi
	say "Installed at $(xcode-select -p)."
}

homebrew() {
	step "Homebrew (the package manager for everything else)"
	if [ -x "$BREW" ]; then
		say "Already installed: $("$BREW" --version | head -n 1)"
	else
		url=https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh
		say "Run the official installer from https://brew.sh"
		# shellcheck disable=SC2016 # print the command as typed
		printf '    %s+ NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL %s)"%s\n' "$DIM" "$url" "$RESET"
		NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL "$url")"
	fi
	eval "$("$BREW" shellenv)"
}

xdg_base() {
	step "XDG base directories (keep your home folder clean)"
	say "Configs go to ~/.config, data to ~/.local/share, state to ~/.local/state,"
	say "caches to ~/.cache. ~/.zshenv is the one file zsh needs in your home folder."
	for d in "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME" "$XDG_CACHE_HOME" \
		"$HOME/.local/bin" "$XDG_STATE_HOME/zsh" "$XDG_STATE_HOME/bash" \
		"$XDG_STATE_HOME/less" "$XDG_STATE_HOME/python" "$XDG_STATE_HOME/node" \
		"$XDG_CACHE_HOME/zsh"; do
		run mkdir -p "$d"
	done
	put "$HOME/.zshenv" <<'EOF'
# cheddar: zsh reads this file first. The rest of the zsh config is in $ZDOTDIR.

# the XDG base directories
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_STATE_HOME="$HOME/.local/state"
export XDG_CACHE_HOME="$HOME/.cache"
export ZDOTDIR="$XDG_CONFIG_HOME/zsh"

# tools that write dotfiles to $HOME without these
export LESSHISTFILE="$XDG_STATE_HOME/less/history"
export PYTHON_HISTORY="$XDG_STATE_HOME/python/history"
export NODE_REPL_HISTORY="$XDG_STATE_HOME/node/repl_history"
export BUN_INSTALL="$XDG_DATA_HOME/bun"
export CLAUDE_CONFIG_DIR="$XDG_CONFIG_HOME/claude"
export CODEX_HOME="$XDG_CONFIG_HOME/codex"
# only Terminal.app writes ~/.zsh_sessions
export SHELL_SESSIONS_DISABLE=1
EOF
}

brewfile() {
	step "Apps and tools from the Brewfile"
	say "The list is in ~/.config/homebrew/Brewfile."
	say "To add a tool later: edit that file, then run: brew bundle --global"
	put "$XDG_CONFIG_HOME/homebrew/Brewfile" <<'EOF'
# cheddar: everything Homebrew installs.
# Add a line, then run: brew bundle --global
# Update everything:    brew update && brew upgrade

# shell and git: newer than the macOS versions
brew "zsh"
brew "bash"
brew "git"
brew "gh"
brew "git-delta"

# shell setup
brew "zimfw"
brew "starship"
brew "zoxide"
brew "direnv"
brew "television"

# editor
brew "neovim"
brew "tree-sitter-cli"

# command line tools
brew "ripgrep"
brew "fd"
brew "eza"
brew "bat"
brew "dust"
brew "bottom"
brew "jq"
brew "yq"
brew "tealdeer"
brew "lazygit"
brew "lazydocker"
brew "shellcheck"

# languages
brew "uv"
brew "bun"

# AI coding agents (rules: ~/.config/agents/AGENTS.md)
brew "opencode"
cask "claude-code"

# apps
cask "ghostty"
cask "zed"
cask "tailscale-app"
cask "orbstack"
cask "vorssaint"
cask "proton-mail"
cask "proton-pass"
cask "font-jetbrains-mono-nerd-font"
EOF
	say "Install. This takes a while; Homebrew shows each package."
	run brew bundle --global --verbose
}

login_shell() {
	step "Login shell: zsh from Homebrew"
	if grep -qx "$BREW_ZSH" /etc/shells; then
		say "$BREW_ZSH is already in /etc/shells."
	else
		say "Add $BREW_ZSH to /etc/shells (the list of allowed login shells)."
		printf '    %s+ echo %s | sudo tee -a /etc/shells%s\n' "$DIM" "$BREW_ZSH" "$RESET"
		echo "$BREW_ZSH" | sudo tee -a /etc/shells >/dev/null
	fi
	current=$(dscl . -read "/Users/$USER" UserShell | awk '{print $2}')
	if [ "$current" = "$BREW_ZSH" ]; then
		say "Your login shell is already $BREW_ZSH."
	else
		say "Change your login shell from $current to $BREW_ZSH."
		run sudo chsh -s "$BREW_ZSH" "$USER"
	fi
}

shell_config() {
	step "zsh config: Zim, starship, zoxide, direnv, television"
	put "$XDG_CONFIG_HOME/zsh/.zprofile" <<'EOF'
# cheddar: login shells. Homebrew first, then your own programs.
eval "$(/opt/homebrew/bin/brew shellenv)"
export PATH="$HOME/.local/bin:$BUN_INSTALL/bin:$PATH"
# OrbStack writes this line to ~/.zprofile, which zsh skips because ZDOTDIR is set
source ~/.orbstack/shell/init.zsh 2>/dev/null || :
EOF
	put "$XDG_CONFIG_HOME/zsh/.zimrc" <<'EOF'
# cheddar: Zim modules. After a change, open a new shell.
zmodule environment
zmodule input
zmodule completion
zmodule zsh-users/zsh-autosuggestions
# must be the last module
zmodule zsh-users/zsh-syntax-highlighting
EOF
	put "$XDG_CONFIG_HOME/zsh/.zshrc" <<'EOF'
# cheddar: interactive shells.

export EDITOR=nvim
export VISUAL="zed --wait"

# history in ~/.local/state, shared between open shells
HISTFILE="$XDG_STATE_HOME/zsh/history"
HISTSIZE=100000
SAVEHIST=100000
setopt SHARE_HISTORY HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE

# Zim: installs missing modules on the first start, then loads them
ZIM_HOME="$XDG_DATA_HOME/zim"
zstyle ':zim:completion' dumpfile "$XDG_CACHE_HOME/zsh/zcompdump"
zstyle ':completion::complete:*' cache-path "$XDG_CACHE_HOME/zsh/zcompcache"
if [[ ! "$ZIM_HOME/init.zsh" -nt "$ZDOTDIR/.zimrc" ]]; then
  source /opt/homebrew/opt/zimfw/share/zimfw.zsh init -q
fi
source "$ZIM_HOME/init.zsh"

# tools
eval "$(zoxide init zsh --cmd cd)"   # cd jumps to directories you used before
eval "$(direnv hook zsh)"            # loads .envrc files in projects
eval "$(tv init zsh)"                # Ctrl-T: find files, Ctrl-R: search history
eval "$(starship init zsh)"          # the prompt

# aliases
alias ls='eza'
alias ll='eza -l --git'
alias la='eza -la --git'
alias lg='lazygit'
alias bash='bash --rcfile "$XDG_CONFIG_HOME/bash/bashrc"'
EOF
	put "$XDG_CONFIG_HOME/bash/bashrc" <<'EOF'
# cheddar: interactive bash (zsh starts it with --rcfile, so no ~/.bashrc)
HISTFILE="$XDG_STATE_HOME/bash/history"
eval "$(starship init bash)"
EOF
	say "Install the Zim modules now, so the first shell starts fast."
	run "$BREW_ZSH" -c "export ZIM_HOME='$XDG_DATA_HOME/zim' ZDOTDIR='$XDG_CONFIG_HOME/zsh'; source /opt/homebrew/opt/zimfw/share/zimfw.zsh install -q"
}

git_config() {
	step "git: name, email, delta for diffs"
	gitconf="$XDG_CONFIG_HOME/git/config"
	mkdir -p "$(dirname "$gitconf")"
	touch "$gitconf"
	name=$(git config --file "$gitconf" user.name || true)
	email=$(git config --file "$gitconf" user.email || true)
	[ -n "$name" ] || name=${CHEDDAR_GIT_NAME:-}
	[ -n "$email" ] || email=${CHEDDAR_GIT_EMAIL:-}
	if [ -z "$name" ]; then
		printf '    Your full name for git commits: '
		read -r name
	fi
	if [ -z "$email" ]; then
		printf '    Your email for git commits (the one on GitHub): '
		read -r email
	fi
	# git config edits keys in place: lines from gh auth login stay
	set -- \
		user.name "$name" \
		user.email "$email" \
		init.defaultBranch main \
		core.pager delta \
		interactive.diffFilter "delta --color-only" \
		delta.navigate true \
		delta.line-numbers true \
		merge.conflictStyle zdiff3 \
		push.autoSetupRemote true
	while [ $# -gt 0 ]; do
		run git config --file "$gitconf" "$1" "$2"
		shift 2
	done
	put "$XDG_CONFIG_HOME/git/ignore" <<'EOF'
.DS_Store
.direnv/
EOF
}

neovim() {
	step "Neovim with LazyVim"
	nvim_dir="$XDG_CONFIG_HOME/nvim"
	if [ -f "$nvim_dir/lua/config/lazy.lua" ]; then
		say "LazyVim is already in $nvim_dir."
	else
		if [ -e "$nvim_dir" ]; then
			say "back up:   $nvim_dir -> $nvim_dir.backup-$STAMP"
			mv "$nvim_dir" "$nvim_dir.backup-$STAMP"
		fi
		run git clone --depth 1 https://github.com/LazyVim/starter "$nvim_dir"
		run rm -rf "$nvim_dir/.git"
	fi
	say "Install the plugins now (headless). This takes a minute."
	run nvim --headless '+Lazy! sync' +qa || warn "Plugin install failed. Start nvim once; it tries again."
}

app_configs() {
	step "App configs: Ghostty, Vorssaint, tldr, AI agent rules"
	put "$XDG_CONFIG_HOME/ghostty/config" <<'EOF'
# cheddar: Ghostty. All options: ghostty +show-config --default --docs
font-family = JetBrainsMono Nerd Font
font-size = 14
# light or dark with the system appearance
theme = light:Builtin Light,dark:Builtin Dark
window-padding-x = 8
window-padding-y = 6
EOF
	say "Vorssaint applies this file at every start. Settings not in it stay in the app."
	put "$XDG_CONFIG_HOME/vorssaint/settings.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>vorssaintBackupVersion</key>
	<integer>1</integer>
	<key>settings</key>
	<dict>
		<key>featureAvailable.clipboardHistory</key>
		<true/>
		<key>featureAvailable.monitorCPU</key>
		<true/>
		<key>featureAvailable.monitorMemory</key>
		<true/>
		<key>featureAvailable.monitorNetwork</key>
		<true/>
		<key>clipboardHistoryEnabled</key>
		<true/>
		<key>clipboardHistoryFilterSensitiveText</key>
		<true/>
		<key>clipboardHistoryIgnoredApps</key>
		<array>
			<string>com.apple.Passwords</string>
			<string>me.proton.pass.electron</string>
		</array>
		<key>menuBarCPU</key>
		<true/>
		<key>menuBarMemory</key>
		<true/>
		<key>menuBarNetwork</key>
		<true/>
	</dict>
</dict>
</plist>
EOF
	say "Download the tldr pages."
	run tldr --update || warn "tldr --update failed. Run it later."

	say "Rules for AI coding agents (Claude Code, Codex, OpenCode) in one file."
	put "$XDG_CONFIG_HOME/agents/AGENTS.md" <<'EOF'
# Global agent instructions

These rules apply to every coding agent session on this Mac.
A project's own AGENTS.md or CLAUDE.md adds to them and wins where it differs.

## Language

- Write ASD-STE100 Simplified Technical English everywhere: answers, comments,
  commit messages, docs.
- Short sentences. One instruction per sentence. Active voice.
- No filler, no praise, no emoji. Put the result first, then the important details.
- When the request is not clear, ask one short question before you start.

## Tools

Use the modern tools that are installed. Do not use the old ones.

| Task                   | Use                                                                   |
| ---------------------- | --------------------------------------------------------------------- |
| Search text, find files| `rg`, `fd`                                                            |
| JSON, YAML             | `jq`, `yq`                                                            |
| Python                 | `uv` (`uv run`, `uv add`, `uv init`). Never `pip install`.            |
| JavaScript, TypeScript | `bun` (`bun install`, `bun run`, `bunx`). In a project with another lock file, use its package manager. |
| Containers             | `docker` (OrbStack)                                                   |
| GitHub                 | `gh`                                                                  |
| Shell scripts          | POSIX `sh` or `bash` with `set -euo pipefail`, `shellcheck` clean     |
| Apps and system tools  | Homebrew. Ask before you install anything.                            |

- Per-project tools and environment variables: `.envrc` with `direnv`.
- Configs follow XDG: `~/.config`, `~/.local/share`, `~/.local/state`, `~/.cache`.
  Do not create new dotfiles in the home folder.

## Safety

- Do not read secrets: `.env` files, keys, tokens, `~/.ssh`.
- Ask before destructive actions: deleting files or branches, `git push --force`,
  `git reset --hard`, history rewrites, `rm -rf`, dropping data.
- Do not commit or push unless asked.
- Report what you ran and what failed. Do not claim success you did not check.
EOF
	link "$XDG_CONFIG_HOME/agents/AGENTS.md" "$XDG_CONFIG_HOME/claude/CLAUDE.md"
	link "$XDG_CONFIG_HOME/agents/AGENTS.md" "$XDG_CONFIG_HOME/codex/AGENTS.md"
	link "$XDG_CONFIG_HOME/agents/AGENTS.md" "$XDG_CONFIG_HOME/opencode/AGENTS.md"
}

macos_settings() {
	step "macOS: Touch ID for sudo, screenshots to the clipboard"
	pam=/etc/pam.d/sudo_local
	if grep -qs '^auth.*pam_tid.so' "$pam"; then
		say "Touch ID for sudo is already on."
	else
		say "Turn on Touch ID for sudo in $pam (macOS updates keep this file)."
		printf '    %s+ echo "auth sufficient pam_tid.so" | sudo tee -a %s%s\n' "$DIM" "$pam" "$RESET"
		echo "auth       sufficient     pam_tid.so" | sudo tee -a "$pam" >/dev/null
	fi
	if [ "$(defaults read com.apple.screencapture target 2>/dev/null || true)" = clipboard ]; then
		say "Screenshots already go to the clipboard."
	else
		say "Screenshots go to the clipboard. Paste them with Cmd-V."
		run defaults write com.apple.screencapture target clipboard
	fi
}

summary() {
	step "Done. Open the apps that need you"
	for app in Tailscale OrbStack Vorssaint Ghostty; do
		run open -a "$app" || warn "Could not open $app."
	done
	cat <<EOF

${BOLD}Do these steps by hand:${RESET}

  1. Tailscale: click 'Log in', choose GitHub. Allow the VPN configuration
     when macOS asks (System Settings > General > Login Items & Extensions).
  2. OrbStack: finish its setup window. Then 'docker' works in the terminal.
  3. Vorssaint: grant the permissions it asks for. CPU, memory and network
     then show in the menu bar.
  4. Ghostty is your terminal from now on. Close this window, use Ghostty.
  5. In Ghostty, run: gh auth login   (GitHub.com, HTTPS, log in with a browser)
  6. Run: nvim   (LazyVim; press 'q' on its start screen to leave the plugin view)
  7. AI agents: run 'claude' (Claude Code) or 'opencode' once and log in.
     Both read the rules in ~/.config/agents/AGENTS.md.

${BOLD}Later:${RESET}

  Update everything:  brew update && brew upgrade
  Add a tool:         edit ~/.config/homebrew/Brewfile, then: brew bundle --global
  Run this again:     the same command. It skips what is done.

Log of this run: $LOG
EOF
}

main() {
	preflight
	xcode_tools
	homebrew
	xdg_base
	brewfile
	login_shell
	shell_config
	git_config
	neovim
	app_configs
	macos_settings
	summary
}

mkdir -p "$LOG_DIR"
# no 'if main | tee': bash ignores set -e in a condition, so a failed step would not stop main
set +e
(
	set -e
	main
) 2>&1 | tee -a "$LOG"
status=${PIPESTATUS[0]}
set -e
if [ "$status" -ne 0 ]; then
	printf '\n%sThe setup stopped with an error. See the messages above.%s\n' "$RED" "$RESET"
	printf 'Log: %s\n' "$LOG"
	printf 'Fix the problem (or send the log to whoever helps you), then run the same command again.\n'
	exit 1
fi
