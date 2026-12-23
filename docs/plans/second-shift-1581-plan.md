# Plan — the run.sh suites choose ports that are free

## 1. The shared base_port

- [ ] 1.1 A new suite calls the real base_port over a range of one port: it returns that port when the pair is free, and fails with nothing on stdout when the base or the next port has a listener, on 127.0.0.1 or on all interfaces; each listener case chooses its own pair and asserts the free result first (plugins/dev-pipeline/skills/run/run-base-port-selftest.sh) [AC-1]
- [ ] 1.2 Add base_port to the shared library: a bind check of the base and the next port on IPv4 and IPv6, a range of 20000 to 31999 and a bounded number of tries (plugins/dev-pipeline/skills/run/run-selftest-lib.sh)

## 2. The two suites

- [ ] 2.1 The cases that take a port themselves stay as they are: sv5 on the server's port, sv1 and sv6 on the next one (plugins/dev-pipeline/skills/run/run-servers-selftest.sh) [AC-2]
- [ ] 2.2 Drop the local base_port of both suites, so they call the shared one (plugins/dev-pipeline/skills/run/run-servers-selftest.sh, plugins/dev-pipeline/skills/run/run-storage-state-selftest.sh)
