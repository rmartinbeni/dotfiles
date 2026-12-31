#!/bin/bash
# Checks an applied setup. Usage: check-dotfiles.sh
# Only reads the configuration, so it is safe to run on a real machine.
set -uo pipefail

failures=0
check() {
  local name=$1
  shift
  if "$@" >/dev/null 2>&1 </dev/null; then
    echo "✅ $name"
  else
    echo "❌ $name"
    failures=$((failures + 1))
  fi
}
absent() { [ ! -e "$1" ]; }
equals() { [ "$1" = "$2" ]; }
not_managed() { ! grep -qxF "$1" <<<"$(chezmoi managed --path-style relative)"; }
# The shell that runs this script may export its own HISTFILE
zsh_check() { env -u HISTFILE zsh -l -i -c "$1"; }
has_font() { grep -qF "$1" <<<"$(fc-list : family)"; }
commit_format() {
  printf '%s\n' "$1" >"$tmp_message"
  CLAUDECODE=1 sh "$HOME/.config/git/hooks/commit-msg" "$tmp_message"
}
shows_context() {
  local input='{"model":{"display_name":"Opus"},"workspace":{"current_dir":"/tmp"},"context_window":{"used_percentage":8.5}}'
  [[ $("$HOME/.claude/statusline.sh" <<<"$input") == *Opus*"8% context"* ]]
}
rejects_commit() { ! commit_format "$1"; }
lists_gone_branches() (
  set -e
  export GIT_CONFIG_GLOBAL="$git_config"
  cd "$tmp_repo"
  git init -q --bare server
  git clone -q server clone
  cd clone
  git -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false commit -q --allow-empty -m "test: start"
  git push -q origin HEAD HEAD:refs/heads/old HEAD:refs/heads/kept
  git branch -q --track old origin/old
  git branch -q --track kept origin/kept
  git -C ../server branch -q -D old
  result=$(git gone)
  [[ $result == "old ("*")" ]]
)
tmp_message=$(mktemp)
tmp_repo=$(mktemp -d)
trap 'rm -rf "$tmp_message" "$tmp_repo"' EXIT

profile=$(chezmoi execute-template '{{ .profile }}')
os=$(chezmoi execute-template '{{ .chezmoi.os }}')
git_config="$HOME/.config/git/config"
echo "Checking $os with the $profile profile"

if [ -n "${DOTFILES_PROFILE:-}" ]; then
  check "profile is $DOTFILES_PROFILE" equals "$profile" "$DOTFILES_PROFILE"
fi
check "applied files match the repo" chezmoi verify --exclude scripts

# Git
check "git reads the shared config" equals "$(git config --file "$git_config" rerere.enabled)" true
check "git gone lists deleted branches" lists_gone_branches
check "git hides local Claude settings" git -c core.excludesFile="$HOME/.config/git/ignore" check-ignore -q --no-index .claude/settings.local.json
if [ "$profile" = work ]; then
  check "work profile sets no default identity" equals \
    "$(git config --file "$git_config" --no-includes user.email)" \
    "$(chezmoi execute-template '{{ .git_email }}')"
else
  check "personal identity is set" test -n "$(git config --file "$git_config" user.email)"
fi

if [ "$profile" = personal ] && [ "$os" != windows ]; then
  check "SSH connections are shared for two minutes" grep -qx 'controlpersist 120' <(ssh -F "$HOME/.config/ssh/multiplex.conf" -G example.com)
  check "Only this user can reach the SSH connections" equals "$(find "$HOME/.config/ssh/sockets" -maxdepth 0 -perm 700)" "$HOME/.config/ssh/sockets"
else
  check "SSH connections are not shared" not_managed .config/ssh/multiplex.conf
fi

# Private files must never reach this public repo
for file in .zshenv.local .config/zsh/.zshrc.local .config/git/config.local .config/agents/local.md; do
  check "$file is not managed" not_managed "$file"
done

# Agents
check "Claude Code is installed" claude --version
check "gh is installed" gh --version
for file in .claude/CLAUDE.md .codex/AGENTS.md; do
  check "$file has the shared instructions" grep -qx '# How to work' "$HOME/$file"
  check "$file protects the employer's repositories" grep -qx "## Employer's repositories" "$HOME/$file"
done
if [ "$profile" = work ]; then
  check "Work machines do not share tasks with other agents" equals "$(grep -cx '## Herdr' "$HOME/.claude/CLAUDE.md")" 0
fi
if [ "$profile" = personal ]; then
  check "Ponytail skill is installed" grep -qx 'name: ponytail' "$HOME/.claude/skills/ponytail/SKILL.md"
else
  check "Ponytail skill is left out" not_managed .claude/skills/ponytail/SKILL.md
fi
if [ "$os" != windows ]; then
  check "prek is installed" prek --version
  check "prek runs in every repo" equals "$(git config --file "$git_config" hook.prek-managed-pre-commit.event)" pre-commit
fi
check "Claude cannot read SSH keys" grep -qF 'Read(~/.ssh/**)' "$HOME/.claude/settings.json"
check "Claude cannot read local secrets" grep -qF 'Read(~/.zshenv.local)' "$HOME/.claude/settings.json"
check "Claude cannot read its own credentials" grep -qF 'Read(~/.claude/.credentials.json)' "$HOME/.claude/settings.json"
if [ "$profile" = personal ]; then
  check "Claude notifies the phone" grep -qF '"inputNeededNotifEnabled"' "$HOME/.claude/settings.json"
  check "Claude continues after the usage limit" grep -qF '"autoContinueAtUsageLimit"' "$HOME/.claude/settings.json"
fi
check "Commit format accepts a valid message" commit_format "feat: add something"
check "Commit format rejects other messages" rejects_commit "add something"
if [ "$os" != windows ]; then
  check "Claude has a status line" grep -qF '"statusLine"' "$HOME/.claude/settings.json"
  check "The status line shows the context" shows_context
else
  check "Claude has no status line" not_managed .claude/statusline.sh
fi

if [ "$os" = darwin ]; then
  check "Ghostty settings are installed" test -f "$HOME/Library/Application Support/com.mitchellh.ghostty/config.ghostty"
  check "Ghostty has a single config" not_managed .config/ghostty/config
  check "The Ghostty font is installed" brew list --cask font-fira-code-nerd-font
elif [ "$os" = linux ]; then
  check "Ghostty settings are installed" test -f "$HOME/.config/ghostty/config"
  check "The Ghostty font is installed" has_font "Fira Code"
fi

if [ "$os" = windows ]; then
  check "Zsh files are skipped" absent "$HOME/.zshenv"
else
  # First start: downloads the plugins
  check "Zsh starts" zsh_check true
  # shellcheck disable=SC2016 # Zsh expands these
  {
    check "Zsh loads the plugins" zsh_check '(( $+functions[_zsh_autosuggest_start] ))'
    check "Every Zsh plugin is pinned" zsh_check '! grep -vE "^(#|$)|pin:[0-9a-f]{40}$" $ZDOTDIR/.zsh_plugins.txt'
    check "Starship draws the prompt" zsh_check '(( $+functions[prompt_starship_precmd] )) && starship prompt | grep -q ❯'
    check "nano is the default editor" zsh_check '[[ $EDITOR == nano ]] && whence -p nano'
    check "nano finds its syntax colors" zsh_check 'setopt nomatch; eval "ls $(sed -n "s/^include //p" ~/.config/nano/nanorc)"'
    check "ll uses eza when it is installed" zsh_check '! whence -p eza || [[ $aliases[ll] == eza* ]]'
    check "bat is installed" zsh_check 'bat --version'
    check "Standard commands keep their options" zsh_check 'eval "ls -lt / && cat -v /dev/null && cd /"'
    check "Completion ignores case" zsh_check 'zstyle -L ":completion:*" matcher-list | grep -qF "a-zA-Z"'
    check "nvm waits until it is used" zsh_check '[[ ! -s $NVM_DIR/nvm.sh ]] || (( ! $+functions[nvm_auto] ))'
    check "Zsh starts without errors from fzf" zsh_check '! zsh -i -c true 2>&1 | grep -F "unknown option"'
    check "Zsh keeps its history out of bash" zsh_check '[[ $HISTFILE == $XDG_DATA_HOME/zsh/history && ${(t)HISTFILE} != *export* ]]'
    check "Unmatched patterns do not stop a command" zsh_check 'eval "echo --format=%G?"'
    if [ "$os" = darwin ]; then
      check "Homebrew tools come first" zsh_check '[[ $(whence -p nano) == $HOMEBREW_PREFIX/bin/nano ]]'
    fi
  }
fi

if [ "$failures" -gt 0 ]; then
  echo "$failures checks failed"
  exit 1
fi
echo "All checks passed"
