# second-shift in this repo

This repo takes the [second-shift](https://github.com/manoldonev/second-shift) plugins from `{{REF}}`. When you trust this folder, Claude Code registers their marketplace. The plugins then run on your machine with your privileges, so read first what they are: [what installs, which hooks run and what a run writes](https://github.com/manoldonev/second-shift/blob/{{REF}}/docs/inventory.md).

**Install.** Run `claude plugin install <plugin>@second-shift` for each plugin in `.claude/second-shift.lock.json`, then restart Claude Code. `dev-pipeline` also installs `review-toolkit` and `intake-toolkit`. `/second-shift:doctor` names what is still missing.

**Opt out.** To turn a plugin off for yourself, put `{ "enabledPlugins": { "<plugin>@second-shift": false } }` in `.claude/settings.local.json`, never in the shared `.claude/settings.json`. `dev-pipeline` needs `review-toolkit` and `intake-toolkit`, and `intake-toolkit` needs `review-toolkit`.

**Your own branch prefix.** Put `{ "tracker": { "branchPrefix": "you/" } }` in `.claude/second-shift.config.local.json`, which git ignores. The file may hold nothing else.
