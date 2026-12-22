# Plan: the plan gate says when its third tier is unavailable

## 1. Selftest

- [ ] 1.1 Make t3h append to the transcript after the plan write and expect exit 0 with the warning that names the missing `-newermB`; make t3c, t3d, t3e, t3f and t3p expect that result where `find` lacks `-newermB`; correct the prose this makes false (plugins/intake-toolkit/hooks/exitplan-ledger-gate-selftest.sh) [AC-2]
- [ ] 1.2 Keep t3i and t3j as they are, so a `find` that always fails still blocks (plugins/intake-toolkit/hooks/exitplan-ledger-gate-selftest.sh) [AC-3]

## 2. Hook

- [ ] 2.1 Drop the `-newer` branch; when the probe fails, scan without `-newermB`, block if that scan fails, else warn and allow (plugins/intake-toolkit/hooks/exitplan-ledger-gate.sh)
- [ ] 2.2 State in the header what the third tier does under each `find` (plugins/intake-toolkit/hooks/exitplan-ledger-gate.sh)

## 3. Verification

- [ ] 3.1 Run the suite with the macOS `find`, and read its result with GNU `find` from the Ubuntu CI shards (plugins/intake-toolkit/hooks/exitplan-ledger-gate-selftest.sh)
