# second-shift

The setup and health plugin for the second-shift toolkit. Install it once per machine, then run it in each repo you want to use the toolkit in.

- `/second-shift:onboard` detects the repo's tracker (GitHub Issues or JIRA) and its install, lint, typecheck and test commands, runs each command once, shows you the whole config on one screen to accept or edit, and writes `.claude/second-shift.config.json`, the marketplace entry in `.claude/settings.json`, `.claude/second-shift.lock.json` and a consent note, `.claude/SECOND-SHIFT.md`.
- `/second-shift:doctor` checks what is installed against the committed lockfile and prints the exact command for each problem it finds. Then it reports the disk that the temp area of Claude Code with its scratch folders, pipeline worktrees, the repo's other linked worktrees and an old cache hold, and counts nameless Docker volumes. It deletes nothing.
- `/second-shift:local-dev-refresh` updates this machine's second-shift plugins.

## Examples

1. **Set up a repo.** In the repo, run `/second-shift:onboard`. It finds your tracker and commands, asks its questions in one batch, shows the whole config for you to accept or edit, then writes it and the marketplace entry (following `stable` with auto-update). Install the plugins it lists at user scope, then restart Claude Code.
2. **A fresh clone where the commands are missing.** Run `/second-shift:doctor`. It lists each plugin of the lockfile that this machine lacks, with the exact install command for each.
3. **After a new second-shift release.** Run `/second-shift:local-dev-refresh`. It updates the marketplace catalog and every second-shift plugin on this machine, and prints each version before and after.

## What it runs and sends

It runs `git`, `jq`, `gh` and the `claude plugin` commands on your machine, and onboard runs your repo's own check commands once. `gh` reads the second-shift releases on GitHub to compare your installed versions with the newest and, if you say yes, creates the tracker labels in your repo. Nothing is sent anywhere else. It has no hooks and no agents.

It reads no credentials. `gh` uses its own login, and onboard only checks whether `gh auth status` succeeds.

## More

Setup walkthrough: [the second-shift README](https://github.com/manoldonev/second-shift#get-started). License: MIT.
