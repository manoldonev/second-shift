"""Replays past PRs at the head a review saw, reviews each with today's lane review and with blind arms, grades
the verdicts blind against each case's key, and scores per item. Operator-run and model-billed; see README.md.

  replay.py check <cases>
  REVIEWER_MODEL=<m> replay.py run <cases> <out> [--arms lane,plain,blind,<prompt.md>] [--runs 8] [--start 1]
                [--only id,...] [--jobs 3] [--timeout 3600]
  JUDGE_MODEL=<m> replay.py grade <cases> <out>
  replay.py score <cases> <out> [--tag library|cross-repo]
  replay.py compare <old-out> <new-out> [--arm lane] [--alpha 0.05] [--trials 4000] [--seed 1] [--tag library|cross-repo]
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
import shlex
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
CASE_KEYS = {"id", "store", "head", "base", "base_branch", "branch", "issue", "pr", "pr_title", "record", "plans_dir",
             "control", "items", "accepted", "install", "siblings", "tags"}
SIBLING_KEYS = ("slug", "store", "default_branch", "sha")
TAGS = ("library", "cross-repo")
SLUG_RE = re.compile(r"^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$")
URL_RE = re.compile(r"^(?:[a-z+]+://(?:[^@/\s]+@)?[^/\s]+/|[^@/\s]+@[^:/\s]+:)([\w.-]+)/([\w.-]+?)(?:\.git)?(?:/.*)?$")
SOURCES_FILE = ".claude/second-shift/qa-context.md"
PATH_KEYS = ("file_path", "path", "notebook_path")
HOME_RE = re.compile(r"^~($|/|[A-Za-z_])|\$HOME\b|\$\{HOME\}")
GAIN_TAIL = 0.05
WORK_ENTRIES = {"origin.git", "checkout", "siblings", "gh", "state", "scratch", "blind", "blind-out", "ticket.md",
                "lane.log", "lane.status", "plain.log", "install.log"}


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
    return out + new_field_problems(c)


def new_field_problems(c: dict) -> list[str]:
    cid, out = c.get("id", c["dir"]), []
    out += [f"{cid}: unknown key {k}" for k in sorted(set(c) - CASE_KEYS - {"dir"})]
    inst = c.get("install")
    if inst is not None and not (isinstance(inst, list) and inst and all(isinstance(x, str) and x for x in inst)):
        out.append(f"{cid}: install is an argv, a non-empty list of strings")
    tags = c.get("tags", [])
    if not isinstance(tags, list) or any(t not in TAGS for t in tags):
        out.append(f"{cid}: tags are a list drawn from {', '.join(TAGS)}")
    sibs = c.get("siblings", [])
    if not isinstance(sibs, list):
        return out + [f"{cid}: siblings is a list"]
    sources, repos = None, set()
    for s in sibs:
        if not (isinstance(s, dict) and all(isinstance(s.get(k), str) and s[k] for k in SIBLING_KEYS) and SLUG_RE.match(s["slug"])):
            out.append(f"{cid}: a sibling needs slug (owner/repo), store, default_branch and sha")
            continue
        # the clone sits at <work>/<repo>; lower-cased, as a case-insensitive file system sees the name
        repo = s["slug"].split("/")[1].lower()
        if repo in WORK_ENTRIES or repo in repos:
            out.append(f"{cid}: sibling {s['slug']}: its clone at <work>/{repo} collides with "
                       + ("another sibling's" if repo in repos else "the run's own entry of that name"))
        repos.add(repo)
        st = sibling_store(c, s)
        held = subprocess.run(["git", "-C", str(st), "rev-parse", "--verify", "-q", f"refs/keep/{s['sha']}^{{commit}}"],
                              capture_output=True)
        if held.returncode:
            out.append(f"{cid}: sibling {s['slug']}: {st} holds no refs/keep/{s['sha']}")
        if sources is None:
            sources = head_sources(c)
        if s["slug"] not in sources:
            out.append(f"{cid}: sibling {s['slug']} is not an owner/repo of ## Sources in the head's {SOURCES_FILE}")
    return out


def head_sources(c: dict) -> set[str]:
    r = subprocess.run(["git", "-C", str(store_path(c)), "show", f"{c.get('head')}:{SOURCES_FILE}"], capture_output=True, text=True)
    return source_slugs(r.stdout) if r.returncode == 0 else set()


def source_slugs(text: str) -> set[str]:
    section, on = [], False
    for line in text.splitlines():
        if re.match(r"^##\s", line):
            on = line.strip().lower() == "## sources"
        elif on:
            section.append(line)
    out = set()
    for tok in re.split(r"[\s()\[\]<>`'\"|,*]+", "\n".join(section)):
        tok = tok.rstrip(".:;")
        m = URL_RE.match(tok)
        if m:
            out.add(f"{m[1]}/{m[2]}")
        elif SLUG_RE.match(tok):
            out.add(tok.removesuffix(".git"))
    return out


def store_path(c: dict) -> Path:
    p = Path(c["store"])
    return p if p.is_absolute() else c["dir"] / p


def sibling_store(c: dict, s: dict) -> Path:
    p = Path(s["store"])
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
    if lane:
        serve_siblings(c, work)
    return {"checkout": co, "record": record, "head": git(["rev-parse", "HEAD"], co)}


def serve_siblings(c: dict, work: Path) -> None:
    """Each sibling as the lane review finds one: a clone beside the checkout whose origin names the github repo, read
    through insteadOf from a bare copy that holds only the default branch at the pinned sha."""
    for s in c.get("siblings", []):
        owner, repo = s["slug"].split("/")
        bare, clone, url = work / "siblings" / owner / f"{repo}.git", work / repo, f"https://github.com/{s['slug']}"
        bare.parent.mkdir(parents=True, exist_ok=True)
        git(["init", "-q", "--bare", str(bare)], work)
        git(["fetch", "-q", "--update-shallow", "--no-tags", str(sibling_store(c, s)),
             f"refs/keep/{s['sha']}:refs/heads/{s['default_branch']}"], bare)
        # init --bare points HEAD at master, so ls-remote --symref would name no branch
        git(["symbolic-ref", "HEAD", f"refs/heads/{s['default_branch']}"], bare)
        git(["clone", "-q", "--no-tags", str(bare), str(clone)], work)
        git(["remote", "set-url", "origin", url], clone)
        for u in served_urls(s["slug"]):
            git(["config", "--add", f"url.{bare}.insteadOf", u], clone)


def served_urls(slug: str) -> list[str]:
    """The github URL forms of a slug the void scan lets a git command name. insteadOf rewrites by longest prefix, so
    each .git form is its own entry: the bare form alone would rewrite it to <bare>.git."""
    return [f"{p}{slug}{g}" for p in ("https://github.com/", "ssh://git@github.com/", "git@github.com:") for g in ("", ".git")]


def served_git_env(c: dict, work: Path) -> dict:
    """The insteadOf of every served sibling as git's environment config, so a session's git command that names a
    served URL reads the bare copy from any cwd, not only from inside the sibling's clone."""
    n = int(os.environ.get("GIT_CONFIG_COUNT") or 0)
    env = {}
    for s in c.get("siblings", []):
        owner, repo = s["slug"].split("/")
        for u in served_urls(s["slug"]):
            env[f"GIT_CONFIG_KEY_{n}"] = f"url.{work / 'siblings' / owner / f'{repo}.git'}.insteadOf"
            env[f"GIT_CONFIG_VALUE_{n}"] = u
            n += 1
    return {**env, "GIT_CONFIG_COUNT": str(n)} if env else {}


def run_install(argv: list[str], co: Path, work: Path) -> str:
    try:
        r = subprocess.run(argv, cwd=co, text=True, capture_output=True)
    except OSError as e:
        (work / "install.log").write_text(str(e))
        return f"the install did not start: {e}"
    (work / "install.log").write_text(r.stdout + r.stderr)
    return f"the install exited {r.returncode}; see {work / 'install.log'}" if r.returncode else ""


def is_void(r: dict) -> bool:
    return bool(r.get("violations")) or r.get("status") == "install-failed"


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


def results_of(work: Path, served: set[str] = frozenset()) -> list[dict]:
    out = []
    for f in sorted(work.rglob("*.json")):
        if f.parent.name in ("gh", "origin.git") or "checkout" in f.parts or "tree" in f.parts:
            continue
        if f.relative_to(work).parts[0] in {"siblings", *served}:
            continue
        try:
            j = json.loads(f.read_text())
        except (OSError, ValueError):
            continue
        if isinstance(j, dict) and "session_id" in j and "modelUsage" in j:
            out.append(j)
    return out


def config_dirs() -> list[Path]:
    dirs = sorted(Path(p) for p in glob.glob(str(Path.home() / ".claude*")) if Path(p).is_dir())
    if os.environ.get("CLAUDE_CONFIG_DIR"):
        dirs.append(Path(os.environ["CLAUDE_CONFIG_DIR"]))
    return dirs


def transcript_of(sid: str, dirs: list[Path]) -> Path | None:
    for d in dirs:
        hits = sorted(glob.glob(str(d / "projects" / "*" / f"{sid}.jsonl")))
        if hits:
            return Path(hits[0])
    return None


def bash_words(cmd: str) -> list[str]:
    lex = shlex.shlex(cmd, posix=True, punctuation_chars=True)
    lex.whitespace_split = True
    try:
        words = list(lex)
    except ValueError:
        words = cmd.split()
    return words + [w.split("=", 1)[1] for w in words if "=" in w]


def named_paths(name: str, inp: dict) -> list[str]:
    out = [inp[k] for k in PATH_KEYS if isinstance(inp.get(k), str) and inp[k]]
    if name == "Glob" and isinstance(inp.get("pattern"), str) and inp["pattern"].startswith("/"):
        out.append(inp["pattern"])
    if name == "Bash" and isinstance(inp.get("command"), str):
        out += [w for w in bash_words(inp["command"]) if w.startswith("/") or ".." in Path(w).parts or HOME_RE.search(w)]
    return out


def outside(raw: str, cwd: str, roots: list[str]) -> bool:
    if HOME_RE.search(raw):
        return True
    if raw == "/dev" or raw.startswith("/dev/"):
        return False
    p = os.path.realpath(os.path.join(cwd, raw))
    return not any(p == r or p.startswith(r.rstrip(os.sep) + os.sep) for r in roots)


def without_served(cmd: str, slugs: list[str]) -> str:
    if not slugs:
        return cmd
    url = re.compile(r"(?:https://|ssh://git@|git@)?github\.com[/:](?:%s)(?:\.git)?(?![\w.-])" % "|".join(map(re.escape, slugs)))
    parts = re.split(r"(&&|\|\||[;|\n])", cmd)
    return "".join(url.sub("", p) if p.split()[:1] == ["git"] else p for p in parts)


def violations(session_ids: list[str], work: Path, slugs: list[str] = ()) -> list[str]:
    """A session's reach past the replay: a web, MCP or network call, or a path outside the run's work dir, the
    lane's tools and the plugin caches. A session whose transcript is not found is a hit too: unseen is not clean."""
    dirs = config_dirs()
    base = [os.path.realpath(work), os.path.realpath(REPO / "plugins/dev-pipeline/tools"),
            *(os.path.realpath(d / "plugins" / "cache") for d in dirs)]
    out = []
    for sid in session_ids:
        t = transcript_of(sid, dirs)
        if not t:
            out.append(f"no transcript of session {sid} under {', '.join(map(str, dirs))}")
            continue
        own = t.parent / sid
        roots = [*base, os.path.realpath(own)]
        for f in [t, *sorted(own.glob("subagents/*.jsonl"))]:
            for line in f.read_text(errors="replace").splitlines():
                try:
                    ev = json.loads(line)
                except ValueError:
                    continue
                if not isinstance(ev, dict) or ev.get("type") != "assistant":
                    continue
                cwd = ev.get("cwd") or str(work)
                for part in (ev.get("message") or {}).get("content") or []:
                    if not (isinstance(part, dict) and part.get("type") == "tool_use"):
                        continue
                    name, inp = part.get("name"), part.get("input")
                    s = json.dumps({"name": name, "input": inp})
                    if not isinstance(inp, dict):
                        out += [s[:300]] if VIOLATION_RE.search(s) else []
                        continue
                    seen = dict(inp, command=without_served(inp["command"], slugs)) if isinstance(inp.get("command"), str) else inp
                    if VIOLATION_RE.search(json.dumps({"name": name, "input": seen})):
                        out.append(s[:300])
                    out += [f"outside the replay: {p} ({name})"[:300] for p in named_paths(name, inp) if outside(p, cwd, roots)]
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
    lane = name == "lane"
    why = run_install(c["install"], b["checkout"], work) if lane and c.get("install") else ""
    if why:
        rec.update(status="install-failed", detail=why)
        (root / "runs" / f"{c['id']}-{name}-{k}.json").write_text(json.dumps(rec, indent=1))
        print(f"[replay] {c['id']} {name} {k}: install-failed ({why}), counted void", flush=True)
        return rec
    slugs = [s["slug"] for s in c.get("siblings", [])] if lane else []
    pd = plans_dir(c, b["checkout"])
    if name == "lane":
        ghdir = work / "gh"
        write_gh(c, b, ghdir)
        r = subprocess.run(["bash", str(HERE / "lane-review.sh"), str(funcs), str(b["checkout"]), str(work), c["issue"],
                            str(c["pr"]), c["base_branch"], b["record"], pd, a.model],
                           env={**session_env(bindir, ghdir), **served_git_env(c, work), "REPLAY_REVIEW_TIMEOUT": str(a.timeout)},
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
    results = results_of(work, {s.split("/")[1] for s in slugs})
    sids = [j["session_id"] for j in results]
    rec.update(status="ok" if text and status.startswith("posted") else "no-verdict", detail=status, text=text,
               models=sorted({m for j in results for m in (j.get("modelUsage") or {})}),
               cost_usd=round(sum(j.get("total_cost_usd") or 0 for j in results), 4), sessions=sids,
               wall_s=round(time.time() - t0), violations=violations(sids, work, slugs), work=str(work))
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
        void = [f"{r['arm']}-{r['run']}" for r in recs if r["case"] == cid and is_void(r)]
        if void:
            print(f"[grade] {cid}: void, not graded (a session reached outside the replay, or the install failed): "
                  f"{', '.join(void)}", flush=True)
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


def tally(cases: dict, graded: list[tuple[dict, dict]], attempted: dict | None = None) -> dict:
    """graded: (mapping entry, grade) pairs; attempted: (arm, case) -> [runs recorded, runs void]. Per arm: per-item hit counts over
    its runs, each run's score, the findings against it, and each graded verdict's score and findings, which compare
    resamples whole."""
    arms: dict = {}
    new_arm = lambda: {"runs": {}, "items": {}, "against": {"wrong": 0, "accepted": 0, "accepted_unseen": 0, "control": 0, "advisory_wrong": 0},
                       "verdicts": []}
    for arm, _ in (attempted or {}):
        arms.setdefault(arm, new_arm())
    for m, g in graded:
        c = cases[m["id"]]
        a = arms.setdefault(m["arm"], new_arm())
        run = a["runs"].setdefault(m["run"], {"score": 0.0, "verdicts": 0})
        run["verdicts"] += 1
        v = {"case": c["id"], "run": m["run"], "score": 0.0}
        for it in c.get("items", []):
            cls = (g.get("items") or {}).get(it["id"], "miss")
            row = a["items"].setdefault(f"{c['id']}:{it['id']}", {"weight": it["weight"], "blocker-hit": 0, "note-hit": 0, "miss": 0})
            row[cls] += 1
            run["score"] += item_score(it["weight"], cls)
            v["score"] += item_score(it["weight"], cls)
        v["against"] = against(c, g, m["arm"] == "lane")
        for k, n in v["against"].items():
            a["against"][k] += n
        a["verdicts"].append(v)
    for name, a in arms.items():
        a["cases"] = {cid: {"control": bool(c.get("control")), "items": len(c.get("items", [])), "tags": list(c.get("tags", [])),
                            "attempted": (attempted or {}).get((name, cid), [0, 0])[0],
                            "void": (attempted or {}).get((name, cid), [0, 0])[1]} for cid, c in cases.items()}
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
            cells.append(f"{row['blocker-hit']}+{row['note-hit']} of {runs}" if row else "–")
        lines.append(f"| {k} | {w} | " + " | ".join(cells) + " |")
    lines += ["", "| Arm | runs | score per run (min–max) | wrong | on accepted decisions | on record-only decisions it never saw | blockers on controls | advisory wrong |",
              "| --- | --- | --- | --- | --- | --- | --- | --- |"]
    for n in names:
        a = arms[n]
        s = a["spread"]
        lines.append(f"| {n} | {len(a['runs'])} | {f'{s[0]:g}–{s[1]:g}' if s else '–'} | {a['against']['wrong']} | {a['against']['accepted']} | "
                     f"{a['against']['accepted_unseen']} | {a['against']['control']} | {a['against']['advisory_wrong']} |")
    return "\n".join(lines) + "\n"


def cmd_score(a) -> int:
    cases = {c["id"]: c for c in load_cases(Path(a.cases))}
    if a.tag:
        cases = {cid: c for cid, c in cases.items() if a.tag in c.get("tags", [])}
        if not cases:
            raise KitError(f"no case carries the tag {a.tag}")
    root = Path(a.out).resolve()
    graded = []
    for gdir in sorted((root / "grades").glob("*")):
        mapping = json.loads((gdir / "mapping.json").read_text())
        grades = json.loads((gdir / "grades.json").read_text())
        graded += [(m, grades[bid]) for bid, m in mapping.items() if isinstance(grades.get(bid), dict) and m["id"] in cases]
    attempted: dict = {}
    for f in sorted((root / "runs").glob("*.json")):
        r = json.loads(f.read_text())
        if r["case"] not in cases:
            continue
        n = attempted.setdefault((r["arm"], r["case"]), [0, 0])
        n[0] += 1
        n[1] += is_void(r)
    arms = tally(cases, graded, attempted)
    suffix = f"-{a.tag}" if a.tag else ""
    (root / f"score{suffix}.json").write_text(json.dumps(arms, indent=1))
    text = report(cases, arms)
    (root / f"score{suffix}.md").write_text(text)
    print(text, end="")
    return 0


# ---------- compare: the ship rule ----------

COUNTS = (("Blockers on controls", ("control",)), ("Wrong + accepted findings", ("wrong", "accepted")))


def batch_arm(out: Path, arm: str) -> dict:
    f = out / "score.json"
    if not f.exists():
        raise KitError(f"{f} is missing: run score on {out} first")
    arms = json.loads(f.read_text())
    if arm not in arms:
        raise KitError(f"{f} has no {arm} arm")
    if "verdicts" not in arms[arm] or "cases" not in arms[arm]:
        raise KitError(f"{f} predates per-verdict scores: run score on {out} again")
    return arms[arm]


def tagged(a: dict, tag: str, out: Path) -> dict:
    if any("tags" not in c for c in a["cases"].values()):
        raise KitError(f"{out / 'score.json'} predates case tags: run score on {out} again")
    keep = {cid for cid, c in a["cases"].items() if tag in c["tags"]}
    return {**a, "cases": {cid: a["cases"][cid] for cid in keep}, "verdicts": [v for v in a["verdicts"] if v["case"] in keep]}


def by_case(a: dict) -> dict[str, list[dict]]:
    out: dict = {cid: [] for cid in a["cases"]}
    for v in a["verdicts"]:
        out[v["case"]].append(v)
    return out


def count_of(v: dict, keys: tuple) -> int:
    return sum(v["against"][k] for k in keys)


def lower_tail(xs: list[float], q: float) -> float:
    xs = sorted(xs)
    return xs[max(0, int(q * len(xs)) - 1)]


def upper_tail(xs: list[float], q: float) -> float:
    xs = sorted(xs)
    return xs[min(len(xs) - 1, int((1 - q) * len(xs)))]


def compare(old: dict, new: dict, alpha: float, trials: int, seed: int, tag: str = "") -> dict:
    """Every bar comes from resampling whole graded verdicts, case by case, out of both batches pooled, so items that
    move together in one review and findings that come in clumps keep their spread. Nothing about a review is assumed
    independent or Poisson."""
    if {k: (c["control"], c["items"]) for k, c in old["cases"].items()} != \
            {k: (c["control"], c["items"]) for k, c in new["cases"].items()}:
        raise KitError("the two batches were scored on different case sets: compare batches of one case set")
    ov, nv = by_case(old), by_case(new)
    thin_old = sorted(c for c in ov if len(ov[c]) < 2)
    thin_new = sorted(c for c in nv if len(nv[c]) < 2)
    keep = sorted(c for c in ov if c not in thin_old and c not in thin_new)
    fails = [c for c in set(thin_new) - set(thin_old) if new["cases"][c]["attempted"] - new["cases"][c]["void"] >= 2]
    if tag and len(keep) < 2 and not fails:
        raise KitError(f"fewer than 2 cases tagged {tag} have 2 graded reviews in both batches; thin: "
                       f"{', '.join(sorted(set(thin_old) | set(thin_new))) or 'none'}")
    if not keep and not fails:
        raise KitError("no case has 2 graded reviews in both batches: there is nothing to compare")
    rng = random.Random(seed)
    q = alpha / (len(COUNTS) + 2)

    def stats(o: dict, n: dict) -> list[float]:
        e = sum(sum(v["score"] for v in n[c]) / len(n[c]) - sum(v["score"] for v in o[c]) / len(o[c]) for c in keep)
        go, gn = sum(len(o[c]) for c in keep), sum(len(n[c]) for c in keep)
        rates = [sum(count_of(v, k) for c in keep for v in n[c]) / gn - sum(count_of(v, k) for c in keep for v in o[c]) / go
                 if go and gn else 0.0 for _, k in COUNTS]
        return [e] + rates

    null = []
    for _ in range(trials):
        o, n = {}, {}
        for c in keep:
            pool = ov[c] + nv[c]
            o[c] = [rng.choice(pool) for _ in ov[c]]
            n[c] = [rng.choice(pool) for _ in nv[c]]
        null.append(stats(o, n))
    obs = stats(ov, nv)
    e_old = sum(sum(v["score"] for v in ov[c]) / len(ov[c]) for c in keep)
    tests = [{"name": "E, summed case means", "old": e_old, "new": e_old + obs[0], "diff": obs[0],
              "bar": lower_tail([t[0] for t in null], q)}]
    tests[0]["loss"] = tests[0]["diff"] < tests[0]["bar"]
    gain = None
    if tag:
        gain = {"name": f"E gain on the cases tagged {tag}", "old": e_old, "new": e_old + obs[0], "diff": obs[0],
                "bar": upper_tail([t[0] for t in null], GAIN_TAIL)}
        gain["gain"] = gain["diff"] > gain["bar"]
    go, gn = sum(len(ov[c]) for c in keep), sum(len(nv[c]) for c in keep)
    for i, (name, keys) in enumerate(COUNTS, 1):
        o = sum(count_of(v, keys) for c in keep for v in ov[c])
        n = sum(count_of(v, keys) for c in keep for v in nv[c])
        bar = upper_tail([t[i] for t in null], q)
        tests.append({"name": name + " per graded review", "old": o / go if go else 0.0, "new": n / gn if gn else 0.0,
                      "diff": obs[i], "bar": bar, "loss": obs[i] > bar, "totals": [o, n]})
    # Coverage: the share of the runs the kit did not void that reached a graded verdict. A change that makes reviews
    # fail or time out loses there, even when the verdicts it does post score well. A void is a failed install or a
    # read outside the replay, such as the operator's own checkout or a global install; the lane checkout's installed
    # source and the served sibling clones are inside it. A void is a limit of the kit, reported but not a loss.
    live = lambda a, c: a["cases"][c]["attempted"] - a["cases"][c]["void"]
    ao = sum(live(old, c) for c in ov) or sum(map(len, ov.values()))
    an = sum(live(new, c) for c in nv) or sum(map(len, nv.values()))
    ko, kn = sum(map(len, ov.values())), sum(map(len, nv.values()))
    p = (ko + kn) / (ao + an) if ao + an else 0.0
    sim = [sum(rng.random() < p for _ in range(an)) / an - sum(rng.random() < p for _ in range(ao)) / ao
           for _ in range(trials)] if ao and an else [0.0]
    cov = {"name": "Share of runs graded", "old": ko / ao if ao else 0.0, "new": kn / an if an else 0.0,
           "bar": lower_tail(sim, q), "totals": [[ko, ao], [kn, an]]}
    cov["diff"] = cov["new"] - cov["old"]
    failed_thin = sorted(c for c in set(thin_new) - set(thin_old) if live(new, c) >= 2)
    cov["loss"] = cov["diff"] < cov["bar"] or bool(failed_thin)
    tests.append(cov)
    graded = {c: [len(ov[c]), len(nv[c])] for c in ov}
    void = [sum(c["void"] for c in old["cases"].values()), sum(c["void"] for c in new["cases"].values())]
    return {"alpha": alpha, "trials": trials, "seed": seed, "thin_old": thin_old, "thin_new": thin_new,
            "thin_failed": failed_thin, "void": void, "graded": graded,
            "tests": tests, "loss": any(t["loss"] for t in tests), "tag": tag or None, "gain": gain}


def compare_report(res: dict, arm: str) -> str:
    k = len(res["tests"])
    on = f", the cases tagged {res['tag']}" if res.get("tag") else ""
    lines = ["# Replay compare", "",
             f"Arm {arm}{on}. Each of the {k} bars is the {100 * res['alpha'] / k:.2g}% tail of what two batches of an unchanged "
             f"arm show, from resampling whole graded reviews case by case out of both batches pooled ({res['trials']} "
             f"trials, seed {res['seed']}): an unchanged arm reads as a loss at most about {100 * res['alpha']:.2g}% of the "
             "time.", "", "| Test | old | new | Loss if | Result |", "| --- | --- | --- | --- | --- |"]
    for t in res["tests"]:
        if t["name"].startswith("E"):
            cond = f"new − old < {t['bar']:.2f}"
        elif t["name"].startswith("Share"):
            cond = f"new − old < {t['bar']:.2f}, or a case thin only in new with 2 runs not void"
        else:
            cond = f"new − old > {t['bar']:.2f}"
        old = f"{t['old']:.2f}" + (f" ({t['totals'][0]})" if "totals" in t and not t["name"].startswith("Share") else "")
        new = f"{t['new']:.2f}" + (f" ({t['totals'][1]})" if "totals" in t and not t["name"].startswith("Share") else "")
        if t["name"].startswith("Share"):
            old, new = f"{t['totals'][0][0]}/{t['totals'][0][1]}", f"{t['totals'][1][0]}/{t['totals'][1][1]}"
        lines.append(f"| {t['name']} | {old} | {new} | {cond} | {t['diff']:+.2f}, {'LOSS' if t['loss'] else 'pass'} |")
    g = res.get("gain")
    if g:
        lines += ["", f"Gain test: {g['name']}, new − old {g['diff']:+.2f} against {g['bar']:.2f}, the "
                  f"{100 * GAIN_TAIL:.0f}% upper tail of the same resampled null whatever the alpha: "
                  f"{'GAIN' if g['gain'] else 'no gain'}. Reported only: it does not change the exit code."]
    e = res["tests"][0]
    share = f", {100 * -e['bar'] / e['old']:.0f}% of old E" if e["old"] else ""
    lines += ["", f"Detectable: E catches a real drop about half the time only when it exceeds {-e['bar']:.2f}{share}; "
              + "; ".join(f"{t['name'].split(' per')[0].lower()} only a rise above {t['bar']:.2f} per review"
                          for t in res["tests"][1:-1]) + ". More runs per batch narrow every bar.",
              "", "Graded reviews per case, old/new: " + ", ".join(f"{c} {o}/{n}" for c, (o, n) in sorted(res["graded"].items())) + ".",
              f"Thin (fewer than 2 graded reviews), left out of E and the counts: old {', '.join(res['thin_old']) or 'none'}; "
              f"new {', '.join(res['thin_new']) or 'none'}.",
              f"Void runs (a failed install, or a read outside the replay), old/new: {res['void'][0]}/{res['void'][1]}. Not a "
              "loss: they are left out of the share of runs graded. The lane checkout's installed source and the served "
              "sibling clones are inside the replay.", "", "Result: " + ("LOSS." if res["loss"] else "no loss.")]
    return "\n".join(lines) + "\n"


def cmd_compare(a) -> int:
    od, nd = Path(a.old).resolve(), Path(a.new).resolve()
    old, new = batch_arm(od, a.arm), batch_arm(nd, a.arm)
    if a.tag:
        old, new = tagged(old, a.tag, od), tagged(new, a.tag, nd)
        if not old["cases"] and not new["cases"]:
            raise KitError(f"no case carries the tag {a.tag}")
    res = compare(old, new, a.alpha, a.trials, a.seed, a.tag)
    text = compare_report(res, a.arm)
    suffix = f"-{a.tag}" if a.tag else ""
    (nd / f"compare{suffix}.json").write_text(json.dumps(res, indent=1))
    (nd / f"compare{suffix}.md").write_text(text)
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
    p = sub.add_parser("score"); p.add_argument("cases"); p.add_argument("out"); p.add_argument("--tag", choices=TAGS, default="")
    p = sub.add_parser("calibrate"); p.add_argument("cases"); p.add_argument("grade_dir"); p.add_argument("out")
    p = sub.add_parser("compare"); p.add_argument("old"); p.add_argument("new"); p.add_argument("--arm", default="lane")
    p.add_argument("--alpha", type=float, default=0.05); p.add_argument("--trials", type=int, default=4000)
    p.add_argument("--seed", type=int, default=1); p.add_argument("--tag", choices=TAGS, default="")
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
