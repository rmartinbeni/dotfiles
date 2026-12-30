# Dotfiles Setup with Chezmoi

A highly flexible, OS-agnostic dotfiles configuration tailored for agentic development, modern CLI tools, and maximum strictness.

## Supported OS
- macOS (uses `brew`)
- Linux (uses `apt`)
- GitHub Codespaces
- Windows (Git and Claude Code only; use WSL for the Zsh setup)

## Profiles

`chezmoi init` asks once per machine whether it is `personal` or `work` and remembers the answer. Press just `p` or `w`: the choice is accepted without Enter.
For non-interactive setups, set `DOTFILES_PROFILE=work`. Without an answer, it uses `personal`.

| | personal | work |
|---|---|---|
| Zsh, prompt, Nano, Git aliases, CLI tools | yes | yes |
| Claude Code and its restrictions | yes | yes |
| Docker and Ghostty (macOS packages) | yes | no |
| NVM and latest Node | yes | no |
| Ghostty settings | yes | no |

`~/.claude/settings.json` is merged, not replaced: this repo only adds restrictions, and each machine keeps its own settings and granted permissions.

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
- **Modern CLI**: `ripgrep`, `bat`, `eza`, `zoxide`, `fzf`, `jq`, `gh`
- **Agents**: Claude Code, with the official installer (no admin rights, updates itself)
- **Terminal**: Ghostty (personal Macs) and Nano as the default editor
- **Git GPG**: Native setup script to generate and configure ed25519 GPG keys for commit signing.

## Aliases & Zsh

Your Zsh configuration natively integrates with `zoxide` (better `cd`), `fzf` (fuzzy finding), `eza` (better `ls`), and `bat` (better `cat`).
