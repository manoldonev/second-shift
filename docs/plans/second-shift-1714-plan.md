# Plan: report and pass macOS shards that got no machine

## 1. Nightly report

- [ ] 1.1 Compare the whole job condition and the permissions, and run the report step for shards without a machine, for a failed shard beside them, for a failed API call and for an answer without a shard (scripts/check-workflows-selftest.sh) [AC-1] [AC-3]
- [ ] 1.2 Report each result except success, and name the outcome of each shard (.github/workflows/nightly-guards.yml)

## 2. Label on a PR

- [ ] 2.1 Run the aggregate step for abandoned and cancelled shards, with and without a failed shard, the label, the release PR, a shard in the answer and an answer (scripts/check-workflows-selftest.sh) [AC-2]
- [ ] 2.2 Read the shards of the run before the label passes them (.github/workflows/ci.yml)

## 3. Install-topology report

- [ ] 3.1 Compare the whole job condition, and run the report step for abandoned, failed and cancelled jobs (scripts/check-workflows-selftest.sh) [AC-4]
- [ ] 3.2 Report a job without a machine on push and manual runs, with a section for its result (.github/workflows/install-topology.yml)

## 4. Docs

- [ ] 4.1 Describe the abandoned result and the shard check (docs/testing.md)
