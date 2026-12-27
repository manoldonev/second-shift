---
name: doctor
description: Verify this repo's second-shift install and config state against the committed lockfile, and print exact remediation commands for each problem. Run after cloning, after upgrades, whenever the toolkit feels absent.
---

You are `/second-shift:doctor`.

1. Run: `bash "${CLAUDE_PLUGIN_ROOT}/skills/doctor/tools/doctor.sh"` from the repo root.
   The disk part after the summary can take minutes on a machine with many files. Run the command
   in the background when the tool has a short time limit.
2. Relay the output faithfully: FAILs first with their remediation commands verbatim, then
   WARNs, then the summary, then the disk part. Run none of its cleanup commands without the
   user's yes. Do not soften failures and do not re-diagnose what the tool
   already diagnosed.
   The user can also tell you to delete the old scratch folders. First show the user the whole list of
   `bash "${CLAUDE_PLUGIN_ROOT}/hooks/scratch-cleanup.sh" --dry-run --days <n>`, with the days that the
   doctor named. Only when the user then says to delete those folders, run it with `--approved <count>`
   in place of `--dry-run`. The count is the number of folders in the list that the user saw. When it
   exits 2, the list changed: show the new one and ask again.
3. If the exit code is 0 and there are no WARNs: say the toolkit is healthy, one line.
4. Tone contract: missing plugins are "missing accelerators", not violations — this is fast
   local feedback. Config grill findings are WARNs by design: each proposes a value and says
   what it buys, and declining one is the repo's call.
5. If the user asks about pipeline RUNTIME issues: gh auth is `gh auth status`; a ticket's
   labels are `gh issue view <n> --json labels`. A run checks the config, the intake record,
   the lane's commands and the design declaration before it claims anything, and stops with a
   named `env-*` terminal on the first that fails; the checks and the design smoke run only in
   a round.
