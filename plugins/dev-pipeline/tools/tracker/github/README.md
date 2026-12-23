# github tracker adapter

Active when config `tracker.type: github`. The queue-and-claim model: a labelled work
queue, a claim, and status comments, all written as the operator — the pipeline **writes back**
to the tracker (`tracker.writes: true`).

## Implementation

The github adapter is shell tools at the tools root (`../../`) plus the GitHub-shaped steps
of the scheduler, [`run.sh`](../../../skills/run/run.sh). It
has no scripts of its own in this directory.

The **implementation is the contract**: the statement of the label-swap ordering is the script
that enforces it. The rows below point
at the enforcing script rather than at a doc restating it.

| Concern | Where |
| --- | --- |
| The lane's claim (queue label swap + marker comment) | [`run.sh`](../../../skills/run/run.sh) |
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
