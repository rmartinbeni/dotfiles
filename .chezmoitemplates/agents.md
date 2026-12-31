# How to work

## Waiting
- Do not block the session with a long `sleep`. Run anything that takes more than about 30 seconds in the background if your tools allow it, and do other useful work meanwhile.
- When you must poll, check for the condition in a loop with a time limit, and stop as soon as it is met.

## Remote machines
- Put everything you need from one machine in a single `ssh` call instead of one call per command.
- Ask several machines at the same time when the commands only read. Change them one at a time.

## Changes
- Make the smallest change that solves the whole problem, and leave unrelated code alone.
- Look at the current state before you change it, and at the result before you say it works. Say what you could not check.

## Employer's repositories
- Use only Claude. Never send their code or data to another CLI, model or service. If you are not Claude, stop and tell me.
- Do not add files for agents (`AGENTS.md`, `CLAUDE.md`, contracts, plans, notes) unless I ask. Keep them outside the repository.
- Never mention my personal projects, machines or settings in code, commits, branches or pull requests.
- Before each commit, check the staged files and the Git identity. If it is my personal identity, stop and tell me.
- If you are not sure whether a repository is my employer's, ask before you do any of this.
