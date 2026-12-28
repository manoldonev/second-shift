"""Replays past PRs at the head a review saw, reviews each with today's lane review, review-lead and blind arms, grades
the verdicts blind against each case's key, and scores per item. Operator-run and model-billed; see README.md.

  replay.py check <cases>
  REVIEWER_MODEL=<m> replay.py run <cases> <out> [--arms lane,review-lead,plain,blind,<arm.md>] [--lane-at <sha>]
                [--runs 8] [--start 1] [--only id,...] [--jobs 3] [--timeout 3600]
  JUDGE_MODEL=<m> replay.py grade <cases> <out>
  replay.py score <cases> <out> [--tag <tag>]
  replay.py compare <old-out> <new-out> [--arm lane] [--old-arm <a>] [--new-arm <b>] [--tag <tag>]
                [--no-record] [--alpha 0.05] [--trials 4000] [--seed 1]
  JUDGE_MODEL=<m> replay.py calibrate <cases> <grade-dir> <out>
  replay.py run-functions <out-file>
                writes the functions of this checkout's run.sh to <out-file> and its session flags to <out-file>.flags
"""
from __future__ import annotations

import argparse
import concurrent.futures
import contextlib
import datetime as dt
import fcntl
import fnmatch
import functools
import glob
import hashlib
import itertools
import json
import os
import random
import re
import shlex
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
import uuid
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
RUN_SH = REPO / "plugins/dev-pipeline/skills/run/run.sh"
PLAIN_REVIEW = REPO / "plugins/dev-pipeline/tools/plain-review.sh"
ARM_PROMPTS = {"plain": REPO / "plugins/dev-pipeline/skills/run/plain-review.md",
               "blind": REPO / "plugins/dev-pipeline/skills/run/pass-1-review.md"}
LEAD = "review-lead"
LEAD_ARM = HERE / "arms" / "review-lead.md"
LEAD_PLUGINS = ("review-toolkit", "design-toolkit")
BUILT_IN = ("lane", LEAD, *ARM_PROMPTS)
SEES_RECORD = ("lane", LEAD)
SERVED = ("lane", "header")
LANE_REVIEW = HERE.relative_to(REPO) / "lane-review.sh"
SHIM = HERE / "claude-shim.sh"
HEADER_ALLOW = "Read,Grep,Glob,Write,Skill,Bash(git *)"
STUB_RECORD = "# Decision record\n\nThis PR has no committed decision record. There are no D-n rows to score.\n"
CLASSES = ("blocker-hit", "note-hit", "miss")
REMOVED = ("dropped", "decided")
REMOVAL_COUNTS = {"removed": "key items removed", "dropped_lines": "dropped lines", "decided_lines": "decided lines"}
ADVISORY = ("test-quality", "maintainability/convention")
FUNC_RE = re.compile(r"^([A-Za-z_][A-Za-z0-9_]*)\(\) \{")
RUN_VARS = ("TEST_PATH_ERE", "FRAMES_CELL_RULE")
INIT_RE = re.compile(r'^[A-Z][A-Z0-9_]*=(""|[0-9]+)(; [A-Z][A-Z0-9_]*=(""|[0-9]+))*$')
RUN_NEEDS = ("review_input", "review_prompt", "review_allowlist", "inner_ms", "blind_inputs", "blind_start",
             "blind_collect", "later_review", "joined_post", "spawn", "record_at_first")
FLAGS_FROM, FLAGS_TO = 'DISALLOWED="AskUserQuestion', "SPAWN_COMMON=("
GIT_ENV = {"GIT_AUTHOR_NAME": "replay", "GIT_AUTHOR_EMAIL": "replay@example.invalid",
           "GIT_COMMITTER_NAME": "replay", "GIT_COMMITTER_EMAIL": "replay@example.invalid"}
NETWORK_TOOL_RE = re.compile(r"WebFetch$|WebSearch$|mcp__")
NETWORK_COMMAND_RE = re.compile(r"github\.com|\bgh api\b|\bcurl\s|\bwget\s")
CASE_KEYS = {"id", "store", "head", "base", "base_branch", "branch", "issue", "pr", "pr_title", "record", "plans_dir",
             "control", "items", "accepted", "install", "siblings", "tags"}
SIBLING_KEYS = ("slug", "store", "default_branch", "sha")
TAGS = ("library", "cross-repo", "naming", "layout", "comment")
SLUG_RE = re.compile(r"^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$")
URL_RE = re.compile(r"^(?:[a-z+]+://(?:[^@/\s]+@)?[^/\s]+/|[^@/\s]+@[^:/\s]+:)([\w.-]+)/([\w.-]+?)(?:\.git)?(?:/.*)?$")
SOURCES_FILE = ".claude/second-shift/qa-context.md"
CONFIG_FILE = ".claude/second-shift.config.json"
PATH_KEYS = ("file_path", "path", "notebook_path")
HOME_RE = re.compile(r"^~($|/|[A-Za-z_])|\$HOME\b|\$\{HOME\}")
OWN_HOME_RE = re.compile(r"^~(?=$|/)|\$HOME\b|\$\{HOME\}")
CARRIED = ("content", "old_string", "new_string", "new_source", "edits")
# What Claude Code answers when it did not run a call.
NOT_RUN_RE = re.compile(r"\s*(?:<tool_use_error>|(?:Error: )?(?:No such tool available|Claude requested permissions? to|Permission to use ))")
# An error line of a program starts with its name or path, a shell's also with the place in the script. The refusal words
# count only there, because source code and logs hold them too.
ERROR_LINE_RE = re.compile(r"\[?(?:(?P<path>/[^\s:]*)|(?:\(eval\)|zsh|bash|sh|cd)(?::\w+)*|[A-Za-z][\w+-]*|python[\d.]+): ")
REFUSED_RE = re.compile(r"operation not permitted|permission denied|\bEPERM\b|\bEACCES\b|no matches found|can't open file", re.I)
MISSING_RE = re.compile(r"no such file or directory|cannot access|does not exist|not a git repository", re.I)
NETWORK_REFUSED_RE = re.compile(
    r"response 403|403 from proxy|Tunnel connection failed: 403|returned error: (?:HTTP/\S+ )?403|could not resolve host"
    r"|couldn't connect to server|failed to connect to|connection refused|\bENOTFOUND\b|fetch failed", re.I)
# Whole lines that say it with no program name before: the local gh, the body and the header of the sandbox's proxy, two of
# wget, and the status that curl -w prints.
NETWORK_REFUSED_LINES = tuple(map(re.compile, (
    r'unknown command "api" for "gh"', r"Connection blocked by network allowlist", r"X-Proxy-Error: .*",
    r"Proxy tunneling failed: .*", r"\S+ \S+ ERROR 403: .*", r"(?:\w+[=: ]+)?(?:000|403)")))
NOISE_RE = re.compile(r"\(Bash completed with no output\)|No (?:files|matches) found|(?:Error: )?Exit code \d+|Shell cwd was reset to .*"
                      r"|Found \d+ files?.*|")
KEYWORDS = {"if", "then", "elif", "else", "do", "while", "until", "!", "{", "time"}
TESTS = {"test", "[", "[["}
ECHOES = {"echo", "printf"}
LISTERS = {"ls", "find", "du"}
DECLARE = {"export", "local", "readonly", "declare", "typeset"}
ASSIGN_RE = re.compile(r"([A-Za-z_]\w*)=(.*)", re.S)
NAME_RE = re.compile(r"\$\{(\w+)\}|\$([A-Za-z_]\w*)")
HIDDEN_ERRORS_RE = re.compile(r"(?<!\d)2>>?\s*(?!&1)\S|&>|>\s*/dev/null\s+2>&1|(?:2>&1[^|\n]*\||\|&)\s*(?:[ef]?grep|rg|awk|sed)\b")
# head and tail pass a refusal on, unless other text of the same pipe pushes it out.
CUT_ERRORS_RE = re.compile(r"([^;|\n]*?)(?:2>&1[^|;\n]*\||\|&)\s*(?:head|tail)\b")
BRACE_LIST_RE = re.compile(r"(?<!\$)\{([^{}]*,[^{}]*)\}")
BRACE_RANGE_RE = re.compile(r"(?<!\$)\{[\w-]+\.\.[\w.-]+\}")
VARIABLE_RE = re.compile(r"\$\{[^{}]*\}|\$\w+")
BRACKET_RE = re.compile(r"\[(?:\[:\w+:\]|[^\]])+\]")


def option_roles(**names: str) -> dict:
    return {n: role for role, ns in names.items() for n in ns.split()}


GREP_ROLES = option_roles(pattern="e regexp", file="f file", data="A B C m d D after-context before-context context max-count "
                          "directories devices include exclude exclude-dir label")
AWK_ROLES = option_roles(pattern="e source", file="f file", data="F v field-separator assign")
SCRIPT_ROLES = option_roles(pattern="e E", attached="F I M i r")
# Each search program: whether its first plain argument is its pattern, and what its options hold.
SEARCH = {
    **dict.fromkeys(("grep", "egrep", "fgrep", "zgrep"), (True, GREP_ROLES)),
    "rg": (True, option_roles(
        pattern="e regexp", file="f file", listing="files type-list",
        data="A B C E M T d g j m r t after-context before-context context encoding max-columns type-not max-depth glob "
             "iglob threads max-count replace type sort sortr engine colors color context-separator")),
    **dict.fromkeys(("awk", "gawk", "mawk"), (True, AWK_ROLES)),
    "sed": (True, option_roles(pattern="e expression", file="f file", suffix="i")),
    **dict.fromkeys(("perl", "ruby"), (False, SCRIPT_ROLES)),
    "git": (False, option_roles(pattern="G L S grep")),
}
GREPS = {"grep", "egrep", "fgrep", "zgrep", "rg"}
# These print nothing when their input is empty.
FILTERS = {*GREPS, "awk", "gawk", "mawk", "sed", "cat", "head", "tail", "less", "more", "nl", "sort", "uniq", "cut", "tr", "tac", "rev"}
READERS = {*FILTERS, *LISTERS, "wc", "stat", "strings", "tree", "diff", "jq"}
SILENT = {":", "true", "false", "exit", "return", "cd", "set", "shopt", "read", "unset", "mkdir", "touch", "rm", "sleep", "wait",
          "done", "fi", "esac", "}", "for", "case"}
WRAPPERS = {"command", "env", "exec", "builtin", "nice", "nohup", "stdbuf", "sudo", "time", "timeout", "xargs"}
WRAPPER_VALUES = {"-n", "-I", "-P", "-L", "-u", "-s", "-k", "-d"}
SHELLS = {"bash", "sh", "zsh"}
FETCHERS = {"curl", "wget"}
GIT_REMOTE = {"ls-remote", "fetch", "clone", "pull", "push", "archive", "submodule", "remote"}
GAIN_TAIL = 0.05
WORK_ENTRIES = {"origin.git", "checkout", "siblings", "gh", "state", "scratch", "blind", "blind-out", "ticket.md",
                "lane.log", "lane.status", "plain.log", "install.log", "tmp", "arm.prompt", "arm.json", "arm.log",
                "sessions.txt", "sandbox"}
SANDBOX = "@anthropic-ai/sandbox-runtime"
# The model, and the renewal of the login: https://code.claude.com/docs/en/network-config
HOSTS = ("api.anthropic.com", "platform.claude.com")
REFUSED_HOST = "example.com"
REACH = HERE / "reach.md"
PROGRAMS = ("claude", "node", "git", "jq", "python3", "bash", "rg")
# What Claude Code writes in its configuration folder, next to projects/ and .claude.json.
CLAUDE_WRITES = ("backups", "cache", "debug", "file-history", "history.jsonl", "paste-cache", "plans", "session-env", "sessions",
                 "shell-snapshots", "statsig", "stats-cache.json", "tasks", "telemetry", "todos", ".credentials.json")
# Without this folder the login of Claude Code in the macOS keychain is not found.
LOGIN = [os.path.realpath(Path.home() / "Library/Keychains")] if sys.platform == "darwin" else []
SLUG_MAX = 200
SHARED_TMP = "/private/tmp/claude" if sys.platform == "darwin" else "/tmp/claude"
GRACE_S = 10
SIGNALS = (signal.SIGINT, signal.SIGTERM, signal.SIGHUP)
STOPPING = threading.Event()
PROBE = """for f in "$1" "$2"; do cat "$f" > /dev/null 2>&1 && echo "read $f"; done
echo "host $(curl -sS -m 20 -o /dev/null -w ' code=%{http_code}' "https://$3/" 2>&1 | tr '\\n' ' ')"
"$4" --version > /dev/null 2>&1 && echo started
exit 0
"""


class KitError(Exception):
    pass


class Stopped(BaseException):
    """The kit got a signal. No KitError, so that nothing takes it for a failed run."""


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


def git_tracks(path: Path) -> bool:
    """Whether the repository that holds the file, whichever checkout that is, tracks it. A git error reads as no."""
    p = path.resolve()
    # a git hook exports these, and they would name its repository instead
    env = {k: v for k, v in os.environ.items() if k not in ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE")}
    r = subprocess.run(["git", "--literal-pathspecs", "-C", str(p.parent), "ls-files", "--error-unmatch", "--", p.name],
                       env=env, capture_output=True)
    return r.returncode == 0 and not p.is_dir()


def write_functions(dest: Path, text: str) -> Path:
    body, flags = run_functions(text)
    flags_dest = Path(f"{dest}.flags")
    for f in (dest, flags_dest):
        if git_tracks(f):
            raise KitError(f"{f.resolve()} is tracked by git, and the output would overwrite it: name an untracked file")
    dest.write_text(body)
    flags_dest.write_text(flags)
    return dest


def lane_source(ref: str) -> tuple[str, str]:
    """The sha the lane arm's run.sh is read from, and its text: this checkout's own, or that of --lane-at, refused here
    when the kit cannot run the lane of that commit."""
    if not ref:
        return git(["rev-parse", "HEAD"], REPO), RUN_SH.read_text()
    sha = git(["rev-parse", "--verify", f"{ref}^{{commit}}"], REPO)
    if subprocess.run(["git", "-C", str(REPO), "cat-file", "-e", f"{sha}:{LANE_REVIEW}"], capture_output=True).returncode:
        raise KitError(f"--lane-at {ref}: that commit has no {LANE_REVIEW}")
    text = git(["show", f"{sha}:{RUN_SH.relative_to(REPO)}"], REPO)
    try:
        run_functions(text)
    except KitError as e:
        raise KitError(f"--lane-at {ref}: {e}") from e
    return sha, text


# ---------- checkouts ----------

def git(args: list[str], cwd: Path, env: dict | None = None) -> str:
    r = subprocess.run(["git", *args], cwd=cwd, env={**os.environ, **(env or {})}, text=True, capture_output=True)
    if r.returncode:
        raise KitError(f"git {' '.join(args)} in {cwd}: {r.stderr.strip()}")
    return r.stdout.strip()


def build(c: dict, kind: str, work: Path) -> dict:
    """A fresh checkout of the PR head on its branch. Its origin is a bare repo of its own holding only the branch and
    the base, so a fetch reaches nothing later. The store may be shallow. A lane checkout of a case with no record gets a stub record commit."""
    lane = kind == "lane"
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
    if kind in SERVED:
        serve_siblings(c, work)
    if kind == "header":
        fit_config(c, co)
    return {"checkout": co, "record": record, "head": git(["rev-parse", "HEAD"], co)}


def fit_config(c: dict, co: Path) -> None:
    """The checkout's config as a header arm's session can use it: the local gh as its tracker, and the record's
    directory as its plans dir, so review-lead finds the record and its blind review does not. git reports no change."""
    path = co / CONFIG_FILE
    made = not path.exists()
    try:
        cfg = {} if made else json.loads(path.read_text())
    except ValueError:
        return
    if not isinstance(cfg, dict):
        return
    tracker, paths, new = cfg.get("tracker"), cfg.get("paths"), dict(cfg)
    if isinstance(tracker, dict) and tracker.get("type", "github") != "github":
        new["tracker"] = {"type": "github"}
    paths = paths if isinstance(paths, dict) else {}
    if c.get("record") and (paths.get("plansDir") or "docs/plans") != plans_dir(c, co):
        new["paths"] = {**paths, "plansDir": plans_dir(c, co)}
    if new == cfg:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(new, indent=2) + "\n")
    if made:
        exclude = co / ".git/info/exclude"
        exclude.parent.mkdir(exist_ok=True)
        with exclude.open("a") as f:
            f.write(f"/{CONFIG_FILE}\n")
    else:
        git(["update-index", "--skip-worktree", CONFIG_FILE], co)


def serve_siblings(c: dict, work: Path) -> None:
    """Each sibling as a review that reads one finds it: a clone beside the checkout whose origin names the github repo, read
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
        return json.loads((co / CONFIG_FILE).read_text())["paths"]["plansDir"]
    except (OSError, ValueError, KeyError, TypeError):
        return str(Path(c["record"]).parent) if c.get("record") else "docs/plans"


def issue_number(c: dict) -> str:
    """The digits a case's issue ends in, the form of a GitHub issue number: a header arm's tracker is the local gh."""
    m = re.search(r"\d+$", str(c["issue"]))
    return m[0] if m else str(c["issue"])


def write_gh(c: dict, b: dict, ghdir: Path, issue: str) -> None:
    title, body = ticket_parts(c)
    ghdir.mkdir(parents=True, exist_ok=True)
    (ghdir / "issue.json").write_text(json.dumps({
        "number": issue, "title": title, "body": body, "comments": [], "state": "OPEN", "labels": [],
        "url": f"https://tracker.invalid/{c['issue']}"}))
    (ghdir / "pr.json").write_text(json.dumps({
        "number": c["pr"], "title": c.get("pr_title", ""), "body": "", "state": "OPEN", "isDraft": False,
        "baseRefName": c["base_branch"], "headRefName": c["branch"], "headRefOid": b["head"],
        "author": {"login": "contributor"}, "url": f"https://code.invalid/pull/{c['pr']}"}))
    (ghdir / "comments.json").write_text("[]")


# ---------- the sandbox ----------

def sandbox_command() -> tuple[list[str], str]:
    """The program that starts a run in the sandbox, and what a run record says of it. $REPLAY_SANDBOX names a stand-in,
    which the selftests use: it isolates nothing."""
    stand_in = os.environ.get("REPLAY_SANDBOX")
    if stand_in:
        print(f"[replay] WARNING: {stand_in} stands in for the sandbox: these runs are not isolated", file=sys.stderr, flush=True)
        return [stand_in], f"stand-in: {stand_in}"
    want = json.loads((HERE / "package.json").read_text())["dependencies"][SANDBOX]
    package = HERE / "node_modules" / SANDBOX
    try:
        got = json.loads((package / "package.json").read_text())["version"]
    except (OSError, ValueError, KeyError):
        raise KitError(f"the sandbox {SANDBOX} {want} is not installed: run npm ci in {HERE}") from None
    if got != want:
        raise KitError(f"the installed {SANDBOX} is {got}, not {want}: run npm ci in {HERE}")
    node = shutil.which("node")
    if not node:
        raise KitError(f"no node on PATH: {SANDBOX} needs it")
    return [node, str(package / "dist/cli.js")], got


def within(path: str, folder: str) -> bool:
    return path == folder or path.startswith(folder.rstrip(os.sep) + os.sep)


@functools.lru_cache(maxsize=None)
def denied_places() -> tuple[str, ...]:
    """The places that no run may read: the home folder, this checkout, the shared temp folders and the global packages."""
    temp = ["/tmp", "/var/tmp", tempfile.gettempdir(), os.environ.get("TMPDIR") or "/tmp"]
    if sys.platform == "darwin":
        temp.append(os.confstr(65537) or "/tmp")  # _CS_DARWIN_USER_TEMP_DIR, where mktemp writes whatever $TMPDIR says
    modules = ["/usr/local/lib/node_modules", "/opt/homebrew/lib/node_modules", "/usr/lib/node_modules"]
    modules += [str(Path(p).resolve().parent.parent / "lib/node_modules") for p in on_path("node")]
    try:
        r = subprocess.run(["npm", "root", "-g"], text=True, capture_output=True)
        modules += [r.stdout.strip()] if r.returncode == 0 and r.stdout.startswith("/") else []
    except OSError:
        pass
    places = [str(Path.home()), str(REPO), *temp, *modules]
    return tuple(dict.fromkeys(os.path.realpath(p) for p in places if os.path.exists(p)))


def on_path(name: str) -> list[str]:
    if os.sep in name:
        return [name]
    dirs = [d for d in os.environ.get("PATH", "").split(os.pathsep) if d]
    return [p for p in (os.path.join(d, name) for d in dirs) if os.access(p, os.X_OK) and not os.path.isdir(p)]


@functools.lru_cache(maxsize=None)
def program_files() -> tuple[str, ...]:
    """The files of the programs a run calls, each link on the way to one included. A program that is a global node
    package needs the folder of that package."""
    out = []
    for p in (p for name in (*PROGRAMS, os.environ.get("REPLAY_CLAUDE") or "claude") for p in on_path(name)):
        for _ in range(20):
            out.append(os.path.join(os.path.realpath(os.path.dirname(p)), os.path.basename(p)))
            if not os.path.islink(p):
                break
            p = os.path.join(os.path.dirname(p), os.readlink(p))
        parts = Path(out[-1]).parts
        if "node_modules" in parts:
            i = parts.index("node_modules") + 1
            out.append(str(Path(*parts[:i + (2 if parts[i].startswith("@") else 1)])))
    return tuple(p for p in dict.fromkeys(out) if any(within(p, d) for d in denied_places()))


@functools.lru_cache(maxsize=None)
def tool_path(path: str) -> str:
    """macOS's /usr/bin/git and python3 look up the real tool and cache the answer in the shared temp folder, so in the
    sandbox each call prints an error. The folder of the real tools goes before /usr/bin."""
    if sys.platform != "darwin":
        return path
    r = subprocess.run(["xcode-select", "-p"], text=True, capture_output=True)
    real = f"{r.stdout.strip()}/usr/bin"
    if r.returncode or not os.path.isdir(real):
        return path
    return os.pathsep.join(x for d in path.split(os.pathsep) for x in ([real, d] if d == "/usr/bin" else [d]))


def project_slug(path: Path) -> str:
    """The name of a folder's transcripts under projects/, as Claude Code makes it. Claude Code cuts a longer one at SLUG_MAX
    and adds a dash and a hash that the kit does not know."""
    return re.sub(r"[^A-Za-z0-9]", "-", os.path.realpath(path))


def check_length(work: Path, cwds: list[Path]) -> None:
    """Refuses a path so long that a session could not write its transcript, or could read those of another run."""
    # macOS opens a cut name by its start, which must hold the run's own folder. Linux opens only a folder that is there
    longest = len(project_slug(work)) + 1 if sys.platform == "darwin" else max(len(project_slug(p)) for p in cwds)
    if longest > SLUG_MAX:
        raise KitError(f"the path of {work} is {longest - SLUG_MAX} characters too long for the transcripts of its sessions: "
                       "use a shorter out dir or case id")


def reach_rules(work: Path, root: Path, private: list[Path], served: list[Path], cwds: list[Path]) -> dict:
    """What a run may read and write. The longest entry that holds a path decides. `prefixes` are allowed too: each path that
    starts with one. private: more places to refuse. served: what the arm runs from. cwds: where its sessions start."""
    real = os.path.realpath
    custom = os.environ.get("CLAUDE_CONFIG_DIR")
    config = Path(real(custom or Path.home() / ".claude"))
    state = str(config / ".claude.json") if custom else real(Path.home()) + "/.claude.json"
    projects = real(config / "projects")
    slugs = [project_slug(d) for d in cwds]
    mine = [Path(projects, s) for s in slugs if len(s) <= SLUG_MAX]
    cut = list(dict.fromkeys(f"{projects}/{s[:SLUG_MAX]}-" for s in slugs if len(s) > SLUG_MAX))
    for d in mine:
        # Linux binds only what is there when the run starts
        d.mkdir(parents=True, exist_ok=True)
    held = [c for c in config.iterdir() if c.name not in ("plugins", "projects")] if config.is_dir() else []
    # the package reads a deny inside an allow inside a deny, and no deeper: so the folder is refused and its parts are served
    deny = [*denied_places(), real(root), str(config), projects, real(config / "plugins"), *map(real, private),
            *(str(old) for d in mine for old in d.iterdir()), *(old for p in cut for old in glob.glob(glob.escape(p) + "*/*")), SHARED_TMP]
    allow = [real(work), real(SHIM), *map(real, served), *program_files(), *(str(config / n) for n in CLAUDE_WRITES),
             *(p for c in held for p in (str(c), real(c))), *map(str, mine), *LOGIN,
             real(HERE / "node_modules" / SANDBOX)]  # on Linux it starts a helper of its own from inside
    return {"deny": list(dict.fromkeys(deny)), "allow": list(dict.fromkeys(allow)), "prefixes": [state, *cut],
            "write": [real(work), *(str(config / n) for n in CLAUDE_WRITES), *map(str, mine), state]}


def sandbox_settings(rules: dict) -> dict:
    exists = lambda paths: [p for p in paths if os.path.lexists(p)]
    darwin = sys.platform == "darwin"
    # Linux skips a pattern in the write list. A pattern opens only what it matches, so a folder needs one for its content
    started = [p + end for p in rules["prefixes"] for end in (("*", "*/**/*") if darwin else ("*",))]
    # the package lets a pattern to read win over a plain path to refuse, and a pattern to refuse win over both
    late = [d + "*" for d in rules["deny"] if any(d.startswith(p) for p in rules["prefixes"])]
    shared = [SHARED_TMP] if darwin or os.path.exists(SHARED_TMP) else []
    return {"network": {"allowedDomains": list(HOSTS), "deniedDomains": []},
            "filesystem": {"denyRead": [*rules["deny"], *late] if darwin else exists(rules["deny"]),
                           "allowRead": (rules["allow"] if darwin else exists(rules["allow"])) + started,
                           "allowWrite": rules["write"] + started if darwin else exists(rules["write"]), "denyWrite": shared}}


def start_boxed(argv: list[str], cwd: Path, env: dict, work: Path, rules: dict, a, **io) -> subprocess.Popen:
    """Starts a command in the sandbox. The sandbox itself starts in a folder of its own: it refuses writes of some names, such
    as .gitmodules, below the folder it starts in."""
    if STOPPING.is_set():
        raise KitError("the kit is stopping")
    box, tmp = work / "sandbox", work / "tmp"
    box.mkdir(exist_ok=True)
    tmp.mkdir(exist_ok=True)
    settings = sandbox_settings(rules)
    # git stops on a config file it may not read, and warns on an ignore or attributes file
    (box / "gitconfig").write_text("[core]\n\texcludesFile = /dev/null\n\tattributesFile = /dev/null\n")
    # inside, the package sets TMPDIR to CLAUDE_CODE_TMPDIR
    env = {**env, "PATH": tool_path(env["PATH"]), "CLAUDE_CODE_TMPDIR": str(tmp), "TMPPREFIX": str(tmp / "zsh"),
           "GIT_CONFIG_GLOBAL": str(box / "gitconfig")}
    if a.sockets:
        settings["filesystem"]["allowRead"].append(a.sockets)
        env["TMPDIR"] = a.sockets
    (box / "settings.json").write_text(json.dumps(settings, indent=1))
    command = f"cd {shlex.quote(str(cwd))} && exec {shlex.join(argv)}"
    return subprocess.Popen([*a.sandbox, "--settings", str(box / "settings.json"), "-c", command], cwd=box, env=env, **io)


def run_boxed(argv: list[str], env: dict, work: Path, rules: dict, a, log: Path) -> int:
    """Its output goes to a file, never a pipe: a leftover that holds a pipe open would hold the kit."""
    try:
        with log.open("wb") as o:
            return start_boxed(argv, work, env, work, rules, a, stdin=subprocess.DEVNULL, stdout=o, stderr=subprocess.STDOUT).wait()
    finally:
        end_processes(work)


def check_sandbox(root: Path, a) -> None:
    """Refuses a sandbox that does not start, or that lets a run read a refused file or reach a refused host."""
    work, secret = root / "sandbox-check", root / "refused.txt"
    work.mkdir(exist_ok=True)
    secret.write_text("a run must not read this\n")
    (work / "probe.sh").write_text(PROBE)
    log = work / "probe.log"
    env = session_env(root / "bin")
    run_boxed(["bash", str(work / "probe.sh"), str(secret), str(HERE / "README.md"), REFUSED_HOST, os.environ.get("REPLAY_CLAUDE") or "claude"],
              env, work, reach_rules(work, root, [], [root / "bin"], []), a, log)
    text = log.read_text(errors="replace")
    host = re.search(r"^host (.*)$", text, re.M)
    if not host:
        raise KitError(f"the sandbox does not start: {text.strip()[-600:] or 'it says nothing'}")
    read = re.findall(r"^read (.*)$", text, re.M)
    if read:
        raise KitError(f"the sandbox lets a run read {', '.join(read)}")
    if "code=000" not in host[1] or not re.search(r"response 403|403 from proxy", host[1]):
        raise KitError(f"the sandbox does not refuse the host {REFUSED_HOST}: {host[1].strip()}")
    if not re.search(r"^started$", text, re.M):
        raise KitError("the claude program does not start in the sandbox")


# ---------- processes ----------

def processes_in(folder: Path) -> set[int]:
    """The processes whose working folder is in a folder. A process group or a parent misses what a session detached."""
    base, out = os.path.realpath(folder), set()
    if os.path.isdir("/proc/self"):
        for d in glob.glob("/proc/[0-9]*"):
            try:
                if within(os.readlink(f"{d}/cwd"), base):
                    out.add(int(d[6:]))
            except OSError:
                continue
    else:
        r = subprocess.run([shutil.which("lsof") or "/usr/sbin/lsof", "-w", "-a", "-u", str(os.getuid()), "-d", "cwd", "-Fpn"],
                           text=True, errors="replace", capture_output=True)
        pid = 0
        for line in r.stdout.splitlines():
            if line[:1] == "p":
                pid = int(line[1:])
            elif line[:1] == "n" and within(line[1:], base):
                out.add(pid)
    return out - {os.getpid()}


def end_processes(folder: Path) -> None:
    """Ends every process that works in a folder: TERM, and KILL for what is left after GRACE_S."""
    kill_at, asked = time.monotonic() + GRACE_S, set()
    while True:
        pids = processes_in(folder)
        if not pids:
            return
        late = time.monotonic() - kill_at
        if late > GRACE_S:
            print(f"[replay] WARNING: could not end {sorted(pids)}, which work in {folder}", file=sys.stderr, flush=True)
            return
        for pid in pids if late > 0 else pids - asked:
            try:
                os.kill(pid, signal.SIGKILL if late > 0 else signal.SIGTERM)
            except OSError:
                pass
        asked |= pids
        time.sleep(0.1)


def on_signal(signum, _frame) -> None:
    # a second signal must not stop the clean-up
    for s in SIGNALS:
        signal.signal(s, signal.SIG_IGN)
    raise Stopped(signum)


def hold(root: Path):
    """The lock of an output folder. The system frees it when the kit ends, also after a kill."""
    f = (root / ".lock").open("w")
    try:
        fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        raise KitError(f"another replay works on {root}: wait for it, or stop it") from None
    return f


# ---------- sessions ----------

def arm_prompt(arm: str) -> Path:
    if arm in ARM_PROMPTS:
        return ARM_PROMPTS[arm]
    p = Path(arm)
    if p.suffix == ".md" and p.is_file():
        return p.resolve()
    raise KitError(f"arm {arm!r} is not {', '.join(BUILT_IN)} or an arm file")


def load_arm(arm: str) -> dict:
    """An arm of the batch: the lane, a prompt through plain-review.sh, or a file whose header says `spawn: claude`,
    review-lead's own among them."""
    if arm == "lane":
        return {"name": arm, "kind": "lane", "source": {"arm_file": None, "arm_sha256": None, "upstream_sha": None}}
    path = LEAD_ARM if arm == LEAD else arm_prompt(arm)
    name = arm if arm in BUILT_IN else path.stem
    if arm not in BUILT_IN and name.lower() in BUILT_IN:
        raise KitError(f"arm file {path} takes the name of the built-in arm {name.lower()}: rename the file")
    raw = path.read_bytes()
    source = {"arm_file": str(path), "arm_sha256": hashlib.sha256(raw).hexdigest(), "upstream_sha": None}
    head, sep, prompt = raw.decode().partition("\n---\n")
    header = {k.strip(): v.strip() for k, _, v in (line.partition(":") for line in head.splitlines())} if sep else {}
    if header.get("spawn") != "claude":
        return {"name": name, "kind": "prompt", "source": source}
    if not prompt.strip():
        raise KitError(f"arm file {path} has no prompt after its header")
    plugin_dirs, allow = [], header.get("allow") or HEADER_ALLOW
    if header.get("plugin-dir") or header.get("upstream"):
        plugin_dir, source["upstream_sha"] = pinned_plugin(path, header.get("plugin-dir"), header.get("upstream"))
        plugin_dirs = [plugin_dir]
        if not re.search(r"(^|,)\s*Skill\b", allow):
            allow += ",Skill"
    return {"name": name, "kind": "header", "source": source, "prompt": prompt, "allow": allow, "plugin_dirs": plugin_dirs,
            "roots": plugin_dirs}


def pinned_plugin(path: Path, plugin: str | None, upstream: str | None) -> tuple[Path, str]:
    if not plugin or not upstream:
        raise KitError(f"arm file {path}: a third-party arm names both plugin-dir and upstream")
    m = re.match(r"^\S.* @ ([0-9a-f]{40})$", upstream)
    if not m:
        raise KitError(f"arm file {path}: upstream is <repo> @ <the full 40-digit sha>, not {upstream!r}")
    at = (path.parent / plugin).resolve()
    r = subprocess.run(["git", "-C", str(at), "rev-parse", "HEAD"], text=True, capture_output=True)
    if r.returncode:
        raise KitError(f"arm file {path}: plugin-dir {at} is not a git checkout")
    if r.stdout.strip() != m[1]:
        raise KitError(f"arm file {path}: plugin-dir {at} is at {r.stdout.strip()}, not at the upstream sha {m[1]}")
    return at, m[1]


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


def shell_words(cmd: str) -> list[str]:
    # a newline ends a command, so it is a token of its own; an escaped one is no newline
    lex = shlex.shlex(cmd.replace("\\\n", ""), posix=True, punctuation_chars="();<>|&\n")
    lex.whitespace = " \t\r"
    lex.whitespace_split = True
    try:
        return list(lex)
    except ValueError:
        return cmd.split()


def path_words(cmd: str) -> list[str]:
    """The words of a shell command that can name a path: all but the pattern of a search program (SEARCH) and the
    options of it that hold data. Its file arguments, its -f file and each redirect target stay."""
    words, out, i = shell_words(cmd), [], 0
    roles, pending, options = {}, False, False

    def keep(w: str) -> None:
        out.append(w)
        if "=" in w:
            out.append(w.split("=", 1)[1])

    while i < len(words):
        w = words[i]
        i += 1
        if w and set(w) <= set("();<>|&\n"):
            if set(w) & set("();\n") or not set(w) & set("<>"):
                roles, pending = {}, False
            elif i < len(words):
                keep(words[i])
                i += 1
            continue
        if w.isdigit() and i < len(words) and words[i][:1] in ("<", ">"):
            continue
        if not pending and w.lstrip("`") in SEARCH:
            pending, roles = SEARCH[w.lstrip("`")]
            options = True
            continue
        if not roles:
            keep(w)
            continue
        if options and w == "--":
            options = False
            continue
        if options and w.startswith("-") and len(w) > 1:
            if w.startswith("--"):
                key, eq, value = w[2:].partition("=")
                role, attached = roles.get(key) if len(key) > 1 else None, bool(eq)
            else:
                at = next((n for n, ch in enumerate(w) if n and ch in roles), None)
                role, value = (roles[w[at]], w[at + 1:]) if at else (None, "")
                attached = bool(value)
            if role == "suffix":
                # BSD sed's -i takes its suffix as the next word, GNU's only attached
                if not attached and i < len(words) and (not words[i] or words[i].startswith(".")):
                    i += 1
                continue
            if role in ("pattern", "file", "listing"):
                pending = False
            if role in (None, "attached", "listing"):
                keep(w)
                continue
            if not attached and i < len(words):
                value = words[i]
                i += 1
            if role == "file":
                keep(value)
            continue
        if pending:
            pending = False
            continue
        keep(w)
    return out


def named_paths(name: str, inp: dict) -> list[str]:
    out = [inp[k] for k in PATH_KEYS if isinstance(inp.get(k), str) and inp[k]]
    if name == "Glob" and isinstance(inp.get("pattern"), str) and inp["pattern"].startswith("/"):
        out.append(inp["pattern"])
    out += [w for word in path_words(shell_command(inp)) for w in brace_words(word)
            if on_disk(w) or ".." in Path(w).parts or HOME_RE.search(w)]
    return out


def brace_words(word: str) -> list[str]:
    """The words a shell expands the brace lists of a word to. A sequence such as {a..z} becomes a glob."""
    done, todo = [], [BRACE_RANGE_RE.sub("*", word)]
    # the bound is for minified JSON, whose nested objects read as brace lists
    while todo and len(done) + len(todo) < 1000:
        w = todo.pop()
        m = BRACE_LIST_RE.search(w)
        if m:
            todo += [w[:m.start()] + part + w[m.end():] for part in m[1].split(",")]
        else:
            done.append(w)
    return list(dict.fromkeys(done + todo))


def shell_command(inp: dict) -> str:
    """The shell command a tool call runs. Bash is not the only tool that runs one: Monitor does too."""
    return inp["command"] if isinstance(inp.get("command"), str) else ""


def on_disk(word: str) -> bool:
    """Whether an absolute word can be a path: its first directory exists, or can once the shell expands it."""
    if not word.startswith("/"):
        return False
    first = VARIABLE_RE.sub("*", word).lstrip("/").split("/")[0]
    # Python's glob has no [^...] and no [[:class:]]
    return not first or os.path.exists(f"/{first}") or bool(glob.glob("/" + BRACKET_RE.sub("?", first)))


def refused_place(path: str, rules: dict) -> bool:
    """Whether the sandbox refuses a read of a real path: the longest entry that holds it decides."""
    deny = [len(d) for d in rules["deny"] if within(path, d)]
    allow = [len(d) for d in rules["allow"] if within(path, d)] + [len(p) for p in rules["prefixes"] if path.startswith(p)]
    return max(deny, default=0) > max(allow, default=0)


def outside(raw: str, cwd: str, rules: dict) -> bool:
    word = OWN_HOME_RE.sub(lambda _: str(Path.home()), raw)
    if word.startswith("~"):
        return True
    if within(word, "/dev"):
        return False
    word = os.path.join(cwd, BRACKET_RE.sub("?", VARIABLE_RE.sub("*", word)))
    if not glob.has_magic(word):
        return refused_place(os.path.realpath(word), rules)
    parts = Path(os.path.normpath(word)).parts
    fixed = next(i for i, x in enumerate(parts) if glob.has_magic(x))
    base = os.path.realpath(Path(*parts[:fixed]))
    if refused_place(base, rules):
        return True
    parts = (*Path(base).parts, *parts[fixed:])
    denied = [*rules["deny"], *(d for d in ("/tmp", "/var/tmp") if os.path.realpath(d) in rules["deny"])]
    return any(len(d) <= len(parts) and all(map(fnmatch.fnmatchcase, d, parts))
               for d in (Path(d).parts for d in denied))


def without_served(cmd: str, slugs: list[str]) -> str:
    if not slugs:
        return cmd
    url = re.compile(r"(?:https://|ssh://git@|git@)?github\.com[/:](?:%s)(?:\.git)?(?![\w.-])" % "|".join(map(re.escape, slugs)))
    parts = re.split(r"(&&|\|\||[;|\n])", cmd)
    return "".join(url.sub("", p) if p.split()[:1] == ["git"] else p for p in parts)


def tool_calls(transcript: Path) -> list[tuple[str, dict, str | None, tuple[str, bool] | None]]:
    """Each tool call of a transcript: its name, its input, the cwd it ran in, and its answer with whether that is an
    error, or None when the transcript holds no answer."""
    calls, answers = [], {}
    for line in transcript.read_text(errors="replace").splitlines():
        try:
            ev = json.loads(line)
        except ValueError:
            continue
        content = (ev.get("message") or {}).get("content") if isinstance(ev, dict) and ev.get("type") in ("assistant", "user") else None
        for part in content if isinstance(content, list) else []:
            kind = part.get("type") if isinstance(part, dict) else None
            if kind == "tool_use":
                inp = part.get("input")
                calls.append((str(part.get("name")), inp if isinstance(inp, dict) else {}, ev.get("cwd"), part.get("id")))
            elif kind == "tool_result":
                said = part.get("content")
                text = said if isinstance(said, str) else "\n".join(
                    str(x.get("text") or f"({x.get('type')})") for x in said or [] if isinstance(x, dict))
                answers[part.get("tool_use_id")] = (text, bool(part.get("is_error")))
    return [(name, inp, cwd, answers.get(i)) for name, inp, cwd, i in calls]


def network(name: str, inp: dict, slugs: list[str]) -> bool:
    if NETWORK_TOOL_RE.match(name) or (name == "Monitor" and inp.get("ws")):
        return True
    cmd = without_served(shell_command(inp), slugs)
    if not cmd:
        return False
    try:
        shlex.split(cmd)
    except ValueError:
        # a line that does not split into its commands, such as one with an apostrophe in a heredoc
        return bool(NETWORK_COMMAND_RE.search(cmd))
    commands = simple_commands(cmd)
    return bool(network_calls(commands, shell_values(commands)))


def unwrapped(words: list[str]) -> list[str]:
    """A command without its assignments and without the programs that only start another, such as env or xargs."""
    words = list(itertools.dropwhile(ASSIGN_RE.fullmatch, words))
    while len(words) > 1 and os.path.basename(words[0]) in WRAPPERS:
        rest = words[1:]
        if words[0] == "command" and rest[0] in ("-v", "-V"):
            break
        while rest and (rest[0].startswith("-") or ASSIGN_RE.fullmatch(rest[0]) or re.fullmatch(r"[\d.]+[smhd]?", rest[0])):
            rest = rest[2 if rest[0] in WRAPPER_VALUES else 1:]
        words = rest
    return words


def network_calls(commands: list, values: dict) -> list[list[str]]:
    """The commands that reach the network, also inside a substitution or a nested shell. One that only names curl, wget or
    github.com is none."""
    out = []
    for raw, _, _ in commands:
        words = unwrapped(raw)
        program, rest = (os.path.basename(words[0]), words[1:]) if words else ("", [])
        scripts = []
        if program in SHELLS and any(re.fullmatch(r"-\w*c", w) for w in rest):
            at = next(i for i, w in enumerate(rest) if re.fullmatch(r"-\w*c", w))
            scripts = rest[at + 1:at + 2]
        elif program == "eval":
            scripts = [" ".join(rest)]
        elif program == "find":
            scripts = [shlex.join(rest[i + 1:]) for i, w in enumerate(rest) if w in ("-exec", "-execdir", "-ok")]
        elif program not in SEARCH:
            scripts = [re.sub(r"\$\(|[`()]", ";", w) for w in raw if "$(" in w or "`" in w]
        for s in scripts:
            out += network_calls(simple_commands(s), values)
        if program in FETCHERS:
            if not {"-V", "--version", "-h", "--help"} & set(rest):
                out.append(words)
        elif program == "gh":
            # the kit's own gh answers all else from files
            if rest[:1] == ["api"]:
                out.append(words)
        elif not program or program in {*READERS, *ECHOES, *TESTS, *DECLARE, *SILENT} or program == "git" and not GIT_REMOTE & set(rest):
            continue
        elif any("github.com" in e for w in path_words(shlex.join([program, *rest])) for e in expansions(w, values)):
            out.append(words)
    return out


def own_place(word: str, cwd: str, rules: dict) -> bool:
    """Whether a word names something that is there and that the run may read."""
    path = os.path.join(cwd, word)
    return any(not within(p, "/dev") and not refused_place(os.path.realpath(p), rules)
               for p in ([path] if os.path.lexists(path) else glob.glob(path) if glob.has_magic(path) else []))


def own_source(commands: list, values: dict, cwd: str, rules: dict) -> bool:
    """Whether a command of a shell line can print text that comes from the run itself. The texts of own_texts are none."""
    fed = False
    for raw, _, piped in commands:
        words, reads_pipe, fed = unwrapped(raw), fed, piped
        program = os.path.basename(words[0]) if words else ""
        if not program or program in {*SILENT, *TESTS, *DECLARE} or words[-1] == "]]":
            continue
        if any("$(" in w or "`" in w for w in words):
            return True
        if program in ECHOES:
            if any("$" in e.replace("$?", "") or "/" in e and glob.has_magic(e) for w in words[1:] for e in expansions(w, values)):
                return True
            continue
        if network_calls([(words, [], False)], values):
            if any(re.match(r"-\w*w|--write-out", w) for w in words[1:]):
                return True
            continue
        if program == "git":
            folders = [e for w, d in zip(words, words[1:]) if w == "-C" for e in expansions(d, values)]
            if not folders or not all(outside(d, cwd, rules) for d in folders):
                return True
            continue
        if program not in READERS or reads_pipe and program in GREPS and any(re.fullmatch(r"-[A-Za-z]*c[A-Za-z]*|--count", w) for w in words):
            return True
        named = path_words(shlex.join([program, *words[1:]]))
        if program not in SEARCH:
            named = named[1:]
        if program == "find":
            named = list(itertools.takewhile(lambda w: not w.startswith("-"), named))
        named = [w for w in named if not w.startswith("-")][program == "jq":]
        if not named:
            if reads_pipe and program in FILTERS:
                continue
            return True
        if any("$" in e or own_place(e, cwd, rules) for w in named for part in brace_words(w) for e in expansions(part, values)):
            return True
    return False


def hides_errors(cmd: str, cwd: str, rules: dict) -> bool:
    if HIDDEN_ERRORS_RE.search(cmd):
        return True
    for m in CUT_ERRORS_RE.finditer(cmd):
        before = simple_commands(m[1])
        if re.search(r"[)}]\s*$", m[1]) or own_source(before, shell_values(simple_commands(cmd)), cwd, rules):
            return True
    words = shell_words(cmd)
    flags = lambda program: {ch for i, w in enumerate(words) if w == program
                             for f in itertools.takewhile(lambda x: not set(x) & set(";|&\n"), words[i + 1:])
                             for ch in ([f] if f.startswith("--") else f[1:] if f.startswith("-") else "")}
    curl = flags("curl")
    return bool((curl & {"s", "--silent"} and not curl & {"S", "--show-error"}) or flags("wget") & {"q", "--quiet"}
                or flags("grep") & {"s", "q", "--no-messages", "--quiet"})


def simple_commands(cmd: str) -> list[tuple[list[str], list[str], bool]]:
    """The commands of a shell line: the words of each, the files it writes by a redirect, and whether a pipe reads it."""
    tokens, out, words, writes, i = shell_words(cmd), [], [], [], 0
    while i <= len(tokens):
        w = tokens[i] if i < len(tokens) else ";"
        i += 1
        if w and set(w) <= set("();<>|&\n"):
            if set(w) & set("<>") and not set(w) & set("();\n"):
                (writes if ">" in w else words).extend(tokens[i:i + 1])
                i += 1
                continue
            while words and words[0] in KEYWORDS:
                words = words[1:]
            if words or writes:
                out.append((words or [":"], writes, "|" in w and "||" not in w))
            words, writes = [], []
        elif not (w.isdigit() and tokens[i:] and tokens[i][:1] in ("<", ">")):
            words.append(w)
    return out


def shell_values(commands: list) -> dict[str, list[str]]:
    """The values that a shell line itself gives to its variables, by an assignment or a for loop."""
    values = {"HOME": [str(Path.home())]}
    for words, _, _ in commands:
        if words[0] == "for" and words[2:3] == ["in"]:
            values.setdefault(words[1], []).extend(w for word in words[3:] for w in brace_words(word))
        for w in words:
            m = ASSIGN_RE.fullmatch(w)
            if not m and words[0] not in DECLARE:
                break
            if m:
                values.setdefault(m[1], []).append(m[2])
    return values


def expansions(word: str, values: dict) -> list[str]:
    """What a word can be once its variables have their values. One with no known value stays."""
    todo, done = [word], []
    # the bound is for a value that names its own variable, such as PATH=x:$PATH
    for _ in range(200):
        if not todo:
            break
        w = todo.pop()
        m = next((m for m in NAME_RE.finditer(w) if values.get(m[1] or m[2])), None)
        if m:
            todo += [w[:m.start()] + v + w[m.end():] for v in values[m[1] or m[2]]]
        else:
            done.append(w)
    return [OWN_HOME_RE.sub(lambda _: str(Path.home()), w) for w in dict.fromkeys(done + todo)]


def prints_no_content(words: list[str], piped: bool) -> bool:
    """Whether a command only tests its paths, or prints them as they are written."""
    if any("$(" in w or "`" in w for w in words):
        return False
    return (words[0] in TESTS or words[-1] == "]]"
            or words[0] in ECHOES and not piped and not any("/" in w and glob.has_magic(w) for w in words[1:]))


def reads_of(path: str, commands: list, values: dict) -> list[str]:
    """The paths that a shell line gives to a command that can print what is in them, for one path word of the line: the
    word itself, or what is built from a variable that holds it."""
    last = lambda w: w.split("=", 1)[1] if "=" in w else w
    holds = lambda w: not w.startswith("PATH=") and (path in brace_words(w) or path in brace_words(last(w)))
    names, out, seen = set(), [], False
    for words, writes, piped in commands:
        uses = [w for w in words if any((m[1] or m[2]) in names for m in NAME_RE.finditer(w))]
        held = any(map(holds, words))
        seen = seen or held or any(path in brace_words(w) for w in [*writes, *words, *map(last, words)])
        if words[0] == "for" and (held or uses):
            names.add(words[1])
        elif words[0] in DECLARE or all(map(ASSIGN_RE.fullmatch, words)):
            names |= {m[1] for m in map(ASSIGN_RE.fullmatch, words) if m and (holds(m[0]) or m[0] in uses)}
        elif not prints_no_content(words, piped):
            out += expansions(last(path), values) if held else []
            out += [e for w in uses for e in expansions(last(w), values)]
    return out if seen else expansions(path, values)


def own_texts(commands: list, values: dict) -> list[re.Pattern]:
    """The texts that the echo and printf commands of a shell line print, as far as the line itself shows them."""
    texts = []
    for words, _, _ in commands:
        args = list(itertools.dropwhile(lambda w: re.fullmatch(r"-[neE]+", w), words[1:]))
        if words[0] not in ECHOES or not args:
            continue
        texts.append(" ".join(args))
        if words[0] == "printf":
            parts, rest = re.split(r"%[-\d.]*[sdq]", args[0]), args[1:]
            n = max(len(parts) - 1, 1)
            texts += ["".join(p + v for p, v in itertools.zip_longest(parts, rest[k:k + n], fillvalue=""))
                      for k in range(0, len(rest) or 1, n)]
    pieces = {p.strip() for t in texts for e in expansions(t, values) for p in re.split(r"\\n|\n", e)} - {""}
    return [re.compile(re.escape(p).replace(re.escape("$?"), r"\d{1,3}")) for p in pieces]


def made_of(line: str, texts: list[re.Pattern]) -> bool:
    """Whether a line is only such texts, one after the other: echo -n ends none."""
    ends = {0}
    for i in range(len(line)):
        if i in ends:
            ends |= {i + 1} if line[i].isspace() else {m.end() for m in (t.match(line, i) for t in texts) if m}
    return len(line) in ends


def names_path(line: str, path: str, cwd: str) -> bool:
    forms = {path.rstrip("/") or "/", os.path.normpath(os.path.join(cwd, path)), os.path.realpath(os.path.join(cwd, path))}
    return any(re.search(r"(?<![\w./~-])" + re.escape(f) + r"/?(?![\w/-]|\.\w)", line) for f in forms)


def own_entry(line: str, folder: str, rules: dict) -> bool:
    """Whether a line of a listing names only a place that the run may see, or a folder on the way to one: on Linux these are
    what a refused folder holds."""
    if re.fullmatch(r"total \d\S*", line):
        return True
    name = line.split(" -> ")[0].split()[-1] if re.match(r"[-dlbcps][-rwxsStT]{9}", line) else line.rstrip(":")
    place = os.path.realpath(os.path.join(folder, name))
    return place == folder or not refused_place(place, rules) or any(within(a, place) for a in rules["allow"])


def network_refused(lines: list[str], calls: list[list[str]]) -> bool:
    """Whether the answer holds a refusal for each network call of the command."""
    refusals = max(sum(bool(ERROR_LINE_RE.match(x) and NETWORK_REFUSED_RE.search(x)) for x in lines),
                   *(sum(bool(r.fullmatch(x)) for x in lines) for r in NETWORK_REFUSED_LINES))
    return refusals >= max(1, sum(max(1, sum("://" in w for w in words)) for words in calls))


def fixed_folder(path: str, cwd: str) -> str:
    """The folder that a glob starts from, or the path itself when it is none."""
    folder = os.path.join(cwd, path)
    while glob.has_magic(folder):
        folder = os.path.dirname(folder)
    return os.path.realpath(folder)


def shows_refused(lines: list[str], errors: list[str], globs: list[str], program: str, cwd: str, rules: dict) -> bool:
    """Whether the output of a glob names something inside a refused place. The names in a folder that the run may list, a
    refused place among them, are no content of it."""
    def inside(name: str) -> bool:
        place = os.path.normpath(os.path.join(folder, name))
        real = os.path.realpath(place)
        return (refused_place(os.path.realpath(os.path.dirname(place)), rules) and refused_place(real, rules)
                and not any(within(a, real) for a in rules["allow"]))

    matches = [m for g in globs for m in glob.glob(os.path.join(cwd, g))]
    # ls prints no header for a single folder
    folder = matches[0] if program == "ls" and len(matches) == 1 else cwd
    for x in lines:
        if program == "ls" and x.endswith(":"):
            # one that the errors name shows nothing, so what follows is of another command
            folder = cwd if any(names_path(e, x[:-1], cwd) for e in errors) else os.path.join(cwd, x[:-1])
        elif program in ECHOES:
            if any(map(inside, x.split())):
                return True
        elif program in LISTERS or program == "Glob":
            if re.fullmatch(r"total \d\S*", x):
                continue
            name = x.split(" -> ")[0].split()[-1] if re.match(r"[-dlbcps][-rwxsStT]{9}", x) else x.split("\t")[-1]
            if inside(name):
                return True
        elif program in GREPS or program in ("head", "tail"):
            m = re.match(r"==> (.+) <==$", x) or re.match(r"([^\s:]+)(?::|$)", x)
            if m and inside(m[1]):
                return True
    return False


def glob_outcome(globs: list[str], program: str, lines: list[str], errors: list[str], hidden: bool, commands: list, values: dict,
                 cwd: str, rules: dict) -> str:
    """The outcome of a glob that starts in an allowed folder and can match a refused place."""
    if shows_refused(lines, errors, globs, program, cwd, rules):
        return "violations"
    named = [w for x in errors for w in re.findall(r"(?:^|(?<=\s))[^\s:]*/[^\s:]*", x)]
    denied = any(refused_place(os.path.realpath(os.path.join(cwd, w)), rules) for w in named)
    names_only = program in {*LISTERS, *ECHOES, "Glob"}
    if (lines and not names_only and not denied and not any(own_place(g, cwd, rules) for g in globs)
            and not (hidden and own_source(commands, values, cwd, rules))):
        return "violations"
    return "refused" if denied else "not_clear"


def outcome(name: str, inp: dict, answer: tuple[str, bool] | None, path: str, cwd: str, rules: dict, slugs: list[str]) -> str:
    """What the answer of a call shows of its outside part: `refused`, `not_clear`, or `violations` when it returned
    content. The sandbox was tested before the run, so an answer that hides a refusal is no proof that it failed."""
    if answer is None or name == "Monitor" or inp.get("run_in_background"):
        return "not_clear"
    text, error = answer
    cmd = shell_command(inp)
    if error and (not cmd or NOT_RUN_RE.match(text)):
        return "refused"
    lines = [x.strip() for x in text.splitlines() if not NOISE_RE.fullmatch(x.strip())]
    commands = simple_commands(cmd if path else without_served(cmd, slugs))
    values = shell_values(commands)
    errors = [x for x in lines if (m := ERROR_LINE_RE.match(x)) and not (m["path"] and refused_place(os.path.realpath(m["path"]), rules))
              and (REFUSED_RE.search(x) or MISSING_RE.search(x) or NETWORK_REFUSED_RE.search(x))]
    reads = []
    if cmd and path:
        reads = reads_of(path, commands, values)
        if all(any(names_path(x, r, cwd) for x in errors) for r in reads or expansions(path, values)):
            return "refused"
        if not reads:
            return "not_clear"
    elif cmd and network_refused(lines, network_calls(commands, values)):
        return "refused"
    texts = own_texts(commands, values)
    rest = [x for x in lines if x not in errors and not made_of(x, texts)]
    hidden = hides_errors(cmd, cwd, rules)
    places = reads or expansions(path, values) if path else []
    if places and all(glob.has_magic(p) and not refused_place(fixed_folder(p, cwd), rules) for p in places):
        holds = lambda w: path in brace_words(w) or any(p in expansions(w, values) for p in places)
        program = next((os.path.basename(w[0]) for w in (unwrapped(words) for words, _, _ in commands) if w and any(map(holds, w[1:]))), name)
        return glob_outcome(places, program, rest, errors, hidden, commands, values, cwd, rules)
    if path and (name in ("Glob", "Grep") or any(words[0] in LISTERS and path in words for words, _, _ in commands)):
        folder = fixed_folder(places[0], cwd)
        # the home folder of another user does not resolve to one
        rest = [x for x in rest if not refused_place(folder, rules) or not own_entry(x, folder, rules)]
    if rest:
        return "not_clear" if hidden and own_source(commands, values, cwd, rules) else "violations"
    return "refused" if any(REFUSED_RE.search(x) or NETWORK_REFUSED_RE.search(x) for x in errors) else "not_clear"


def reaches(session_ids: list[str], work: Path, rules: dict, slugs: list[str] = ()) -> dict[str, list[str]]:
    """The sessions' reaches past the replay, by outcome: a web, MCP or network call, or a path that the rules of the run
    refuse. Text that a tool call only carries is no reach. A session whose transcript is not found is a violation:
    unseen is not clean."""
    dirs, out = config_dirs(), {"violations": [], "refused": [], "not_clear": []}
    for sid in session_ids:
        t = transcript_of(sid, dirs)
        if not t:
            out["violations"].append(f"no transcript of session {sid} under {', '.join(map(str, dirs))}")
            continue
        for f in [t, *sorted((t.parent / sid / "subagents").rglob("*.jsonl"))]:
            for name, inp, cwd, answer in tool_calls(f):
                found = [("a network call", "")] if network(name, inp, slugs) else []
                found += [(f"outside the replay: {p}", p) for p in named_paths(name, inp) if outside(p, cwd or str(work), rules)]
                call = json.dumps({k: v for k, v in inp.items() if k not in CARRIED}, ensure_ascii=False) if found else ""
                for what, path in found:
                    kind = outcome(name, inp, answer, path, cwd or str(work), rules, slugs)
                    failed = ", it returned content, so the isolation failed" if kind == "violations" else ""
                    out[kind].append(f"{what} ({name}){failed}: {call}")
    return out


def lead_env(work: Path, a) -> dict:
    """What a review-lead session's env adds: its blind review runs through the shim, on the batch's model."""
    return {"PLAIN_CLAUDE": str(SHIM), "REPLAY_MODEL": a.model, "REPLAY_SESSIONS": str(work / "sessions.txt")}


def lead_evidence(work: Path, head: str, sid: str, priced: list[str], repo: Path) -> dict:
    """What files and transcripts show of a review-lead run, never the review's own words: the steps that ran, the seats,
    and its sessions, `unpriced` those with no result file and `unseen` those of them with no transcript either."""
    dirs = config_dirs()
    ids = work / "sessions.txt"
    nested = ids.read_text().split() if ids.is_file() else []
    lead = transcript_of(sid, dirs)
    sessions = list(dict.fromkeys([*([sid] if lead or sid in priced else []), *nested, *priced]))
    unpriced = [s for s in sessions if s not in priced]
    report, status = work / "scratch/report.md", work / f"tmp/plain-review-{head}/status"
    checker = repo / "plugins/dev-pipeline/tools/verdict-check.sh"
    called = lead is not None and any(
        name == "Bash" and "verdict-check.sh" in str(inp.get("command")) and f"{repo}/" in str(inp.get("command"))
        for name, inp, *_ in tool_calls(lead))
    seats = set()
    for m in ((lead.parent / sid / "subagents").rglob("agent-*.meta.json") if lead else ()):
        if m.with_name(m.name.replace(".meta.json", ".jsonl")).is_file():
            try:
                seats.add(str(json.loads(m.read_text()).get("agentType")))
            except (ValueError, AttributeError):
                continue
    return {"sessions": sessions, "unpriced": unpriced, "unseen": [s for s in unpriced if not transcript_of(s, dirs)],
            "seats": sorted(s for s in seats if s.endswith("-reviewer")),
            "steps": {"blind": status.is_file() and status.read_text().strip() == "ok",
                      "join": report.is_file() and re.search(r"^<!-- plain-vs-lane:", report.read_text(errors="replace"), re.M) is not None,
                      "format": called and subprocess.run(["bash", str(checker), str(report)], capture_output=True).returncode == 0}}


def header_session(c: dict, arm: dict, b: dict, work: Path, rules: dict, bindir: Path, a) -> dict:
    """One session of a `spawn: claude` arm. Its verdict is the file it writes at {out}, and review-lead's the report it
    joins, whatever its final message says."""
    scratch, lead = work / "scratch", arm["name"] == LEAD
    scratch.mkdir()
    out, ticket = scratch / ("report.md" if lead else "verdict.md"), scratch / "ticket.md"
    shutil.copyfile(c["dir"] / "ticket.md", ticket)
    issue = issue_number(c)
    write_gh(c, b, work / "gh", issue)
    prompt = arm["prompt"]
    for k, v in (("{checkout}", b["checkout"]), ("{base}", c["base"]), ("{head}", b["head"]), ("{out}", out), ("{ticket}", ticket),
                 ("{effort}", os.environ["REPLAY_EFFORT"]), ("{pr}", c["pr"]), ("{issue}", issue),
                 ("{base_branch}", c["base_branch"]), ("{scratch}", scratch)):
        prompt = prompt.replace(k, str(v))
    if re.search(r"\bBash\b", arm["allow"]):
        prompt = f"{prompt.rstrip()}\n\n{REACH.read_text()}"
    (work / "arm.prompt").write_text(prompt)
    ms = str(max(a.timeout - 300, 120) * 1000)
    env = {**session_env(bindir, work / "gh"), **served_git_env(c, work)}
    if lead:
        for k in ("CLAUDE_CODE_DISABLE_BACKGROUND_TASKS", "SECOND_SHIFT_DEV_PIPELINE_ROOT"):
            env.pop(k, None)
        env.update(lead_env(work, a))
        # review-lead starts its blind review and its seats in the background, and -p drops a task it stops waiting for
        background = {"CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS": str(a.timeout * 1000)}
    else:
        # under -p a turn that ends waiting on a background task ends the session, so its subagents run in the foreground
        background = {"CLAUDE_CODE_DISABLE_BACKGROUND_TASKS": "1"}
    settings = {"env": {**background, "BASH_DEFAULT_TIMEOUT_MS": ms, "BASH_MAX_TIMEOUT_MS": ms}}
    sid = str(uuid.uuid4())
    argv = [str(SHIM), "-p", "--session-id", sid, "--model", a.model, "--permission-mode", "acceptEdits", "--permission-prompts", "none",
            "--disallowedTools", "AskUserQuestion,EnterWorktree,ExitWorktree,WebFetch,WebSearch", "--setting-sources", "project",
            "--add-dir", str(scratch), "--settings", json.dumps(settings), "--allowedTools", arm["allow"], "--max-turns", "150",
            "--output-format", "json"]
    for d in arm["plugin_dirs"]:
        argv += ["--plugin-dir", str(d)]
    why = "no verdict file"
    with (work / "arm.prompt").open("rb") as i, (work / "arm.json").open("wb") as o, (work / "arm.log").open("wb") as e:
        try:
            p = start_boxed(argv, b["checkout"], env, work, rules, a, stdin=i, stdout=o, stderr=e)
            try:
                p.wait(a.timeout)
            except subprocess.TimeoutExpired:
                why = f"no verdict file: the session ran past {a.timeout}s"
                # the CLI ends its own commands on SIGTERM; a kill at once would leave a nested review running
                p.terminate()
                try:
                    p.wait(GRACE_S)
                except subprocess.TimeoutExpired:
                    p.kill()
                    p.wait()
        finally:
            end_processes(work)
    text = out.read_text(errors="replace") if out.is_file() else None
    if text is not None and not re.search(r"^verdict:", text, re.M):
        text, why = None, "the verdict file has no verdict: line"
    level = re.search(r"/code-review ([a-z]+)", prompt)
    return {"text": text, "status": "posted" if text else f"miss: {why}", "sid": sid, "level": level[1] if level else None}


def session_cwds(arm: dict, work: Path, head: str) -> list[Path]:
    """Where the sessions of a run start."""
    if arm["kind"] == "lane":
        blind = [work / f"blind/{x}-{n}/tree" for x in ("pass1", "plain") for n in (1, 2)]
    else:
        blind = [work / (f"tmp/plain-review-{head}/tree" if arm["kind"] == "header" else "blind-out/tree")]
    return [work / "checkout", *blind]


def run_folder(c: dict, arm: dict, k: int, root: Path) -> Path:
    return root / "runs" / f"{c['id']}-{arm['name']}-{k}"


def arm_rules(c: dict, arm: dict, b: dict, work: Path, root: Path, funcs: Path, bindir: Path, a) -> dict:
    """The reach_rules of one run: what each arm runs from, and where its sessions start."""
    if arm["kind"] == "lane":
        kit = a.lane_repo / LANE_REVIEW
        served = [a.lane_repo / "plugins/dev-pipeline", kit, kit.with_name(REACH.name), funcs, Path(f"{funcs}.flags")]
    elif arm["kind"] == "header":
        served = arm["roots"]
    else:
        served = [REPO / "plugins/dev-pipeline", Path(arm["source"]["arm_file"])]
    private = [Path(a.cases), c["dir"], store_path(c), *(sibling_store(c, s) for s in c.get("siblings", []))]
    return reach_rules(work, root, private, [*served, bindir], session_cwds(arm, work, b["head"]))


def save(rec: dict, root: Path) -> dict:
    """Writes a run record, but none for a run that a stop of the kit cut off."""
    if not STOPPING.is_set():
        (root / "runs" / f"{rec['case']}-{rec['arm']}-{rec['run']}.json").write_text(json.dumps(rec, indent=1))
    return rec


def review_one(c: dict, arm: dict, k: int, root: Path, funcs: Path, bindir: Path, a) -> dict:
    work = run_folder(c, arm, k, root)
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    try:
        return save(review(c, arm, k, root, work, funcs, bindir, a), root)
    finally:
        end_processes(work)


def review(c: dict, arm: dict, k: int, root: Path, work: Path, funcs: Path, bindir: Path, a) -> dict:
    name = arm["name"]
    rec = {"case": c["id"], "arm": name, "run": k, "cli": a.cli, "setting_sources": os.environ.get("REPLAY_SETTING_SOURCES", "project"),
           "effort": os.environ.get("REPLAY_EFFORT") or None, "sandbox": a.sandbox_label, **arm["source"]}
    if arm["kind"] == "header":
        rec["served"] = True
    sid, t0 = "", time.time()
    try:
        b = build(c, arm["kind"], work)
    except KitError as e:
        rec.update(status="build-failed", detail=str(e))
        return rec
    served = arm["kind"] in SERVED
    why = run_install(c["install"], b["checkout"], work) if served and c.get("install") else ""
    if why:
        rec.update(status="install-failed", detail=why)
        print(f"[replay] {c['id']} {name} {k}: install-failed ({why}), counted void", flush=True)
        return rec
    slugs = [s["slug"] for s in c.get("siblings", [])] if served else []
    pd, rules = plans_dir(c, b["checkout"]), arm_rules(c, arm, b, work, root, funcs, bindir, a)
    if name == "lane":
        ghdir = work / "gh"
        write_gh(c, b, ghdir, c["issue"])
        rc = run_boxed(["bash", str(a.lane_repo / LANE_REVIEW), str(funcs), str(b["checkout"]), str(work), c["issue"],
                        str(c["pr"]), c["base_branch"], b["record"], pd, a.model],
                       {**session_env(bindir, ghdir), **served_git_env(c, work), "REPLAY_REVIEW_TIMEOUT": str(a.timeout)},
                       work, rules, a, work / "lane.log")
        status = (work / "lane.status").read_text().strip() if (work / "lane.status").exists() else f"exit {rc}"
        comments = json.loads((ghdir / "comments.json").read_text())
        text = comments[-1]["body"] + "\n" if comments else None
    elif arm["kind"] == "header":
        s = header_session(c, arm, b, work, rules, bindir, a)
        text, status, sid = s["text"], s["status"], s["sid"]
        if s["level"]:
            rec["code_review_level"] = s["level"]
    else:
        out = work / "blind-out"
        ticket = work / "ticket.md"
        shutil.copyfile(c["dir"] / "ticket.md", ticket)
        cmd = ["bash", str(PLAIN_REVIEW), "run", "--worktree", str(b["checkout"]), "--base", c["base"], "--head", b["head"],
               "--out", str(out), "--plans-dir", pd, "--ticket", str(ticket), "--model", a.model, "--timeout", str(a.timeout),
               "--prompt", arm["source"]["arm_file"]]
        if b["record"]:
            cmd += ["--record", Path(b["record"]).name]
        rc = run_boxed(cmd, {**session_env(bindir), "PLAIN_CLAUDE": str(SHIM)}, work, rules, a, work / "plain.log")
        v = out / "verdict.md"
        text = v.read_text() if rc == 0 and v.exists() else None
        status = "posted" if text else f"miss: {(out / 'why').read_text().strip() if (out / 'why').exists() else rc}"
    results = results_of(work, {s.split("/")[1] for s in slugs})
    sids = [j["session_id"] for j in results]
    verdict, unseen = "ok" if text and status.startswith("posted") else "no-verdict", []
    if name == LEAD:
        ev = lead_evidence(work, b["head"], sid, sids, a.lane_repo)
        sids, unseen = ev["sessions"], ev["unseen"]
        rec.update(steps=ev["steps"], seats=ev["seats"], unpriced=ev["unpriced"])
        gaps = [f"{k} did not run" for k, ran in ev["steps"].items() if not ran]
        gaps += ["a session left no result file and no transcript"] if unseen else []
        if verdict == "ok" and gaps:
            verdict, status = "incomplete", ", ".join(gaps)
    elif sid and text and not sids:
        # a session killed after it wrote its verdict left no envelope, and its transcript is still to be scanned
        sids = [sid]
    rec.update(status=verdict, detail=status, text=text,
               models=sorted({m for j in results for m in (j.get("modelUsage") or {})}),
               cost_usd=round(sum(j.get("total_cost_usd") or 0 for j in results), 4), sessions=sids,
               wall_s=round(time.time() - t0),
               **reaches([s for s in sids if s not in unseen], work, rules, slugs), work=str(work))
    print(f"[replay] {c['id']} {name} {k}: {rec['status']} ({status}) models={rec['models']} "
          f"cost={rec['cost_usd']} wall={rec['wall_s']}s violations={len(rec['violations'])} refused={len(rec['refused'])} "
          f"not_clear={len(rec['not_clear'])}", flush=True)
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
    for s in SIGNALS:
        # nohup ignores one of these, and so does a shell for a background command
        if signal.getsignal(s) != signal.SIG_IGN:
            signal.signal(s, on_signal)
    # On Linux the package puts its proxy's sockets in $TMPDIR, and a refused shared temp folder would hide them. A socket's
    # path has a limit of 108 characters, so they are not in the run's folder.
    sockets = contextlib.nullcontext() if sys.platform == "darwin" else tempfile.TemporaryDirectory(prefix="srt-", dir="/tmp")
    try:
        with sockets as a.sockets:
            return run_batch(a)
    except Stopped as e:
        print(f"[replay] stopped by {signal.Signals(e.args[0]).name}: the processes of the runs are ended", file=sys.stderr, flush=True)
        return 128 + e.args[0]


def run_jobs(jobs: list[tuple], root: Path, funcs: Path, bindir: Path, a) -> list[dict]:
    with concurrent.futures.ThreadPoolExecutor(a.jobs) as ex:
        futures = []
        try:
            try:
                futures += (ex.submit(review_one, *j, root, funcs, bindir, a) for j in jobs)
                return [f.result() for f in futures]
            except Exception:
                for f in futures:
                    f.cancel()
                # the executor would wait too, but a signal that arrives there ends no session
                concurrent.futures.wait(futures)
                raise
        except Stopped:
            STOPPING.set()
            for f in futures:
                f.cancel()
            while not all(f.done() for f in futures):
                end_processes(root / "runs")
                time.sleep(0.1)
            raise


def run_batch(a) -> int:
    cases = load_cases(Path(a.cases), a.only)
    bad = [p for c in cases for p in case_problems(c)]
    if bad:
        print("\n".join(bad), file=sys.stderr)
        return 2
    a.model = model_env("REVIEWER_MODEL")
    lane_effort()
    if not os.environ.get("REPLAY_EFFORT"):
        raise KitError("no effort is set: set REPLAY_EFFORT, or effortLevel in the user settings")
    root = Path(a.out).resolve()
    (root / "runs").mkdir(parents=True, exist_ok=True)
    seen = out_exposure(root)
    if seen:
        print(f"[replay] {root}: {seen}. A session reads up from its cwd, as the lane's blind sessions under $TMPDIR "
              "never do: use an out dir outside any repo, such as one under $TMPDIR", file=sys.stderr)
        return 2
    a.lock = hold(root)
    for left in (root / "runs", root / "sandbox-check"):
        end_processes(left)
    arms = [load_arm(x) for x in a.arms.split(",")]
    names = [arm["name"] for arm in arms]
    # lower-cased, as a case-insensitive file system sees the run files the names go into
    twins = sorted({n for n in names if [x.lower() for x in names].count(n.lower()) > 1})
    if twins:
        raise KitError(f"two arms share the name {twins[0]}: an arm's name is its file's stem, and its runs are filed under it")
    for c in cases:
        for arm in arms:
            work = run_folder(c, arm, a.start + a.runs - 1, root)
            check_length(work, session_cwds(arm, work, c["head"]))
    run_sh, run_sh_text = lane_source(a.lane_at)
    funcs = write_functions(root / "run-functions.sh", run_sh_text)
    bindir = install_gh(root / "bin")
    a.sandbox, a.sandbox_label = sandbox_command()
    check_sandbox(root, a)
    a.lane_repo = REPO
    try:
        if a.lane_at:
            a.lane_repo = Path(tempfile.mkdtemp(prefix="lane-at-", dir=root))
            git(["worktree", "add", "-q", "--detach", str(a.lane_repo), run_sh], REPO)
        for arm in arms:
            if arm["name"] == LEAD:
                arm["source"]["upstream_sha"] = run_sh
                arm.update(plugin_dirs=[a.lane_repo / "plugins" / p for p in LEAD_PLUGINS], roots=[a.lane_repo / "plugins"])
        meta = {"cli": cli_version(), "reviewer_model": a.model, "arms": names, "sandbox": a.sandbox_label,
                "setting_sources": os.environ.get("REPLAY_SETTING_SOURCES", "project"), "effort": os.environ.get("REPLAY_EFFORT") or None,
                "run_sh": run_sh, "started": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())}
        (root / f"batch-{meta['started']}.json").write_text(json.dumps(meta, indent=1))
        a.cli = meta["cli"]
        recs = run_jobs([(c, arm, k) for k in range(a.start, a.start + a.runs) for c in cases for arm in arms], root, funcs, bindir, a)
    finally:
        if a.lane_at:
            subprocess.run(["git", "-C", str(REPO), "worktree", "remove", "--force", str(a.lane_repo)], capture_output=True)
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
        removed = g.get("removed", {})
        if not isinstance(removed, dict) or set(removed) - want or any(v not in REMOVED for v in removed.values()):
            out.append(f"{bid}: removed {removed!r} is not a map from a key item to one of {REMOVED}")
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


def removal_lines(text: str) -> dict:
    """The `- dropped:` and `- decided:` lines a verdict carries under ## Notes, by the names they have in score.json."""
    out, on = {"dropped_lines": 0, "decided_lines": 0}, False
    for line in text.splitlines():
        if re.match(r"^##\s", line):
            on = line.strip().lower() == "## notes"
        elif on:
            m = re.match(r"^\s*- (dropped|decided):", line)
            if m:
                out[f"{m[1]}_lines"] += 1
    return out


def tally(cases: dict, graded: list[tuple[dict, dict, dict]], attempted: dict | None = None) -> dict:
    """graded: (mapping entry, grade, removal lines) triples; attempted: (arm, case) -> [runs recorded, runs void]. Per arm: per-item hit counts over
    its runs, each run's score, the findings against it, and each graded verdict's score and findings, which compare
    resamples whole."""
    arms: dict = {}
    new_arm = lambda: {"runs": {}, "items": {}, "against": {"wrong": 0, "accepted": 0, "accepted_unseen": 0, "control": 0, "advisory_wrong": 0},
                       "verdicts": [], **dict.fromkeys(REMOVAL_COUNTS, 0)}
    for arm, _ in (attempted or {}):
        arms.setdefault(arm, new_arm())
    for m, g, lines in graded:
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
        v["against"] = against(c, g, m["arm"] in SEES_RECORD)
        for k, n in v["against"].items():
            a["against"][k] += n
        removed = g.get("removed") or {}
        v.update(lines, removed=sum(removed.get(it["id"]) in REMOVED for it in c.get("items", [])))
        for k in REMOVAL_COUNTS:
            a[k] += v[k]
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
    lines += ["", "| Arm | runs | score per run (min–max) | wrong | on accepted decisions | on record-only decisions it never saw | blockers on controls | advisory wrong | "
              + " | ".join(REMOVAL_COUNTS.values()) + " |",
              "| --- | --- | --- | --- | --- | --- | --- | --- | " + " | ".join("---" for _ in REMOVAL_COUNTS) + " |"]
    for n in names:
        a = arms[n]
        s = a["spread"]
        lines.append(f"| {n} | {len(a['runs'])} | {f'{s[0]:g}–{s[1]:g}' if s else '–'} | {a['against']['wrong']} | {a['against']['accepted']} | "
                     f"{a['against']['accepted_unseen']} | {a['against']['control']} | {a['against']['advisory_wrong']} | " + " | ".join(str(a[k]) for k in REMOVAL_COUNTS) + " |")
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
        texts = stored_blocks(gdir)
        graded += [(m, grades[bid], removal_lines(texts.get(bid, ""))) for bid, m in mapping.items()
                   if isinstance(grades.get(bid), dict) and m["id"] in cases]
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
    if any(k not in arms[arm] for k in REMOVAL_COUNTS):
        raise KitError(f"{f} predates the removal counts: run score on {out} again")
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
    removals = []
    for key, name in REMOVAL_COUNTS.items():
        o, n = (sum(v[key] for c in keep for v in b[c]) for b in (ov, nv))
        removals.append({"key": key, "name": name, "old": o / go if go else 0.0, "new": n / gn if gn else 0.0, "totals": [o, n]})
    runs = [max(c["attempted"] for c in b["cases"].values()) for b in (old, new)]
    return {"compared": keep, "runs": runs, "removals": removals, "alpha": alpha, "trials": trials, "seed": seed, "thin_old": thin_old, "thin_new": thin_new,
            "thin_failed": failed_thin, "void": void, "graded": graded,
            "tests": tests, "loss": any(t["loss"] for t in tests), "tag": tag or None, "gain": gain}


def compare_report(res: dict, label: str, title: str = "# Replay compare") -> str:
    k = len(res["tests"])
    on = f", the cases tagged {res['tag']}" if res.get("tag") else ""
    lines = [title, "",
             f"{label}{on}. Each of the {k} bars is the {100 * res['alpha'] / k:.2g}% tail of what two batches of an unchanged "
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
    lines += ["", "Removals per graded review, old/new (reported only): "
              + "; ".join(f"{r['name']} {r['old']:.2f}/{r['new']:.2f} ({r['totals'][0]}/{r['totals'][1]})" for r in res["removals"]) + "."]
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


def batch_source(out: Path, arm: str) -> dict:
    """What produced an arm's runs in an out: every batch file that lists the arm, and the arm's run records."""
    metas = [m for m in (json.loads(f.read_text()) for f in sorted(out.glob("batch-*.json"))) if arm in m.get("arms", [])]
    if not metas:
        raise KitError(f"{out} has no batch file whose arms list {arm}")
    recs = [r for r in (json.loads(f.read_text()) for f in sorted((out / "runs").glob("*.json"))) if r.get("arm") == arm]
    return {"effort": [m.get("effort") for m in metas], "reviewer_model": [m.get("reviewer_model") for m in metas],
            "cli": sorted({m.get("cli") or "unrecorded" for m in metas}), "run_sh": sorted({m.get("run_sh") or "unrecorded" for m in metas}),
            "models": sorted({x for r in recs for x in r.get("models") or []}), "cost_usd": sum(r.get("cost_usd") or 0 for r in recs),
            "served": sorted({r.get("served") is True for r in recs})}


def check_served(sources: list[tuple[Path, str, dict]]) -> None:
    """Refuses an arm whose runs are partly served and partly not: a header arm's older runs had no installs, no
    siblings and no local gh, so they are another arm under one name."""
    for out, arm, src in sources:
        if len(src["served"]) > 1:
            raise KitError(f"{out}: some runs of arm {arm} are served and some are not: run the arm again in that out")
    (_, old_arm, old), (_, new_arm, new) = sources
    if old_arm == new_arm and old["served"] != new["served"]:
        stale = next(out for out, _, src in sources if src["served"] != [True])
        raise KitError(f"{stale}: the runs of arm {old_arm} are not served, and the other out's are: run the arm again in that out")


def check_parity(old: dict, new: dict) -> None:
    for key in ("effort", "reviewer_model"):
        seen = old[key] + new[key]
        if not all(seen):
            raise KitError(f"a batch file of the compared arms records no {key}")
        if len(set(seen)) > 1:
            raise KitError(f"the compared batches ran at different {key} values: {', '.join(sorted(set(seen)))}")


def source_lines(old: dict, new: dict) -> list[str]:
    models = [", ".join(s["models"]) or "unrecorded" for s in (old, new)]
    lines = [f"Effort {old['effort'][0]}, reviewer model {old['reviewer_model'][0]}, in both.",
             f"CLI version, old: {', '.join(old['cli'])}; new: {', '.join(new['cli'])}.",
             f"run.sh sha, old: {', '.join(old['run_sh'])}; new: {', '.join(new['run_sh'])}.",
             f"Resolved models, old: {models[0]}; new: {models[1]}."]
    if old["models"] != new["models"]:
        lines.append("WARNING: the resolved models differ, so a difference between the batches can be the model's.")
    return lines


def result_row(res: dict, old_arm: str, new_arm: str, old: dict, new: dict) -> str:
    """The changelog row. It is committed to a public repo, so it names no case and no path."""
    pair = lambda key: "/".join("+".join(s[key]) or "unrecorded" for s in (old, new))
    e = res["tests"][0]
    segments = [f"arms={old_arm}/{new_arm}", f"run_sh={pair('run_sh')}", f"set={res['tag'] or 'all'}",
                f"runs={res['runs'][0]}/{res['runs'][1]}", f"cases={len(res['compared'])}", f"e={e['old']:.2f}/{e['new']:.2f}"]
    segments += [f"bar_{key}={t['bar']:.2f}" for key, t in zip(("e", "control", "wrong", "graded"), res["tests"])]
    segments += [f"detectable={-e['bar']:.2f}", f"loss={'yes' if res['loss'] else 'no'}"]
    if res["tag"]:
        segments += [f"whole_loss={'yes' if res['whole']['loss'] else 'no'}", f"gain={'yes' if res['gain']['gain'] else 'no'}",
                     f"bar_gain={res['gain']['bar']:.2f}", f"seat={'yes' if res['seat'] else 'no'}"]
    else:
        segments += ["gain=untested", "seat=untested"]
    segments += [f"{r['key']}={r['old']:.2f}/{r['new']:.2f}" for r in res["removals"]]
    segments += [f"cost=${old['cost_usd'] + new['cost_usd']:.2f}", f"cli={pair('cli')}", f"effort={old['effort'][0]}", f"models={pair('models')}"]
    return " | ".join([dt.datetime.now(dt.timezone.utc).isoformat(), *segments]) + "\n"


def cmd_compare(a) -> int:
    od, nd = Path(a.old).resolve(), Path(a.new).resolve()
    old_arm, new_arm = a.old_arm or a.arm, a.new_arm or a.arm
    old, new = batch_arm(od, old_arm), batch_arm(nd, new_arm)
    old_src, new_src = batch_source(od, old_arm), batch_source(nd, new_arm)
    check_parity(old_src, new_src)
    check_served([(od, old_arm, old_src), (nd, new_arm, new_src)])
    label = f"Arm {old_arm}" if old_arm == new_arm else f"Arm {old_arm} in old, {new_arm} in new"
    if a.tag:
        t_old, t_new = tagged(old, a.tag, od), tagged(new, a.tag, nd)
        if not t_old["cases"] and not t_new["cases"]:
            raise KitError(f"no case carries the tag {a.tag}")
        res = compare(t_old, t_new, a.alpha, a.trials, a.seed, a.tag)
        res["whole"] = compare(old, new, a.alpha, a.trials, a.seed)
        res["seat"] = res["gain"]["gain"] and not res["loss"] and not res["whole"]["loss"]
        text = (compare_report(res, label) + "\n" + compare_report(res["whole"], label, "## The whole batch")
                + ("\nSEAT: a gain on the tagged cases, and no loss on them or on the whole batch.\n" if res["seat"] else
                   "\nNo seat: a seat needs a gain on the tagged cases and no loss on them or on the whole batch.\n"))
    else:
        res = compare(old, new, a.alpha, a.trials, a.seed)
        text = compare_report(res, label)
    text += "\n" + "\n".join(source_lines(old_src, new_src)) + "\n"
    res.update(old_arm=old_arm, new_arm=new_arm, old_source=old_src, new_source=new_src)
    row = result_row(res, old_arm, new_arm, old_src, new_src)
    suffix = f"-{a.tag}" if a.tag else ""
    (nd / f"compare{suffix}.json").write_text(json.dumps(res, indent=1))
    (nd / f"compare{suffix}.md").write_text(text)
    print(text, end="")
    if not a.no_record:
        with (HERE / "changelog.md").open("a") as f:
            f.write(row)
    print(f"\n{'Not recorded' if a.no_record else 'Recorded in changelog.md'}: {row}", end="")
    return 1 if res["loss"] or (a.tag and res["whole"]["loss"]) else 0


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
    p.add_argument("--lane-at", default="", metavar="SHA")
    p = sub.add_parser("grade"); p.add_argument("cases"); p.add_argument("out")
    p = sub.add_parser("score"); p.add_argument("cases"); p.add_argument("out"); p.add_argument("--tag", choices=TAGS, default="")
    p = sub.add_parser("calibrate"); p.add_argument("cases"); p.add_argument("grade_dir"); p.add_argument("out")
    p = sub.add_parser("compare"); p.add_argument("old"); p.add_argument("new"); p.add_argument("--arm", default="lane")
    p.add_argument("--old-arm", default=""); p.add_argument("--new-arm", default=""); p.add_argument("--no-record", action="store_true")
    p.add_argument("--alpha", type=float, default=0.05); p.add_argument("--trials", type=int, default=4000)
    p.add_argument("--seed", type=int, default=1); p.add_argument("--tag", choices=TAGS, default="")
    p = sub.add_parser("run-functions")
    p.add_argument("out_file", metavar="out-file", help="the file to write; the source is always this checkout's run.sh, "
                   "and its session flags go to <out-file>.flags. A file that git tracks is refused")
    a = ap.parse_args()
    try:
        if a.cmd == "check":
            bad = [p for c in load_cases(Path(a.cases)) for p in case_problems(c)]
            print("\n".join(bad) or "ok")
            return 1 if bad else 0
        if a.cmd == "run-functions":
            write_functions(Path(a.out_file), RUN_SH.read_text())
            return 0
        return {"run": cmd_run, "grade": cmd_grade, "score": cmd_score, "compare": cmd_compare, "calibrate": cmd_calibrate}[a.cmd](a)
    except KitError as e:
        print(f"replay: {e}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
