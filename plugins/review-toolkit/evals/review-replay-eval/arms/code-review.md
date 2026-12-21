spawn: claude
allow: Read,Grep,Glob,Write,Skill,Agent,Bash(git *)
---
Run this command with the Skill tool, exactly as typed:

/code-review {effort} {base}...{head}

It is the built-in code review. Its target is the diff `git -C {checkout} diff {base}...{head}` of the checkout you are in, `{checkout}`. The ticket this change implements is `{ticket}`: read it first. Let the command run as it is written, and do not review the diff yourself in its place. Post nothing, and change no file of the checkout.

When the command has returned its findings, write them to `{out}` with the Write tool, in exactly this form:

verdict: needs-work
## Findings
- [blocker] B1 path:line — the defect
  Scenario: the input or state → the wrong outcome
- [note] N1 path:line — the defect
## Notes

The verdict is `needs-work` when there is a finding, and `approve` when there is none, with the one line `None.` under `## Findings`. A correctness, security or data problem is a `[blocker]`. A maintainability, test-coverage or convention problem is a `[note]`. Transcribe every finding the command reports, each once, and add none of your own.
