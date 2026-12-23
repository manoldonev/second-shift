# Decision record — #1643 Shakedown cannot use a throwaway database in a repo whose tests start a database container

Receipt: v6

## Summary

A shakedown run can start its own Postgres, MySQL or MariaDB container and apply the repo's SQL migrations to it. The guard knows two fixed commands: one starts the container, and one feeds it a SQL file. Only the second one passes the wipe check, after the yes to `Start?`. It passes only for the container that this session started with the first one. The change touches the guard, its selftest, the shakedown skill text and `docs/privacy.md`.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Whether the run may apply the repo's migrations to a throwaway container that the test run started itself | The operator's words: "yes, through that one fixed command". This changes the rule of #1425 for that command only. Every other wipe or migrate form stays blocked, on the throwaway database too. | user-answered | intent |
| D-2 | The exact form of the apply command | `docker exec -i <container> psql -X -v ON_ERROR_STOP=1 -U <user> -d <database> < <file>.sql`, or `docker exec -i <container> mysql -u <user> -D <database> < <file>.sql`, or the same with `mariadb`. Inputs: the user and the database (required, letters, digits and `_` only), and the file (required, an absolute path with no space). The order is fixed, and the text is the whole command on one line. Outputs: after the yes, the call goes through without the wipe check. Errors: any other text falls back to the checks of today, so a wipe form in the file is a `deny`. Before the yes it is a `deny`. After a stop it is an `ask`. Departs from the ticket's operator section: it said `<options>`, and this row names each option. | user-delegated | intent |
| D-3 | The name of the container | `shakedown-throwaway-<session id>`. The guard compares it with the `session_id` of the hook input. The skill writes it with `${CLAUDE_SESSION_ID}`. A container of another run, or one with the same prefix, never matches. One session has one container at a time. Departs from AC-2: it said `shakedown-throwaway-<name>`, and this row fixes `<name>`. | user-delegated | intent |
| D-4 | The exact form of the start command | `docker run -d --rm --name <container> -p 127.0.0.1::<5432 or 3306> [-e <NAME>=<value> ...] <image>`. Inputs: the port and the image (required). The `-e` names are optional, and only these: `POSTGRES_USER`, `POSTGRES_DB`, `POSTGRES_PASSWORD`, `POSTGRES_HOST_AUTH_METHOD`, `MYSQL_DATABASE`, `MARIADB_DATABASE`, `MYSQL_ALLOW_EMPTY_PASSWORD` and `MARIADB_ALLOW_EMPTY_ROOT_PASSWORD`. A value has letters, digits, `_` and `-` only. Outputs: after the yes, the call goes through, and the guard records that this session started the container. Errors: before the yes it is a `deny`. After a stop, or after an answer to `Start?` that the hook could not read, it is an `ask`, with no record. Any other `docker` command that names this container and has the word `run`, `create` or `rename` is a `deny` that points to section 5. | user-delegated | intent |
| D-5 | How the guard knows that the run started the container | D-2 needs the record of D-4. It is a file beside the state file, named by the session id with no process id. A resume and a new shakedown keep it. A yes to `Is the test run over?` removes it. Without it, a SQL file with a wipe form stays blocked. | user-delegated | intent |
| D-6 | A SQL file that can reach another server | The guard denies the D-2 command and names the file, also when the file has no wipe form. It looks for `\c` and `\connect` anywhere, and for any other client command at the start of a line, except `\restrict`, `\unrestrict`, `\set`, `\echo`, `\.` and `\N`. It also looks for `connect ` at the start of a line, `dblink`, a name that ends in `_fdw`, `CREATE SERVER`, `CREATE SUBSCRIPTION`, and `ENGINE=FEDERATED` or `ENGINE=CONNECT`. SQL words match in any letter case. | user-delegated | intent |
| D-7 | Migrations that are not plain SQL files | They have no path. The run never runs a migrate tool, and never a script that runs migrations. The skill text says so. When the app migrates while it starts, the boot script turns that off, else the container is not used. It is also not used when one migration of the sequence is not a plain SQL file, because the schema would differ from the repo's. Those scenarios go under "What I won't test" when the plan is written, else under "Not run live". Departs from AC-1: it spoke of the repo's migrations, and this row limits it to plain SQL files. | user-delegated | intent |
| D-8 | Which files the run applies, and in which order | Every migration of the PR's checkout, in the order that the repo's migration tool uses. Down files are left out. When a scenario needs an old record and the PR adds a migration, the run writes the record before the first migration that the PR adds. When one file holds an up and a down part, the run writes the up part to a file in the scratchpad and applies that. A path with a space is copied to the scratchpad with `cat '<file>' > <scratchpad>/<name>.sql`. | user-delegated | intent |
| D-9 | A file that fails | A command that exits with another code than 0 ends the use of the container: stop it, and try no repair. Its scenarios go under "Not run live" with the error. | user-delegated | intent |
| D-10 | Which repos qualify, and which image | A repo whose test setup starts Postgres, MySQL or MariaDB, through a container library or a compose file. The run reads that setup as text and never loads it. The image is the one that the setup names, or the default of the installed library. An image that a Dockerfile builds does not qualify. A repo with an in-memory test database keeps the rule of today, and its wipe forms stay blocked. | user-delegated | intent |
| D-11 | The check of Docker | After the yes, before the start: `docker context inspect --format '{{.Endpoints.docker.Host}}'` must print an address that starts with `unix://` or `npipe://`. Then `docker info` must succeed. Otherwise the scenarios go under "Not run live", and the run never starts Docker. The guard blocks `docker` before the yes, so the plan cannot know the result. | user-delegated | intent |
| D-12 | When the database is ready, and its address | The run waits until the database answers over TCP, for example `docker exec <container> pg_isready -h 127.0.0.1`, because the first start of the image runs a temporary server on a socket. `docker port <container>` gives the address. The present address check of section 5 compares the app's loaded config with it. | user-delegated | intent |
| D-13 | The end of the container | `docker stop <container>` at the end, also when a scenario fails, and after a later `stop` with the other cleanup. The run prints this command before it starts the container, because the session can end early. | user-delegated | intent |
| D-14 | What the plan says | "Effect on real data" says that the run starts a database container and removes it at the end, and that Docker downloads the image when it is not on the machine. | user-delegated | intent |
| D-15 | What a blocked call says | The wipe message gets one more sentence when the command holds `shakedown-throwaway-`: only the two fixed commands of section 5 work on the container, and its name is the one of D-3. The words "No approval permits it" stay. | user-delegated | intent |
| D-16 | Which files change | `plugins/review-toolkit/skills/shakedown/SKILL.md`, `tools/shakedown-guard.sh` and `tools/shakedown-guard-selftest.sh` beside it, and `docs/privacy.md`. In the skill: hard rule 1, the hooks list of section 1, "Effect on real data" and the later `Start?` of section 4, and in section 5 the throwaway database and the bullet for a state that no code path writes. Each of them that says that a PR's migration cannot run now names the fixed command. | user-delegated | intent |
| D-17 | A test for AC-1 | None. AC-1 is instruction text, and the repo forbids tests that check that a text contains words. The operator allowed it for such text: "Delegate wording-only skips", with each one listed in the report. | user-delegated | intent |
| D-18 | Order, commit verb and trailer | The build starts after #1636 and #1637 are merged, and keeps their text. The PR title is `feat(review-toolkit):`. The commit has a `Changelog:` line and `Migration: none.` | user-delegated | intent |
| D-19 | What the guard does today with the file | It reads the `.sql` file that the command names and denies it, after the yes too. The guard of #1636 got the case in a scratch copy. run: `bash q.sh` → AC-2 after the yes: want allow, got deny, with the form `drop table` | codebase-derived | fact |
| D-20 | Whether the mechanism works on the real guard | Yes. A scratch copy of the tree of #1636 got D-2 to D-6 and D-15 in 27 added lines. run: `bash q.sh` → 67 passed, 0 failed with the change, and 36 passed, 31 failed without it. run: `bash shakedown-guard-selftest.sh` with these cases before its last section → 504 passed, 0 failed | codebase-derived | fact |
| D-21 | Whether a variable in the container can change the server | Yes, so D-4 lists the `-e` names. run: `curl -sL https://www.postgresql.org/docs/current/libpq-envars.html \| grep -oE 'PG(HOST\|HOSTADDR\|SERVICE)[A-Z]*' \| sort -u` → `PGHOST`, `PGHOSTADDR`, `PGSERVICE`, `PGSERVICEFILE`. The MySQL manual says the same of `MYSQL_HOST` | codebase-derived | fact |
| D-22 | Whether the Docker check sees `DOCKER_HOST` | Yes. run: `DOCKER_HOST=tcp://db.example.com:2375 docker context inspect --format '{{.Endpoints.docker.Host}}'` → `tcp://db.example.com:2375` | codebase-derived | fact |
| D-23 | Whether the first start listens on a socket only | Yes. run: `curl -sL https://raw.githubusercontent.com/docker-library/postgres/master/docker-entrypoint.sh \| grep -c "listen_addresses=''"` → 1. The MySQL and MariaDB scripts use `--skip-networking` | codebase-derived | fact |
| D-24 | Whether the skill text can hold the session id | Yes. run: `curl -sL https://code.claude.com/docs/en/skills.md \| grep 'CLAUDE_SESSION_ID'` → "The current session ID". It can stay literal text in some sessions, and then D-15 gives the name | codebase-derived | fact |

Options weighed:

- D-1: fact question — the operator answered "yes, through that one fixed command" before this intake. The ticket's operator section has the question.
- D-2: (a) one exact form for each client — a harmless variation is refused; (b) a list of allowed options in any order — a longer pattern, and `psql` without `ON_ERROR_STOP` reports a failed file as a success. The agent chose (a) because the operator approved one fixed command. No new mechanism: in the question text — the wipe check of today loses the whole ticket.
- D-3: (a) the session id — a long name; (b) a free name, such as the ticket number — two sessions on one ticket can meet, and a failed start then leaves the other container in use. The agent chose (a) because the name alone then says whose container it is.
- D-4: (a) a fixed start form that the guard reads — an unusual image option is refused; (b) rules in the skill text only — a mounted volume of the operator's database, or `--env-file .env` with a `PGHOST`, would pass by mistake, and the wipe would reach real data. The agent chose (a) because the name of a container does not say what is in it.
- D-5: (a) a file that records the start — two lines; (b) `docker inspect` from the hook — the hook then waits for Docker on such a call, and must judge mounts and variables; (c) No new mechanism: trust the name — a script can start the container in another form, and nothing would show it. The agent chose (a) because it is the simplest check that covers a script.
- D-6: (a) one pattern for the ways to another server — a harmless comment with such a word is refused; (b) No new mechanism: the wipe list — `\connect` and a foreign table are not in it, and the wipe would run on the other server. The agent chose (a) because it looks at one command only and adds no wipe form to the list.
- D-7: (a) no path — repos with JavaScript migrations gain no migration test; (b) a script that checks the address and then runs the migrations — the operator's answer does not cover it. For a mixed sequence: (c) do not use the container — these repos gain nothing yet; (d) skip the JavaScript ones — the schema is not the one of the repo. The agent chose (a) and (c) because they do not widen the answer and give no false result.
- D-8: (a) the tool's order and only the up part — the run must read the tool's journal or names; (b) all files by name — a file with both directions removes what it created. Old records: (c) before the PR's own migrations — the run applies the files in two parts; (d) after all of them — a new constraint can refuse the old record. The agent chose (a) and (c) because (b) and (d) give a false result.
- D-9: (a) stop at the first failure — fewer scenarios run; (b) repair and go on — the schema is then not the one of the repo. The agent chose (a) because the ticket asks for it.
- D-10: (a) the image that the setup names or the library's default — one more file to read; (b) also build a Dockerfile — it runs code of the repo. The agent chose (a) because it is the smaller step.
- D-11: (a) a local address and a running Docker — a remote Docker is refused; (b) only `docker info` — the container could start on a server of the team, and the port would not be on this machine. The agent chose (a) because the limit is loopback only.
- D-12: (a) wait for TCP — a few seconds; (b) wait for the socket — a migration can start on the temporary server and break when it stops. The agent chose (a) because (b) fails at random.
- D-13: (a) print the stop command first — one more line in the chat; (b) stop at the end only — a session that ends early leaves the container with no hint. The agent chose (a) because temporary edits work the same way.
- D-14: (a) both sentences — two more lines in the plan; (b) only the container — a large download would surprise the operator. The agent chose (a) because the ticket asks for it.
- D-15: (a) one more sentence with the name — a longer message; (b) keep the text — it says to use other text, which does not help with a migration. The agent chose (a) because someone acts on this message.
- D-16: (a) four files — the smallest set that stays true; (b) also both `SECOND-SHIFT.md` files — their sentence about a fixed list stays true. The agent chose (a) because nothing in (b) becomes false.
- D-17: (a) no test — only the review reads the text; (b) a test that greps the text — the `writing-tests` skill forbids it. The agent chose (a) because the behavior of the guard is tested under AC-2 to AC-4.
- D-18: (a) `feat` — a minor release; (b) `fix` — hides a new ability as a patch. The agent chose (a) because the run can do something new.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: exempt — instruction text only. The guard's part is tested under AC-2 to AC-4 (D-17)
AC-2: after the yes and the fixed start, the fixed command passes with a SQL file that holds `DROP TABLE`, for `psql`, `mysql` and `mariadb`. Before the yes it is blocked, and after a stop the guard asks
AC-3: with the same file, these are blocked: another container name, a container that the fixed start did not start, a client on the machine, a host or a URL, an `-e` or `--env-file` option, another Docker host, and a second command beside it. A listed migrate command is blocked whatever its target. A SQL file that can reach another server is blocked. A start with a volume, an env file, another network or a port that is not on loopback is blocked
AC-4: the cases of AC-2 and AC-3 are in `shakedown-guard-selftest.sh`, and the AC-2 case after the yes fails on the unchanged guard

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The apply command that the guard reads | contract (D-2) |
| S-2 | The start command that the guard reads | contract (D-4) |
| S-3 | The message for a blocked wipe form | decided (D-15) |
| S-4 | The message for a file that reaches another server | decided (D-6) |
| S-5 | "Effect on real data" in the test plan | decided (D-14) |
| S-6 | "What I won't test" and "Not run live" | decided (D-7) |
| S-7 | A machine with no running or no local Docker | decided (D-11) |
| S-8 | The stop command in the chat | decided (D-13) |
| S-9 | The hooks text in `docs/privacy.md` | decided (D-16) |
| S-10 | The `Start?` dialog | out-of-scope — it does not change. |
| S-11 | The in-memory test database | out-of-scope — it keeps the rule of today (D-10). |

## Checks

- `bash scripts/check-frontmatter.sh`
- `bash scripts/check-no-archeology.sh`

## Intake steps

Requirements: a written ticket. spec-reviewer: needs revision, one blocker and six warnings. The blocker is settled in D-7, and the warnings in D-2, D-7, D-8 and D-16 and in the amended AC-3. implementability-probe: one round, one blocking guess-point, on when old records are written. It is settled in D-8. Its other points are settled in D-4 and D-7. It could not read #1637, which is not built yet.

Split: not split. One deliverable, in one skill and one docs page.

Explore: done. Read the guard, its selftest, the skill, `docs/privacy.md`, the branch of #1636 and the records of #1425, #1617, #1636 and #1637. Tried the mechanism in a scratch copy. No container was started.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no AC moved. PM-1 was in the ticket already.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
