# second-shift

The setup and health plugin for the second-shift toolkit. Install it once per machine, then run it in each repo you want to use the toolkit in.

- `/second-shift:onboard` detects the repo's tracker (GitHub Issues or JIRA) and its install, lint, typecheck and test commands, runs each command once, shows you the whole config on one screen to accept or edit, and writes `.claude/second-shift.config.json`, the marketplace entry in `.claude/settings.json`, `.claude/second-shift.lock.json` and a consent note, `.claude/SECOND-SHIFT.md`.
- `/second-shift:doctor` checks what is installed against the committed lockfile and prints the exact command for each problem it finds. Then it reports the disk that session scratch folders, pipeline worktrees and an old cache hold, and counts nameless Docker volumes. It deletes nothing.
- `/second-shift:local-dev-refresh` updates this machine's second-shift plugins.

## Examples

1. **Set up a repo.** In the repo, run `/second-shift:onboard`. It finds your tracker and commands, asks its questions in one batch, shows the whole config for you to accept or edit, then writes it and the marketplace entry (following `stable` with auto-update). Install the plugins it lists at user scope, then restart Claude Code.
2. **A fresh clone where the commands are missing.** Run `/second-shift:doctor`. It lists each plugin of the lockfile that this machine lacks, with the exact install command for each.
3. **After a new second-shift release.** Run `/second-shift:local-dev-refresh`. It updates the marketplace catalog and every second-shift plugin on this machine, and prints each version before and after.

## What it runs and sends

It runs `git`, `jq`, `gh` and the `claude plugin` commands on your machine, and onboard runs your repo's own check commands once. `gh` reads the second-shift releases on GitHub to compare your installed versions with the newest and, if you say yes, creates the tracker labels in your repo. Nothing is sent anywhere else. It has one hook and no agents.

It reads no credentials. `gh` uses its own login, and onboard only checks whether `gh auth status` succeeds.

## Old scratch folders

Sessions leave repo copies and installs in Claude Code's scratch folders. The hook runs at each session start, in every project of this machine. It looks only at the folders directly inside a session's scratchpad.

- **The hook never deletes.** At most once a day it says how many of these folders had no change for 7 days, and gives the command that shows the list. That command deletes only after your yes. With `--dry-run` it only prints the list.
- **To let a session delete them,** have it show you the list first, then tell it to delete those folders. It then runs the command with `--approved <n>`, where `n` is the number of folders in the list that you saw. When the number no longer fits, nothing is deleted. A session must not pass this flag without your word.
- **The window** is the option `scratch_cleanup_days` in `/config`. `0` turns the message off.
- **What goes:** the whole folder. A git clone goes with its uncommitted work and with commits that exist nowhere else.
- **What stays:** a folder with a file named `.keep` directly inside it, a registered git worktree with uncommitted work, a git worktree that was moved without `git worktree move`, a clone whose linked worktree is in another place, a folder whose checkout points to a git folder that cannot be reached, and every folder of a scratchpad that is itself a git checkout.
- **The log** names each deleted folder, and each old folder that stayed with the reason: `~/.claude/second-shift/scratch-cleanup.log`, or the same path in `CLAUDE_CONFIG_DIR`.

## More

Setup walkthrough: [the second-shift README](https://github.com/manoldonev/second-shift#get-started). License: MIT.
