# Decision record — #1581 Two selftests choose random ports without checking that they are free

Receipt: v6

## Summary

`run-servers-selftest.sh` and `run-storage-state-selftest.sh` each define `base_port`, which returns a random port and checks nothing. One shared `base_port` in `run-selftest-lib.sh` replaces both. It returns a port only when that port and the next one are free. The calls in the two suites stay as they are. The change touches tests only.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | The unchecked `port=` lines in `run-claim-selftest.sh` and `run-record-selftest.sh` | Not changed here. The ticket names two suites. #1579 and PR #1573 edit `run-claim-selftest.sh` at the same time. The PR body names both lines as left over. Each can later call the shared `base_port`. | user-delegated | intent |
| D-2 | What counts as a free port | A port is free when a bind to it works on all IPv4 interfaces and on all IPv6 interfaces. The bind does not set `SO_REUSEADDR`. The IPv6 socket is IPv6-only. Only the "address in use" error counts as taken, so a host without IPv6 still finds ports. | user-delegated | intent |
| D-3 | What the bind check sees | It refuses a listener on `127.0.0.1`, `0.0.0.0`, `::1` and `::`. With `SO_REUSEADDR`, macOS lets a bind to `127.0.0.1` succeed beside a `0.0.0.0` listener. The probe starts one listener per address and then tries both binds. run: `python3 probe.py` → "address in use" for all four, errno 48 on macOS and errno 98 in a Linux container; free after close | codebase-derived | fact |
| D-4 | The tool that does the check | `python3`. Both suites already start their stub servers with it. No new tool. run: `grep -l 'python3 -m http.server' plugins/dev-pipeline/skills/run/run-servers-selftest.sh plugins/dev-pipeline/skills/run/run-storage-state-selftest.sh` → both files | codebase-derived | fact |
| D-5 | The ports beside the base | `base_port` always checks the base and the base plus one, for every caller. No caller passes how many ports it needs. | user-delegated | intent |
| D-6 | The highest port that a case uses | The base plus one, in cases `sv1` and `sv6`. run: `grep -oE '\(p \+ [0-9]+\)' plugins/dev-pipeline/skills/run/run-servers-selftest.sh \| sort -u` → `(p + 1)` | codebase-derived | fact |
| D-7 | The port range | The base is from 20000 to 31999. The highest port used is 32000. Linux gives outgoing connections ports from 32768 and macOS from 49152, so such a connection cannot take a chosen port. Today's range ends at 49999. | user-delegated | intent |
| D-8 | Where the check lives, and its shape | One `base_port` function in `run-selftest-lib.sh`. Both suites drop their own copy, because a local copy would override the shared one. Inputs: first and last base port, both optional, default 20000 and 31999. Outputs: one free base port on stdout, chosen at random in the range. Errors: a non-zero exit, a message on stderr and nothing on stdout after a bounded number of tries with no free pair. | user-delegated | intent |
| D-9 | The proof for AC-1 | A new small suite, `run-base-port-selftest.sh`, beside the library. It calls the real `base_port` with a range of one port, so the result does not depend on chance. It fails on the old code, because the old library has no such function. | user-delegated | intent |
| D-10 | Why AC-1 is not tagged on the two old suites | On the record commit's tree they would load the old library, because the config has no `testSupport`. Each case would then run with an empty port, and some wait up to 180 s for a server. The bound is 600 s. run: `jq -c '.commands[].testSupport' .claude/second-shift.config.json` → null; `grep -n 'FWC_TIMEOUT_DEFAULT=' plugins/dev-pipeline/skills/run/run.sh` → 600 | codebase-derived | fact |
| D-11 | The test for AC-2 | It is marked `holds`. Case `sv5` takes the server's port with `listen`. Cases `sv1` and `sv6` take the next port. Case `sv4` swaps in a foreign listener. They exist today and must not change. The build tags AC-2 on `run-servers-selftest.sh`. | user-delegated | intent |
| D-12 | A port taken after it was chosen | Not solved. Another program can still take the port between the choice and the start of the server. The ticket asks only about the time of the choice. No retry and no lock file. | user-delegated | intent |
| D-13 | A port just after its listener stops | The bind check still refused it for about 30 s on macOS when a client had connected. The likely cause is the closed connection (`TIME_WAIT`). In the two suites this only leads to another port. In the new suite it can hide a broken check. The probe runs a prototype of D-2 after an `http.server` stopped. run: `bash tw.sh` → exit 1 after one `curl` to the server, exit 0 with no `curl` | codebase-derived | fact |
| D-14 | How the new suite avoids that false pass | Each listener case chooses its own new pair of ports. It first asserts that `base_port` returns that base. Then it starts the listener and asserts the failure. | user-delegated | intent |

Options weighed:

- D-1: (a) leave both lines alone — the change stays with the two suites that the ticket names, and two suites keep the small risk; (b) change both lines too — four suites are covered, at the cost of a likely conflict with two changes in progress on `run-claim-selftest.sh`. The agent chose (a) because the ticket sets the scope and each line is a one-line follow-up.
- D-2: (a) a bind on all interfaces — it also refuses a port that a listener of another user holds, and it adds a few lines of Python; (b) No new mechanism: the `lsof` query that `port_listeners` in `run.sh` uses — it needs no Python, but without root it can miss listeners of other users; (c) a `curl` to the port — it misses a listener that does not speak HTTP. The agent chose (a) because it asks the kernel the question that the server's own start asks.
- D-5: (a) always check two ports — each caller stays as it is, and a few free ports are refused for nothing; (b) a count argument — exact, but each caller must say its count and can get it wrong. The agent chose (a) because no caller changes.
- D-7: (a) 20000 to 31999 — below both ranges for outgoing connections, with 12000 bases; (b) today's 20000 to 49999 — more bases, but on Linux a connection can take the port after the check. The agent chose (a) because 12000 bases are enough.
- D-8: (a) one function in the shared library — one copy to keep right, in a file that PR #1573 and PR #1570 also edit in other places; (b) a checked copy in each suite — no shared file, but two copies, and no test could fail without the change. The agent chose (a) because it removes the duplicate and can be tested.
- D-9: (a) a new small suite — fast, and red on the old code; (b) No new mechanism: a new case in `run-servers-selftest.sh` — no new file, but the whole suite would have to run on the old code (D-10); (c) mark AC-1 `unchecked` — no new file, but nothing proves the check. The agent chose (a) because it runs the real function in seconds.
- D-11: (a) `holds` — the cases exist and stay as they are; (b) a behavior line — it needs a test that fails on the old code, and none can. The agent chose (a) because the behavior already exists.
- D-12: (a) No new mechanism: accept the short window — simple, and the risk is small; (b) start the server again on another port after a failure — it hides a real failure of `run.sh`. The agent chose (a) because the ticket asks for no more.
- D-14: (a) a new pair for each case, with the free result asserted first — each failure can only come from the listener, at the cost of one more call for each case; (b) one pair for all cases — shorter, but the leftover of an earlier listener can make a later case pass. The agent chose (a) because (b) can pass on a broken check.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2

AC-1: `base_port` over a range of one port returns that port when it and the next one are free, and fails with nothing on stdout when either one has a listener, on `127.0.0.1` or on all interfaces
AC-2: holds — the cases that need a taken port start their own listener on it: `sv5` on the server's port, `sv1` and `sv6` on the next one

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `base_port`, called by the `run.sh` suites | contract (D-8) |
| S-2 | The result lines of the new suite | out-of-scope — they follow the `ok` and `bad` form of the shared library. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: implementable, with one gap, which D-2 closes.

Split: not triggered. One deliverable, in three existing files and one new suite.

Explore: done. Read both suites, the shared library, the server functions of `run.sh`, the slow-suite table, `docs/testing.md` and the files of the open PRs #1570 and #1573. Ran the bind check on macOS and in a Linux container.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
