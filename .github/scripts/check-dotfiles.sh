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
not_managed() { ! chezmoi managed --path-style relative | grep -qxF "$1"; }
zsh_check() { zsh -l -i -c "$1"; }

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
if [ "$profile" = work ]; then
  check "work profile sets no default identity" equals \
    "$(git config --file "$git_config" --no-includes user.email)" \
    "$(chezmoi execute-template '{{ .git_email }}')"
else
  check "personal identity is set" test -n "$(git config --file "$git_config" user.email)"
fi

# Private files must never reach this public repo
for file in .zshenv.local .config/zsh/.zshrc.local .config/git/config.local; do
  check "$file is not managed" not_managed "$file"
done

case $os in
  darwin) vscode="Library/Application Support/Code/User/settings.json" ;;
  linux) vscode=".config/Code/User/settings.json" ;;
  windows) vscode="AppData/Roaming/Code/User/settings.json" ;;
esac
if [ "$profile" = work ]; then
  check "VS Code settings are left alone" not_managed "$vscode"
  check "Ghostty settings are left alone" not_managed .config/ghostty/config
else
  check "VS Code settings are installed" test -f "$HOME/$vscode"
fi

if [ "$os" = windows ]; then
  check "Zsh files are skipped" absent "$HOME/.zshenv"
else
  check "init-agentic-frontend is executable" test -x "$HOME/.local/bin/init-agentic-frontend"
  # First start: downloads the plugins
  check "Zsh starts" zsh_check true
  # shellcheck disable=SC2016 # Zsh expands these
  {
    check "Zsh loads the plugins" zsh_check '(( $+functions[p10k] ))'
    check "nano is the default editor" zsh_check '[[ $EDITOR == nano ]] && whence -p nano'
    check "ls uses eza when it is installed" zsh_check '! whence -p eza || [[ $aliases[ls] == eza* ]]'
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
