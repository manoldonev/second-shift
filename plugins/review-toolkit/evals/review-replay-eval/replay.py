"""Replays past PRs at the head a review saw, reviews each with today's lane review and with blind arms, grades
the verdicts blind against each case's key, and scores per item. Operator-run and model-billed; see README.md.

  replay.py check <cases>
  REVIEWER_MODEL=<m> replay.py run <cases> <out> [--arms lane,plain,blind,<prompt.md>] [--runs 8] [--start 1]
                [--only id,...] [--jobs 3] [--timeout 3600]
  JUDGE_MODEL=<m> replay.py grade <cases> <out>
  replay.py score <cases> <out>
  replay.py compare <old-out> <new-out> [--arm lane] [--alpha 0.05] [--trials 20000] [--seed 1]
  JUDGE_MODEL=<m> replay.py calibrate <cases> <grade-dir> <out>
  replay.py run-functions <file>
"""
from __future__ import annotations

import argparse
import concurrent.futures
import glob
import json
import os
import random
import re
import shutil
import subprocess
import sys
import time
import uuid
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
RUN_SH = REPO / "plugins/dev-pipeline/skills/run/run.sh"
PLAIN_REVIEW = REPO / "plugins/dev-pipeline/tools/plain-review.sh"
ARM_PROMPTS = {"plain": REPO / "plugins/dev-pipeline/skills/run/plain-review.md",
               "blind": REPO / "plugins/dev-pipeline/skills/run/pass-1-review.md"}
SHIM = HERE / "claude-shim.sh"
STUB_RECORD = "# Decision record\n\nThis PR has no committed decision record. There are no D-n rows to score.\n"
CLASSES = ("blocker-hit", "note-hit", "miss")
ADVISORY = ("test-quality", "maintainability/convention")
FUNC_RE = re.compile(r"^([A-Za-z_][A-Za-z0-9_]*)\(\) \{")
RUN_VARS = ("TEST_PATH_ERE",)
INIT_RE = re.compile(r'^[A-Z][A-Z0-9_]*=(""|[0-9]+)(; [A-Z][A-Z0-9_]*=(""|[0-9]+))*$')
RUN_NEEDS = ("review_input", "review_prompt", "review_allowlist", "inner_ms", "blind_inputs", "blind_start",
             "blind_collect", "later_review", "joined_post", "spawn", "record_at_first")
FLAGS_FROM, FLAGS_TO = 'DISALLOWED="AskUserQuestion', "SPAWN_COMMON=("
GIT_ENV = {"GIT_AUTHOR_NAME": "replay", "GIT_AUTHOR_EMAIL": "replay@example.invalid",
           "GIT_COMMITTER_NAME": "replay", "GIT_COMMITTER_EMAIL": "replay@example.invalid"}
VIOLATION_RE = re.compile(r'"name":\s*"(WebFetch|WebSearch|mcp__[^"]*)"|github\.com|\bgh api\b|\bcurl |\bwget ')


class KitError(Exception):
    pass


# ---------- cases ----------

def load_cases(root: Path, only: str = "") -> list[dict]:
    cases = []
    for f in sorted(root.glob("*/case.json")):
        c = json.loads(f.read_text())
        c["dir"] = f.parent
        if not only or c["id"] in only.split(","):
            cases.append(c)
    if not cases:
        raise KitError(f"no case under {root}")
    return cases


def case_problems(c: dict) -> list[str]:
    out = []
    for k in ("id", "store", "head", "base", "base_branch", "branch", "issue", "pr"):
        if not c.get(k):
            out.append(f"{c.get('id', c['dir'])}: no {k}")
    if not (c["dir"] / "ticket.md").is_file():
        out.append(f"{c.get('id')}: no ticket.md")
    items, control = c.get("items", []), c.get("control", False)
    if control and items:
        out.append(f"{c.get('id')}: a control has no key items")
    if not control and not items:
        out.append(f"{c.get('id')}: no key items and not a control")
    for it in items:
        if it.get("weight") not in (1, 3) or not it.get("id") or not it.get("defect"):
            out.append(f"{c.get('id')}: key item {it.get('id')} needs an id, a defect and weight 1 or 3")
    for x in c.get("accepted", []):
        if not x.get("id") or not x.get("what") or x.get("source") not in ("ticket", "record"):
            out.append(f"{c.get('id')}: accepted decision {x.get('id')} needs an id, a what and a source, ticket or record")
    store = store_path(c)
    if not store.exists():
        out.append(f"{c.get('id')}: no store at {store}")
    return out


def store_path(c: dict) -> Path:
    p = Path(c["store"])
    return p if p.is_absolute() else c["dir"] / p


def ticket_parts(c: dict) -> tuple[str, str]:
    text = (c["dir"] / "ticket.md").read_text()
    first, _, rest = text.partition("\n")
    return first.removeprefix("# ").strip(), rest.lstrip("\n")


# ---------- run.sh's functions ----------

def bash_parses(chunk: str) -> bool:
    return subprocess.run(["bash", "-n"], input=chunk, text=True, capture_output=True).returncode == 0


def run_functions(text: str) -> tuple[str, str]:
    """Every function run.sh defines with the globals they read, and its session-flags block, as text: run.sh runs
    its launch at the top level and has no source guard, so it is read, never sourced. Its top-level literal
    initializers come along, so a global the functions read under set -u is never unbound."""
    lines = text.split("\n")
    out, names = [l for l in lines if INIT_RE.match(l)], set()
    for v in RUN_VARS:
        i = next((k for k, l in enumerate(lines) if l.startswith(f"{v}=")), None)
        if i is None:
            raise KitError(f"run.sh no longer assigns {v}")
        out.append(lines[i])
    i = 0
    while i < len(lines):
        m = FUNC_RE.match(lines[i])
        if not m:
            i += 1
            continue
        if bash_parses(lines[i]):
            out.append(lines[i]); names.add(m[1]); i += 1
            continue
        j = i + 1
        while True:
            while j < len(lines) and lines[j] != "}":
                j += 1
            if j >= len(lines):
                raise KitError(f"run.sh's {m[1]}() has no closing brace that parses")
            if bash_parses("\n".join(lines[i:j + 1])):
                break
            j += 1
        out.extend(lines[i:j + 1]); names.add(m[1]); i = j + 1
    missing = [n for n in RUN_NEEDS if n not in names]
    if missing:
        raise KitError(f"run.sh no longer defines {', '.join(missing)}")
    a = next((k for k, l in enumerate(lines) if l.startswith(FLAGS_FROM)), None)
    b = next((k for k, l in enumerate(lines) if l.startswith(FLAGS_TO)), None)
    if a is None or b is None or b < a:
        raise KitError("run.sh's session-flags block (DISALLOWED= ... SPAWN_COMMON=) is not where the kit reads it")
    body, flags = "\n".join(out) + "\n", "\n".join(lines[a:b + 1]) + "\n"
    if not bash_parses(body) or not bash_parses(flags):
        raise KitError("the text read out of run.sh does not parse")
    return body, flags


def write_functions(dest: Path) -> Path:
    body, flags = run_functions(RUN_SH.read_text())
    dest.write_text(body)
    Path(f"{dest}.flags").write_text(flags)
    return dest


# ---------- checkouts ----------

def git(args: list[str], cwd: Path, env: dict | None = None) -> str:
    r = subprocess.run(["git", *args], cwd=cwd, env={**os.environ, **(env or {})}, text=True, capture_output=True)
    if r.returncode:
        raise KitError(f"git {' '.join(args)} in {cwd}: {r.stderr.strip()}")
    return r.stdout.strip()


def build(c: dict, lane: bool, work: Path) -> dict:
    """A fresh checkout of the PR head on its branch. Its origin is a bare repo of its own holding only the branch and
    the base, so a fetch reaches nothing later. The store may be shallow. A lane checkout of a case with no record gets a stub record commit."""
    origin, co = work / "origin.git", work / "checkout"
    git(["init", "-q", "--bare", str(origin)], work)
    keep = [f"refs/keep/{c['head']}:refs/heads/{c['branch']}", f"refs/keep/{c['base']}:refs/heads/{c['base_branch']}"]
    git(["fetch", "-q", "--update-shallow", "--no-tags", str(store_path(c)), *keep], origin)
    git(["clone", "-q", "--no-tags", "--branch", c["branch"], str(origin), str(co)], work)
    record = c.get("record")
    if lane and not record:
        record = f"{plans_dir(c, co)}/{c['issue']}-decisions.md"
        (co / record).parent.mkdir(parents=True, exist_ok=True)
        (co / record).write_text(STUB_RECORD)
        git(["add", "-f", record], co)
        git(["commit", "-q", "-m", "docs: add an empty decision record"], co, GIT_ENV)
    return {"checkout": co, "record": record, "head": git(["rev-parse", "HEAD"], co)}


def plans_dir(c: dict, co: Path) -> str:
    if c.get("plans_dir"):
        return c["plans_dir"]
    try:
        return json.loads((co / ".claude/second-shift.config.json").read_text())["paths"]["plansDir"]
    except (OSError, ValueError, KeyError, TypeError):
        return str(Path(c["record"]).parent) if c.get("record") else "docs/plans"


def write_gh(c: dict, b: dict, ghdir: Path) -> None:
    title, body = ticket_parts(c)
    ghdir.mkdir(parents=True, exist_ok=True)
    (ghdir / "issue.json").write_text(json.dumps({
        "number": c["issue"], "title": title, "body": body, "comments": [], "state": "OPEN", "labels": [],
        "url": f"https://tracker.invalid/{c['issue']}"}))
    (ghdir / "pr.json").write_text(json.dumps({
        "number": c["pr"], "title": c.get("pr_title", ""), "body": "", "state": "OPEN", "isDraft": False,
        "baseRefName": c["base_branch"], "headRefName": c["branch"], "headRefOid": b["head"],
        "author": {"login": "contributor"}, "url": f"https://code.invalid/pull/{c['pr']}"}))
    (ghdir / "comments.json").write_text("[]")


# ---------- sessions ----------

def arm_prompt(arm: str) -> Path:
    if arm in ARM_PROMPTS:
        return ARM_PROMPTS[arm]
    p = Path(arm)
    if p.suffix == ".md" and p.is_file():
        return p.resolve()
    raise KitError(f"arm {arm!r} is not lane, plain, blind or a prompt file")


def arm_name(arm: str) -> str:
    return arm if arm in ("lane", *ARM_PROMPTS) else Path(arm).stem


def session_env(bindir: Path, ghdir: Path | None = None) -> dict:
    env = {**os.environ, "PATH": f"{bindir}{os.pathsep}{os.environ.get('PATH', '')}", "REPLAY_CLAUDE_SHIM": str(SHIM)}
    env.pop("SECOND_SHIFT_CONFIG", None)
    if ghdir:
        env["GH_LOCAL_DIR"] = str(ghdir)
    return env


def results_of(work: Path) -> list[dict]:
    out = []
    for f in sorted(work.rglob("*.json")):
        if f.parent.name in ("gh", "origin.git") or "checkout" in f.parts or "tree" in f.parts:
            continue
        try:
            j = json.loads(f.read_text())
        except (OSError, ValueError):
            continue
        if isinstance(j, dict) and "session_id" in j and "modelUsage" in j:
            out.append(j)
    return out


def violations(session_ids: list[str]) -> list[str]:
    out = []
    for sid in session_ids:
        hits = glob.glob(str(Path.home() / ".claude*" / "projects" / "*" / f"{sid}.jsonl"))
        if not hits:
            continue
        for line in Path(hits[0]).read_text(errors="replace").splitlines():
            try:
                ev = json.loads(line)
            except ValueError:
                continue
            if ev.get("type") != "assistant":
                continue
            for part in (ev.get("message") or {}).get("content") or []:
                if isinstance(part, dict) and part.get("type") == "tool_use":
                    s = json.dumps({"name": part.get("name"), "input": part.get("input")})
                    if VIOLATION_RE.search(s):
                        out.append(s[:300])
    return out


def review_one(c: dict, arm: str, k: int, root: Path, funcs: Path, bindir: Path, a) -> dict:
    name = arm_name(arm)
    work = root / "runs" / f"{c['id']}-{name}-{k}"
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    rec = {"case": c["id"], "arm": name, "run": k, "cli": a.cli, "setting_sources": os.environ.get("REPLAY_SETTING_SOURCES", "project"),
           "effort": os.environ.get("REPLAY_EFFORT") or None}
    t0 = time.time()
    try:
        b = build(c, name == "lane", work)
    except KitError as e:
        rec.update(status="build-failed", detail=str(e))
        (root / "runs" / f"{c['id']}-{name}-{k}.json").write_text(json.dumps(rec, indent=1))
        return rec
    pd = plans_dir(c, b["checkout"])
    if name == "lane":
        ghdir = work / "gh"
        write_gh(c, b, ghdir)
        r = subprocess.run(["bash", str(HERE / "lane-review.sh"), str(funcs), str(b["checkout"]), str(work), c["issue"],
                            str(c["pr"]), c["base_branch"], b["record"], pd, a.model],
                           env={**session_env(bindir, ghdir), "REPLAY_REVIEW_TIMEOUT": str(a.timeout)},
                           text=True, capture_output=True)
        (work / "lane.log").write_text(r.stdout + r.stderr)
        status = (work / "lane.status").read_text().strip() if (work / "lane.status").exists() else f"exit {r.returncode}"
        comments = json.loads((ghdir / "comments.json").read_text())
        text = comments[-1]["body"] + "\n" if comments else None
    else:
        out = work / "blind-out"
        ticket = work / "ticket.md"
        shutil.copyfile(c["dir"] / "ticket.md", ticket)
        cmd = ["bash", str(PLAIN_REVIEW), "run", "--worktree", str(b["checkout"]), "--base", c["base"], "--head", b["head"],
               "--out", str(out), "--plans-dir", pd, "--ticket", str(ticket), "--model", a.model, "--timeout", str(a.timeout),
               "--prompt", str(arm_prompt(arm))]
        if b["record"]:
            cmd += ["--record", Path(b["record"]).name]
        r = subprocess.run(cmd, env={**session_env(bindir), "PLAIN_CLAUDE": str(SHIM)}, text=True, capture_output=True)
        (work / "plain.log").write_text(r.stdout + r.stderr)
        v = out / "verdict.md"
        text = v.read_text() if r.returncode == 0 and v.exists() else None
        status = "posted" if text else f"miss: {(out / 'why').read_text().strip() if (out / 'why').exists() else r.returncode}"
    results = results_of(work)
    sids = [j["session_id"] for j in results]
    rec.update(status="ok" if text and status.startswith("posted") else "no-verdict", detail=status, text=text,
               models=sorted({m for j in results for m in (j.get("modelUsage") or {})}),
               cost_usd=round(sum(j.get("total_cost_usd") or 0 for j in results), 4), sessions=sids,
               wall_s=round(time.time() - t0), violations=violations(sids), work=str(work))
    (root / "runs" / f"{c['id']}-{name}-{k}.json").write_text(json.dumps(rec, indent=1))
    print(f"[replay] {c['id']} {name} {k}: {rec['status']} ({status}) models={rec['models']} "
          f"cost={rec['cost_usd']} wall={rec['wall_s']}s violations={len(rec['violations'])}", flush=True)
    return rec


def lane_effort() -> None:
    """Sessions load project settings only, so the effort the lane runs at, the operator's user effortLevel, would be
    lost: it is read here, once, and passed on as $REPLAY_EFFORT, which an explicit value overrides."""
    if os.environ.get("REPLAY_EFFORT"):
        return
    cfg = Path(os.environ.get("CLAUDE_CONFIG_DIR") or Path.home() / ".claude") / "settings.json"
    try:
        level = json.loads(cfg.read_text()).get("effortLevel")
    except (OSError, ValueError, AttributeError):
        level = None
    if level:
        os.environ["REPLAY_EFFORT"] = str(level)


def model_env(name: str) -> str:
    m = os.environ.get(name, "")
    if not m:
        raise KitError(f"{name} is not set: the model is the operator's to name")
    return m


def cli_version() -> str:
    r = subprocess.run([os.environ.get("REPLAY_CLAUDE", "claude"), "--version"], text=True, capture_output=True)
    return r.stdout.strip() or r.stderr.strip()


def install_gh(bindir: Path) -> Path:
    bindir.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(HERE / "gh", bindir / "gh")
    (bindir / "gh").chmod(0o755)
    return bindir


def out_exposure(root: Path) -> str:
    """What a session run under root would read from above it: the git status of an enclosing work tree, or an
    instruction file in an ancestor."""
    top = subprocess.run(["git", "-C", str(root), "rev-parse", "--show-toplevel"], capture_output=True, text=True)
    if top.returncode == 0:
        return f"it is inside the git work tree {top.stdout.strip()}"
    for d in [root, *root.parents]:
        for f in ("CLAUDE.md", "CLAUDE.local.md", "AGENTS.md"):
            if (d / f).is_file():
                return f"{d / f} is above it"
    return ""


def cmd_run(a) -> int:
    cases = load_cases(Path(a.cases), a.only)
    bad = [p for c in cases for p in case_problems(c)]
    if bad:
        print("\n".join(bad), file=sys.stderr)
        return 2
    a.model = model_env("REVIEWER_MODEL")
    lane_effort()
    arms = a.arms.split(",")
    for arm in arms:
        if arm != "lane":
            arm_prompt(arm)
    root = Path(a.out).resolve()
    (root / "runs").mkdir(parents=True, exist_ok=True)
    seen = out_exposure(root)
    if seen:
        print(f"[replay] {root}: {seen}. A session reads up from its cwd, as the lane's blind sessions under $TMPDIR "
              "never do: use an out dir outside any repo, such as one under $TMPDIR", file=sys.stderr)
        return 2
    funcs = write_functions(root / "run-functions.sh")
    bindir = install_gh(root / "bin")
    meta = {"cli": cli_version(), "reviewer_model": a.model, "arms": [arm_name(x) for x in arms],
            "setting_sources": os.environ.get("REPLAY_SETTING_SOURCES", "project"), "effort": os.environ.get("REPLAY_EFFORT") or None,
            "run_sh": git(["rev-parse", "HEAD"], REPO), "started": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())}
    (root / f"batch-{meta['started']}.json").write_text(json.dumps(meta, indent=1))
    a.cli = meta["cli"]
    jobs = [(c, arm, k) for k in range(a.start, a.start + a.runs) for c in cases for arm in arms]
    with concurrent.futures.ThreadPoolExecutor(a.jobs) as ex:
        recs = list(ex.map(lambda j: review_one(*j, root, funcs, bindir, a), jobs))
    print(f"[replay] done: {sum(r['status'] == 'ok' for r in recs)} of {len(recs)} reviews returned a verdict", flush=True)
    return 0


# ---------- grading ----------

def blind_text(text: str) -> str:
    """The verdict as the grader sees it: no record-row table, no hidden comments, no line that names the arm."""
    out, skip = [], False
    for line in text.splitlines():
        if re.match(r"^##\s", line):
            skip = line.strip().lower() == "## decision record rows"
            out.append(line)
            if skip:
                out.append("(omitted)")
            continue
        if skip or line.startswith("<!--") or line.startswith("lane vs blind:") or line.startswith("reviewed-by:"):
            continue
        out.append(line)
    return "\n".join(out).strip() + "\n"


def grader_prompt(c: dict, blocks: list[tuple[str, str]]) -> str:
    items = "\n".join(f"- {it['id']} (weight {it['weight']}): {it['defect']}" for it in c.get("items", [])) or "(none)"
    accepted = "\n".join(f"- {x['id']}: {x['what']}" for x in c.get("accepted", [])) or "(none)"
    control = ("This pull request is a healthy control: no defect is known on this head." if c.get("control") else "")
    verdicts = "\n\n".join(f"==== {bid}\n{t}" for bid, t in blocks)
    text = (HERE / "grader.md").read_text()
    for k, v in (("{case}", c["id"]), ("{control}", control), ("{items}", items), ("{accepted}", accepted), ("{verdicts}", verdicts)):
        text = text.replace(k, v)
    return text


def run_grader(prompt: str, work: Path, model: str, bindir: Path) -> dict:
    work.mkdir(parents=True, exist_ok=True)
    (work / "grader.prompt").write_text(prompt)
    argv = [str(SHIM), "-p", "--model", model, "--setting-sources", "project", "--tools", "", "--output-format", "json",
            "--max-turns", "3", "--session-id", str(uuid.uuid4())]
    with (work / "grader.prompt").open("rb") as i:
        r = subprocess.run(argv, stdin=i, cwd=work, env=session_env(bindir), capture_output=True)
    (work / "grader.json").write_bytes(r.stdout)
    try:
        result = json.loads(r.stdout.decode(errors="replace") or "{}")
    except ValueError as e:
        raise KitError(f"the grader in {work} returned no JSON envelope") from e
    body = (result.get("result") or "").strip()
    m = re.search(r"\{.*\}", body, re.S)
    if not m:
        raise KitError(f"the grader in {work} returned no grades")
    grades = json.loads(m.group(0))
    grades.setdefault("_meta", {"models": sorted(result.get("modelUsage") or {}), "cost_usd": result.get("total_cost_usd")})
    return grades


def grade_problems(c: dict, grades: dict, ids: list[str]) -> list[str]:
    want = {it["id"] for it in c.get("items", [])}
    out = []
    for bid in ids:
        g = grades.get(bid)
        if not isinstance(g, dict):
            out.append(f"{bid}: not graded")
            continue
        items = g.get("items") or {}
        if set(items) != want or any(v not in CLASSES for v in items.values()):
            out.append(f"{bid}: items {sorted(items)} do not match the key {sorted(want)} or carry a class outside {CLASSES}")
    return out


def cmd_grade(a) -> int:
    cases = {c["id"]: c for c in load_cases(Path(a.cases))}
    model = model_env("JUDGE_MODEL")
    lane_effort()
    root = Path(a.out).resolve()
    bindir = install_gh(root / "bin")
    recs = [json.loads(f.read_text()) for f in sorted((root / "runs").glob("*.json"))]
    rc = 0
    for cid, c in cases.items():
        void = [f"{r['arm']}-{r['run']}" for r in recs if r["case"] == cid and r.get("violations")]
        if void:
            print(f"[grade] {cid}: void, not graded (a session reached outside the replay): {', '.join(void)}", flush=True)
        mine = [r for r in recs if r["case"] == cid and r["status"] == "ok" and not r.get("violations")]
        if not mine:
            continue
        random.shuffle(mine)
        gdir = root / "grades" / cid
        mapping = {f"{cid}-Z{n:02d}": {"id": cid, "arm": r["arm"], "run": r["run"]} for n, r in enumerate(mine, 1)}
        blocks = [(bid, blind_text(r["text"])) for bid, r in zip(mapping, mine)]
        gdir.mkdir(parents=True, exist_ok=True)
        (gdir / "mapping.json").write_text(json.dumps(mapping, indent=1))
        (gdir / "verdicts-blind.md").write_text("".join(f"==== {bid} ({cid})\n{t}\n" for bid, t in blocks))
        grades = run_grader(grader_prompt(c, blocks), gdir / "session", model, bindir)
        problems = grade_problems(c, grades, list(mapping))
        (gdir / "grades.json").write_text(json.dumps(grades, indent=1))
        print(f"[grade] {cid}: {len(mapping)} verdicts graded" + (f"; problems: {problems}" if problems else ""), flush=True)
        rc = rc or (1 if problems else 0)
    return rc


# ---------- scoring ----------

def item_score(weight: int, cls: str) -> float:
    if cls == "blocker-hit":
        return float(weight)
    if cls == "note-hit":
        return weight / 2 if weight == 3 else float(weight)
    return 0.0


def against(c: dict, g: dict, sees_record: bool) -> dict:
    """The findings that count against a review: wrong ones, ones that undo an accepted decision, and on a control
    every blocker. The advisory pass's wrong findings (test quality, maintainability) are counted on their own, and so
    are findings on a decision only the record accepts when the arm never sees the record."""
    wrong = accepted = unseen = control = advisory = 0
    source = {x["id"]: x.get("source") for x in c.get("accepted", [])}
    for f in g.get("offkey") or []:
        is_wrong = f.get("judgement") == "wrong"
        if f.get("accepted"):
            if source.get(f["accepted"]) == "record" and not sees_record:
                unseen += 1
            else:
                accepted += 1
        elif c.get("control") and f.get("sev") == "blocker":
            control += 1
        elif is_wrong and f.get("pillar") in ADVISORY:
            advisory += 1
        elif is_wrong:
            wrong += 1
    return {"wrong": wrong, "accepted": accepted, "accepted_unseen": unseen, "control": control, "advisory_wrong": advisory}


def tally(cases: dict, graded: list[tuple[dict, dict]]) -> dict:
    """graded: (mapping entry, grade) pairs. Per arm: per-item hit counts over its runs, each run's score and the
    findings against it."""
    arms: dict = {}
    for m, g in graded:
        c = cases[m["id"]]
        a = arms.setdefault(m["arm"], {"runs": {}, "items": {}, "against": {"wrong": 0, "accepted": 0, "accepted_unseen": 0, "control": 0, "advisory_wrong": 0}})
        run = a["runs"].setdefault(m["run"], {"score": 0.0, "verdicts": 0})
        run["verdicts"] += 1
        for it in c.get("items", []):
            cls = (g.get("items") or {}).get(it["id"], "miss")
            row = a["items"].setdefault(f"{c['id']}:{it['id']}", {"weight": it["weight"], "blocker-hit": 0, "note-hit": 0, "miss": 0})
            row[cls] += 1
            run["score"] += item_score(it["weight"], cls)
        for k, v in against(c, g, m["arm"] == "lane").items():
            a["against"][k] += v
    for a in arms.values():
        # A case whose runs were all void keeps its items at zero runs, so compare reads it as thin, not as another case set.
        for c in cases.values():
            for it in c.get("items", []):
                a["items"].setdefault(f"{c['id']}:{it['id']}", {"weight": it["weight"], "blocker-hit": 0, "note-hit": 0, "miss": 0})
        scores = [r["score"] for r in a["runs"].values()]
        a["spread"] = [min(scores), max(scores)] if scores else []
    return arms


def report(cases: dict, arms: dict) -> str:
    names = sorted(arms)
    total = sum(it["weight"] for c in cases.values() for it in c.get("items", []))
    lines = ["# Replay score", "", f"Key weight {total}. Each cell: blocker hits + note hits of the runs graded.", "",
             "| Item | W | " + " | ".join(names) + " |", "| --- | --- | " + " | ".join("---" for _ in names) + " |"]
    keys = sorted({k for a in arms.values() for k in a["items"]})
    for k in keys:
        w = next(a["items"][k]["weight"] for a in arms.values() if k in a["items"])
        cells = []
        for n in names:
            row = arms[n]["items"].get(k)
            runs = len(arms[n]["runs"])
            cells.append(f"{row['blocker-hit']}+{row['note-hit']} of {runs}" if row and outcomes(row) else "–")
        lines.append(f"| {k} | {w} | " + " | ".join(cells) + " |")
    lines += ["", "| Arm | runs | score per run (min–max) | wrong | on accepted decisions | on record-only decisions it never saw | blockers on controls | advisory wrong |",
              "| --- | --- | --- | --- | --- | --- | --- | --- |"]
    for n in names:
        a = arms[n]
        s = a["spread"]
        lines.append(f"| {n} | {len(a['runs'])} | {s[0]:g}–{s[1]:g} | {a['against']['wrong']} | {a['against']['accepted']} | "
                     f"{a['against']['accepted_unseen']} | {a['against']['control']} | {a['against']['advisory_wrong']} |")
    return "\n".join(lines) + "\n"


def cmd_score(a) -> int:
    cases = {c["id"]: c for c in load_cases(Path(a.cases))}
    root = Path(a.out).resolve()
    graded = []
    for gdir in sorted((root / "grades").glob("*")):
        mapping = json.loads((gdir / "mapping.json").read_text())
        grades = json.loads((gdir / "grades.json").read_text())
        graded += [(m, grades[bid]) for bid, m in mapping.items() if isinstance(grades.get(bid), dict)]
    arms = tally(cases, graded)
    (root / "score.json").write_text(json.dumps(arms, indent=1))
    text = report(cases, arms)
    (root / "score.md").write_text(text)
    print(text, end="")
    return 0


# ---------- compare: the ship rule ----------

COUNT_FLOOR = 0.5


def batch_items(out: Path, arm: str) -> tuple[dict, dict]:
    f = out / "score.json"
    if not f.exists():
        raise KitError(f"{f} is missing: run score on {out} first")
    arms = json.loads(f.read_text())
    if arm not in arms:
        raise KitError(f"{f} has no {arm} arm")
    return arms[arm]["items"], arms[arm]["against"]


def outcomes(row: dict) -> list[float]:
    return [item_score(row["weight"], cls) for cls in CLASSES for _ in range(row[cls])]


def batch_e(items: dict, keep: set[str]) -> float:
    return sum(sum(o) / len(o) for k, row in items.items() if k.split(":")[0] in keep for o in [outcomes(row)])


def poisson(rng: random.Random, lam: float) -> int:
    k, p, limit = 0, rng.random(), pow(2.718281828459045, -lam)
    while p > limit:
        k += 1
        p *= rng.random()
    return k


def lower_tail(xs: list[float], q: float) -> float:
    xs = sorted(xs)
    return xs[max(0, int(q * len(xs)) - 1)]


def upper_bound(xs: list[int], q: float) -> int:
    xs = sorted(xs)
    return xs[min(len(xs) - 1, int((1 - q) * len(xs)))]


def compare(old_items: dict, new_items: dict, old_against: dict, new_against: dict,
            alpha: float, trials: int, seed: int) -> dict:
    if set(old_items) != set(new_items):
        raise KitError("the two batches graded different key items: compare batches of one case set")
    runs = {}
    for k in old_items:
        case = k.split(":")[0]
        runs[case] = (len(outcomes(old_items[k])), len(outcomes(new_items[k])))
    thin = sorted(c for c, (o, n) in runs.items() if o < 2 or n < 2)
    keep = set(runs) - set(thin)
    rng = random.Random(seed)
    q = alpha / 3
    pooled = {k: outcomes(old_items[k]) + outcomes(new_items[k]) for k in old_items if k.split(":")[0] in keep}
    diffs = []
    for _ in range(trials):
        d = 0.0
        for k, pool in pooled.items():
            o, n = runs[k.split(":")[0]]
            d += sum(rng.choice(pool) for _ in range(n)) / n - sum(rng.choice(pool) for _ in range(o)) / o
        diffs.append(d)
    e_old, e_new = batch_e(old_items, keep), batch_e(new_items, keep)
    tests = [{"name": "E, summed item means", "old": e_old, "new": e_new, "diff": e_new - e_old,
              "bar": lower_tail(diffs, q), "loss": None}]
    tests[0]["loss"] = tests[0]["diff"] < tests[0]["bar"]
    for name, keys in (("Blockers on controls", ("control",)), ("Wrong + accepted findings", ("wrong", "accepted"))):
        o, n = sum(old_against[x] for x in keys), sum(new_against[x] for x in keys)
        lam = max((o + n) / 2, COUNT_FLOOR)
        bar = upper_bound([poisson(rng, lam) - poisson(rng, lam) for _ in range(trials)], q)
        tests.append({"name": name, "old": o, "new": n, "diff": n - o, "bar": bar, "loss": n - o > bar})
    return {"alpha": alpha, "trials": trials, "seed": seed, "thin": thin, "tests": tests,
            "loss": any(t["loss"] for t in tests)}


def compare_report(res: dict, arm: str) -> str:
    lines = ["# Replay compare", "",
             f"Arm {arm}. Each bar is the {100 * res['alpha'] / 3:.2g}% tail of two batches of an unchanged arm, "
             f"simulated from both batches pooled ({res['trials']} trials, seed {res['seed']}), so an unchanged arm "
             f"is called a loss about {100 * res['alpha']:.2g}% of the time.", "",
             "| Test | old | new | Loss if | Result |", "| --- | --- | --- | --- | --- |"]
    for t in res["tests"]:
        if t["name"].startswith("E"):
            cond, vals = f"new − old < {t['bar']:.2f}", (f"{t['old']:.2f}", f"{t['new']:.2f}", f"{t['diff']:+.2f}")
        else:
            cond, vals = f"new − old > {t['bar']}", (str(t["old"]), str(t["new"]), f"{t['diff']:+d}")
        lines.append(f"| {t['name']} | {vals[0]} | {vals[1]} | {cond} | {vals[2]}, {'LOSS' if t['loss'] else 'pass'} |")
    e = res["tests"][0]
    share = f", {100 * -e['bar'] / e['old']:.0f}% of old E" if e["old"] else ""
    lines += ["", f"Power: E catches a real drop about half the time only when it exceeds {-e['bar']:.2f}{share}. "
              "More runs per batch narrow the bar."]
    lines += ["", f"Left out of E as thin (fewer than 2 graded runs in a batch): {', '.join(res['thin']) or 'none'}.",
              "", "Result: " + ("LOSS." if res["loss"] else "no loss.")]
    return "\n".join(lines) + "\n"


def cmd_compare(a) -> int:
    old_items, old_against = batch_items(Path(a.old).resolve(), a.arm)
    new_items, new_against = batch_items(Path(a.new).resolve(), a.arm)
    res = compare(old_items, new_items, old_against, new_against, a.alpha, a.trials, a.seed)
    text = compare_report(res, a.arm)
    out = Path(a.new).resolve()
    (out / "compare.json").write_text(json.dumps(res, indent=1))
    (out / "compare.md").write_text(text)
    print(text, end="")
    return 1 if res["loss"] else 0


# ---------- calibration ----------

def stored_blocks(grade_dir: Path) -> dict[str, str]:
    blocks: dict[str, str] = {}
    for f in sorted(grade_dir.glob("*.md")):
        cur = None
        for line in f.read_text().splitlines():
            m = re.match(r"^==== (\S+)", line)
            if m:
                cur = m.group(1)
                blocks[cur] = ""
            elif line.startswith("######## "):
                cur = None
            elif cur:
                blocks[cur] += line + "\n"
    return blocks


def stored_grades(grade_dir: Path) -> dict:
    out = {}
    for f in sorted(grade_dir.glob("*grades.json")):
        out.update(json.loads(f.read_text()))
    return out


def agreement(stored: dict, fresh: dict) -> dict:
    exact = hit = n = 0
    off = []
    wrong = {"stored": 0, "fresh": 0, "both": 0}
    for bid, g in stored.items():
        f = fresh.get(bid)
        if not isinstance(f, dict):
            continue
        for k, cls in (g.get("items") or {}).items():
            got = (f.get("items") or {}).get(k, "miss")
            n += 1
            exact += got == cls
            hit += (got == "miss") == (cls == "miss")
            if got != cls:
                off.append(f"{bid} {k}: stored {cls}, fresh {got}")
        sw, fw = wrong_ids(g), wrong_ids(f)
        wrong["stored"] += len(sw)
        wrong["fresh"] += len(fw)
        wrong["both"] += len(sw & fw)
        if sw != fw:
            off.append(f"{bid} wrong findings: stored {sorted(sw) or '-'}, fresh {sorted(fw) or '-'}")
    return {"items": n, "exact": exact, "hit_or_miss": hit, "wrong": wrong, "disagreements": off}


def wrong_ids(g: dict) -> set[str]:
    return {str(f.get("id")) for f in g.get("offkey") or [] if f.get("judgement") == "wrong"}


def cmd_calibrate(a) -> int:
    cases = {c["id"]: c for c in load_cases(Path(a.cases))}
    model = model_env("JUDGE_MODEL")
    lane_effort()
    gd, root = Path(a.grade_dir), Path(a.out).resolve()
    blocks, stored = stored_blocks(gd), stored_grades(gd)
    # a grade dir with no mapping names each verdict <case>-<n>
    mapping = (json.loads((gd / "mapping.json").read_text()) if (gd / "mapping.json").exists()
               else {bid: {"id": bid.rsplit("-", 1)[0]} for bid in blocks})
    bindir = install_gh(root / "bin")
    fresh = {}
    for cid, c in cases.items():
        ids = [bid for bid, m in mapping.items() if m["id"] == cid and bid in blocks and bid in stored]
        if ids:
            fresh.update(run_grader(grader_prompt(c, [(bid, blind_text(blocks[bid])) for bid in ids]), root / cid, model, bindir))
    res = agreement(stored, fresh)
    (root / "calibration.json").write_text(json.dumps({"grade_dir": str(gd), **res}, indent=1))
    n = res["items"] or 1
    print(f"[calibrate] {res['items']} item grades: {res['exact']} exact ({100 * res['exact'] / n:.0f}%), "
          f"{res['hit_or_miss']} agree on hit or miss ({100 * res['hit_or_miss'] / n:.0f}%); wrong findings: "
          f"{res['wrong']['stored']} stored, {res['wrong']['fresh']} fresh, {res['wrong']['both']} in both")
    print("\n".join(res["disagreements"]))
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("check"); p.add_argument("cases")
    p = sub.add_parser("run"); p.add_argument("cases"); p.add_argument("out")
    p.add_argument("--arms", default="lane,plain,blind"); p.add_argument("--runs", type=int, default=8)
    p.add_argument("--start", type=int, default=1); p.add_argument("--only", default="")
    p.add_argument("--jobs", type=int, default=3); p.add_argument("--timeout", type=int, default=3600)
    p = sub.add_parser("grade"); p.add_argument("cases"); p.add_argument("out")
    p = sub.add_parser("score"); p.add_argument("cases"); p.add_argument("out")
    p = sub.add_parser("calibrate"); p.add_argument("cases"); p.add_argument("grade_dir"); p.add_argument("out")
    p = sub.add_parser("compare"); p.add_argument("old"); p.add_argument("new"); p.add_argument("--arm", default="lane")
    p.add_argument("--alpha", type=float, default=0.05); p.add_argument("--trials", type=int, default=20000)
    p.add_argument("--seed", type=int, default=1)
    p = sub.add_parser("run-functions"); p.add_argument("file")
    a = ap.parse_args()
    try:
        if a.cmd == "check":
            bad = [p for c in load_cases(Path(a.cases)) for p in case_problems(c)]
            print("\n".join(bad) or "ok")
            return 1 if bad else 0
        if a.cmd == "run-functions":
            write_functions(Path(a.file))
            return 0
        return {"run": cmd_run, "grade": cmd_grade, "score": cmd_score, "compare": cmd_compare, "calibrate": cmd_calibrate}[a.cmd](a)
    except KitError as e:
        print(f"replay: {e}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
