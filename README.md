# Dotfiles Setup with Chezmoi

A highly flexible, OS-agnostic dotfiles configuration tailored for agentic development, modern CLI tools, and maximum strictness.

## Supported OS
- macOS (uses `brew`)
- Linux (uses `apt`)
- GitHub Codespaces
- Windows (Git and VS Code settings only; use WSL for the Zsh setup)

## Profiles

`chezmoi init` asks once per machine whether it is `personal` or `work` and remembers the answer. Press just `p` or `w`: the choice is accepted without Enter.
For non-interactive setups, set `DOTFILES_PROFILE=work`. Without an answer, it uses `personal`.

| | personal | work |
|---|---|---|
| Zsh, prompt, Nano, Git aliases, CLI tools | yes | yes |
| Docker, Ghostty and VS Code (macOS packages) | yes | no |
| NVM and latest Node | yes | no |
| Ghostty and VS Code settings | yes | no |

Anything private or specific to one machine goes in these files, which are not part of this repo:

- `~/.config/git/config.local`: identity, signing key and credential helpers (overrides the shared config)
- `~/.zshenv.local`: environment, such as an SSH agent socket
- `~/.config/zsh/.zshrc.local`: interactive settings, aliases and work variables

## Requirements

- Git

## Installation

### Standard Installation
The installation process installs `chezmoi` if it is not present and applies the dotfiles interactively.

```bash
# Using curl
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply rmartinbeni

# If you already have chezmoi
chezmoi init --apply rmartinbeni
```

### GitHub Codespaces
These dotfiles natively support GitHub Codespaces! When creating a codespace, the included `.devcontainer/devcontainer.json` will automatically run `./install.sh`, configuring the environment and installing essential tools.

## Included Tools
When applied, Chezmoi will detect your OS and install modern utilities:

- **NVM & Node**: Automatically manages `nvm` and installs the latest version of Node.
- **Modern CLI**: `ripgrep`, `bat`, `eza`, `zoxide`, `jq`
- **Editors**: Nano, Neovim, VSCode, Ghostty terminal emulator
- **Agent Utilities**: `geminicli` is installed globally.
- **Git GPG**: Native setup script to generate and configure ed25519 GPG keys for commit signing.

## Aliases & Zsh

Your Zsh configuration natively integrates with `zoxide` (better `cd`), `fzf` (fuzzy finding), `eza` (better `ls`), and `bat` (better `cat`).

## `init-agentic-frontend`

Because maintaining high code quality is critical in an agentic coding environment, a binary named `init-agentic-frontend` is installed in your path (`~/.local/bin/`).

Run it in any empty directory to scaffold an extremely strict frontend environment:
```bash
init-agentic-frontend
```

It will:
1. Initialize `package.json`
2. Setup strict ESLint + Prettier + TypeScript rules
3. Setup `husky` and `lint-staged` with pre-commit hooks to ensure code formatting and checks pass before any commit.
