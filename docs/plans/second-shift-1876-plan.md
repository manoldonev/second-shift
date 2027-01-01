# Plan — an unattended review of another person's PR takes its config, git hooks and files from the base branch

## 1. What a blind session can open

- [ ] 1.1 Test the read mode of the hook: inside, outside, `..`, `~`, a pattern and a link (plugins/dev-pipeline/tools/lane-permission-hook-selftest.sh)
- [ ] 1.2 Add the `--reads` mode (plugins/dev-pipeline/tools/lane-permission-hook.sh)
- [ ] 1.3 Test the hook and the variable in the settings of `args`, with and without Jira, and a link of the PR in the copy (plugins/dev-pipeline/tools/plain-review-selftest.sh)
- [ ] 1.4 Add the hook and the variable in `args`, and write links as text files in `tree` (plugins/dev-pipeline/tools/plain-review.sh)

## 2. Where the config comes from, and the record of a repo with no config

- [ ] 2.1 Test `config` for each source and for a config that is not JSON, and `run --record` on a repo whose default branch has no config (plugins/dev-pipeline/tools/plain-review-selftest.sh)
- [ ] 2.2 Add `config` and `left-out`, and give `tree`, `diff` and `strip` the names to leave out (plugins/dev-pipeline/tools/plain-review.sh)

## 3. The run on another person's PR

- [ ] 3.1 Test the config of the base, the untracked ones, the uncommitted edit, the unusable one, the note on the PR, the refusal of another base and `--detach` (plugins/dev-pipeline/skills/run/run-review-only-selftest.sh)
- [ ] 3.2 Test that no hook and no monitor runs, that a check reads the clone's own hook setting, and that the operator's own PR keeps its hooks, settings and config (plugins/dev-pipeline/skills/run/run-review-only-selftest.sh)
- [ ] 3.3 Test a head of another account that arrives during the run (plugins/dev-pipeline/skills/run/run-review-only-selftest.sh)
- [ ] 3.4 Settle whose PR it is before the config is read and before the worktree takes a head, turn the hooks off in one place, and give the lane commands the launch environment (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 3.5 Keep the replay kit in step with the globals that the lifted functions read (plugins/review-toolkit/evals/review-replay-eval/lane-review.sh)

## 4. Branch names

- [ ] 4.1 Test the printed push, `update-ref`, `set-branches` and `set-head` commands as pasted, with a quote, a dollar sign and a leading dash in the name (plugins/dev-pipeline/skills/run/run-record-selftest.sh, plugins/dev-pipeline/skills/run/run-verdict-selftest.sh, plugins/dev-pipeline/tools/plain-review-selftest.sh)
- [ ] 4.2 Quote each name in a printed command, and use full ref names in the fetches, the merges and the new worktree branch (plugins/dev-pipeline/skills/run/run.sh, plugins/dev-pipeline/tools/plain-review.sh)

## 5. The text that the operator reads

- [ ] 5.1 Say where the config, the hooks and the check commands come from (plugins/dev-pipeline/skills/run/SKILL.md)
