# Plan: the full macOS selftest sweep runs nightly and before a release

## 1. The macOS check on pull requests

- [ ] 1.1 Test the macOS aggregate step with a fake gh, and that both macOS jobs run on pull requests only (scripts/check-workflows-selftest.sh) [AC-6]
- [ ] 1.2 Limit the shards and the aggregate to pull requests, and make the aggregate need a macOS sweep on the release PR (.github/workflows/ci.yml)

## 2. The nightly run

- [ ] 2.1 Test that the nightly report step comments on an open issue and files one when none is open (scripts/check-workflows-selftest.sh) [AC-6]
- [ ] 2.2 Run the macOS shards in place of the ubuntu sweep, and report a red (.github/workflows/nightly-guards.yml)

## 3. The install-topology macOS job

- [ ] 3.1 Move the job to the Intel runner and raise its suite bound (.github/workflows/install-topology.yml)

## 4. Docs

- [ ] 4.1 Describe when the macOS sweep runs and what the release PR needs (docs/testing.md, docs/releasing.md)
