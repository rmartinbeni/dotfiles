# Dotfiles Setup with Chezmoi

Cross-platform dotfiles for working with coding agents and modern CLI tools.

## Supported OS
- macOS (uses `brew`)
- Linux (uses `apt`; without it, only Starship, `prek` and Claude Code are installed)
- Windows (Git and Claude Code only; use WSL for the Zsh setup)

## Profiles

`chezmoi init` asks once per machine whether it is `personal` or `work` and remembers the answer. Press just `p` or `w`: the choice is accepted without Enter.
For non-interactive setups, set `DOTFILES_PROFILE=work`. Without an answer, it uses `personal`.

| | personal | work |
|---|---|---|
| Zsh, prompt, Nano, Git aliases, CLI tools | yes | yes |
| Claude Code and its restrictions | yes | yes |
| Claude Code shares complex tasks with other agents through Herdr | yes, if installed | no |
| Ghostty (macOS package) | yes | no |
| Ghostty settings and font | yes | yes |

`~/.claude/settings.json` is merged, not replaced: this repo only adds restrictions and a few missing values, and each machine keeps its own settings and granted permissions. On `personal`, Claude Code also notifies your phone when it needs an answer, and continues by itself when the usage limit resets.

Anything private or specific to one machine goes in these files, which are not part of this repo:

- `~/.config/git/config.local`: identity, signing key and credential helpers (overrides the shared config)
- `~/.zshenv.local`: environment, such as an SSH agent socket
- `~/.config/zsh/.zshrc.local`: interactive settings, aliases and work variables
- `~/.config/agents/local.md`: instructions for coding agents about this machine or its network

## Requirements

- Git
- macOS: [Homebrew](https://brew.sh). Without it, the packages are skipped until you install it and run `chezmoi apply` again

## Installation

The installation process installs `chezmoi` if it is not present and applies the dotfiles interactively.

```bash
# Using curl
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply rmartinbeni

# If you already have chezmoi
chezmoi init --apply rmartinbeni
```

## Included Tools
When applied, Chezmoi will detect your OS and install modern utilities:

- **Modern CLI**: `ripgrep`, `bat`, `eza`, `zoxide`, `fzf`, `jq`, `gh`
- **Prompt**: Starship, configured in `~/.config/starship.toml`
- **Agents**: Claude Code, with the official installer (no admin rights, updates itself). On macOS and Linux it gets a status line with the folder, branch, model and context used
- **Agent instructions**: Claude Code and Codex share the same short rules, written once in `.chezmoitemplates/agents.md`
- **Commit checks**: `prek`, a faster `pre-commit` that reads the same configuration. It runs in every repo that has one (needs Git 2.54). To turn it off in a repo: `git config hook.prek-managed-pre-commit.enabled false`
- **Terminal**: Ghostty settings with the Fira Code font (the app itself is installed only on personal Macs). The first window opens [herdr](https://herdr.dev) when it is installed. Nano is the default editor
- **Commit signing**: with an SSH key served by an agent such as 1Password, instead of a GPG passphrase that coding agents cannot type. `chezmoi init` asks for the public key; add it to GitHub as a signing key
- **Agent skills** (`personal` only): [Ponytail](https://github.com/DietrichGebert/ponytail), pinned to a version in `.chezmoiexternal.toml.tmpl`, so that agents write less code

## Commit messages

A global Git hook makes Claude Code follow [Conventional Commits](https://www.conventionalcommits.org): `type(scope): description`. It never blocks people, and the hooks of each repo still run. It needs Git 2.54 or later.

On the `work` profile, if the branch has a Jira key (`feature/ABC-123-login`), the description must include it. To turn that off in one repo, run `git config commitformat.jira false`.

## SSH

On `personal` (macOS and Linux), `~/.config/ssh/multiplex.conf` reuses one connection per machine and closes it after two minutes without use. While it is open, any program of your user can use it without authenticating. chezmoi never touches `~/.ssh`, so turn it on by adding this as the first line of `~/.ssh/config`:

```
Include ~/.config/ssh/multiplex.conf
```

To close a connection now, for example after changing your groups on that machine: `ssh -O exit <host>`.

## Steam Deck desktop

On SteamOS, chezmoi also installs `deck-desktop`. Run it by hand in Desktop Mode to rebuild the KDE desktop: top bar and dock, theme, font and pointer, the `Workstation` and `Gaming` activities, a virtual desktop for Ghostty, the window rules, the window effects and the lock screen.

It replaces the current panels, and saves the previous settings in `~/.local/share/deck-desktop-backup` first. The dock only gets the apps that are already installed.

## Checks

`prek` looks for secrets and checks the scripts and workflows on every commit to this repo. To check everything by hand, run `prek run --all-files`.

## Updates

Once a month, Dependabot opens one pull request with the new versions of the GitHub Actions and another one with those of the `prek` hooks. Antidote (`.chezmoiexternal.toml.tmpl`) and the Zsh plugins (`dot_config/zsh/dot_zsh_plugins.txt`) are pinned to a commit and updated by hand.

## Aliases & Zsh

- `ll`, `la` and `l` list files with `eza`
- `z` jumps to a frequent folder with `zoxide`
- `Ctrl+R` searches the history with `fzf`
- `bat` shows files with syntax highlighting
- `Tab` ignores case and opens a menu; move with the arrow keys
- `git gone` lists the local branches already deleted on the server

`ls`, `cat` and `cd` are left alone on purpose: coding agents load these aliases too, and expect the standard options.
