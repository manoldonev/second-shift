# github tracker adapter

Active when config `tracker.type: github`. The queue-and-claim model: a labelled work
queue, a claim, and status comments, all written as the operator — the pipeline **writes back**
to the tracker (`tracker.writes: true`).

## Implementation

The github adapter is shell tools at the tools root (`../../`) plus the GitHub-shaped steps
of the scheduler, [`run.sh`](../../../skills/run/run.sh). It
has no scripts of its own in this directory — see [`../README.md`](../README.md) ("Why
the github tools live in `../`").

The **implementation is the contract**: the statement of the label-swap ordering and of the
bot-identity rules is the script that enforces each. The rows below point
at the enforcing script rather than at a doc restating it.

| Concern | Where |
| --- | --- |
| The lane's claim (queue label swap + marker comment) | [`run.sh`](../../../skills/run/run.sh) |
| Claim script, not called by the lane (add-before-remove, confirm-add) | [`../../claim-issue.sh`](../../claim-issue.sh) — selftest `../../claim-selftest.sh` |
| Bot wrapper bootstrap (GitHub App key → installation token → `gh-as-bot.sh`) | [`../../install-gh-bot.sh`](../../install-gh-bot.sh) |
| Bot-identity contract (which writes use `$GH_BOT`; REST-canonical forms) | [`../../gh-bot.sh`](../../gh-bot.sh) |
| Queue-label confirm + do-not-pick-up guard | [`run.sh`](../../../skills/run/run.sh) preflight (`not-queued`) |
| PR creation + `Closes #<issue>` | [`run.sh`](../../../skills/run/run.sh) — the BUILD prompt, then the scheduler's PR conventions check |

## Config

```jsonc
"tracker": {
  "type": "github",
  "writes": true,
  "keyPattern": "[0-9]+",
  "branchPrefix": "claude/acme-"
}
```
