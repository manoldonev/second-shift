# Task plan: a clock step or a failed ps no longer cuts a stop short

## 1. Tests of a stopped session and check

- [ ] 1.1 A clock that steps at each wait leaves a stopped session its cleanup, and no KILL line comes (plugins/dev-pipeline/skills/run/run-stop-selftest.sh::st7) [AC-1] [AC-4]
- [ ] 1.2 A ps that works only at its first and third call leaves a stopped session its cleanup, and no KILL comes (plugins/dev-pipeline/skills/run/run-stop-selftest.sh::st8) [AC-2] [AC-3]
- [ ] 1.3 A ps that always fails and a session that ignores TERM end in KILL after 10 seconds, with one line that holds the group and both times (plugins/dev-pipeline/skills/run/run-stop-selftest.sh::st9) [AC-3] [AC-4]
- [ ] 1.4 A clock that steps at each wait leaves a check past its limit its cleanup (plugins/dev-pipeline/skills/run/run-stop-selftest.sh::st10) [AC-1]
- [ ] 1.5 A case that finds a surviving process prints how long the stop took and the KILL line (plugins/dev-pipeline/skills/run/run-stop-selftest.sh)

## 2. Test of a stopped server

- [ ] 2.1 A run that is stopped while each ps -A fails still stops its server (plugins/dev-pipeline/skills/run/run-servers-selftest.sh::sv6) [AC-2]

## 3. The scheduler

- [ ] 3.1 Count the waits of group_stop, and print a line when it sends KILL (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 3.2 Ask kill -0 when ps or awk gives group_alive no answer (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 3.3 Count the waits between TERM and KILL of bounded_group (plugins/dev-pipeline/skills/run/run.sh)
- [ ] 3.4 Correct the comments at the traps and at bounded_group (plugins/dev-pipeline/skills/run/run.sh)

## 4. Timings

- [ ] 4.1 Time both suites and update their rows (tools/selftest-suite-timings.tsv)
