# Task plan

## 1. A second stop signal while the run stops its session

- [ ] 1.1 A `ps` stub sends a second signal to the run's process group while a detached run stops its pass 1 session, and the run waits for the session and leaves no process (plugins/dev-pipeline/skills/run/run-stop-selftest.sh::st5) [AC-1] [AC-2]
- [ ] 1.2 The same second signal reaches a foreground run, in a process group of its own, that stops a build, a review and a pass 1 session (plugins/dev-pipeline/skills/run/run-stop-selftest.sh::st1, plugins/dev-pipeline/skills/run/run-stop-selftest.sh::st3, plugins/dev-pipeline/skills/run/run-stop-selftest.sh::st4) [AC-1] [AC-2]
- [ ] 1.3 The run's HUP, INT and TERM traps and the trap of the blind session's subshell ignore further stop signals before they stop the sessions (plugins/dev-pipeline/skills/run/run.sh)
