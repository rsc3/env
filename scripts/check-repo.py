#!/usr/bin/env python3
"""Repo policy checks for `make lint`.

1. Every tracked config file is covered by exactly one tools.toml entry.
2. Every tools.toml path exists, and every `mise:` source is a key in mise/conf.d.
3. Nothing in denylist.txt appears as a path component.
4. No machine-specific constants or secrets (home paths, /mnt, private IPs,
   email addresses, token patterns) appear in tracked text files.

Run from the repository root: python3 scripts/check-repo.py
"""
import re
import subprocess
import sys
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Files that belong to the repo itself, not to a tool's configuration.
REPO_FILES = {
    ".gitattributes", ".gitignore", "LICENSE", "NOTICE", "README.md", "AGENTS.md", "Makefile",
    "install.sh", "tools.toml", "denylist.txt", "scripts/check-repo.py", "scripts/nvim-smoke.lua",
}
# Third-party licence/notice files and lockfiles are exempt from the content scan.
SCAN_SKIP = ("LICENSE", "nvim-pack-lock.json")

PATTERNS = {
    "home path": re.compile(r"/home/[a-z_][a-z0-9_-]*/"),
    "mounted data path": re.compile(r"(?<![\w.])/(?:mnt|media)/\w"),
    "private IPv4": re.compile(r"\b(?:10\.\d+\.\d+\.\d+|192\.168\.\d+\.\d+|172\.(?:1[6-9]|2\d|3[01])\.\d+\.\d+)\b"),
    "email address": re.compile(r"[\w.+-]+@(?!example\.com\b|github\.com\b)[\w-]+\.[a-z]{2,}", re.I),
    "private key": re.compile(r"BEGIN [A-Z ]*PRIVATE KEY"),
    "token": re.compile(r"\b(?:ghp_|gho_|github_pat_|AKIA|ya29\.|sk-[A-Za-z0-9]{20})"),
}


def tracked_files():
    out = subprocess.run(
        ["git", "ls-files", "--cached", "--others", "--exclude-standard"],
        cwd=ROOT, check=True, capture_output=True, text=True,
    ).stdout.split("\n")
    return sorted(p for p in out if p)


def covered_by(path, entries):
    return [name for name, e in entries.items()
            if any(path == c or path.startswith(c.rstrip("/") + "/") for c in e["config"])]


def main():
    errors = []
    files = tracked_files()
    registry = tomllib.loads((ROOT / "tools.toml").read_text())
    deny = {l.strip() for l in (ROOT / "denylist.txt").read_text().splitlines()
            if l.strip() and not l.startswith("#")}

    mise_keys = set()
    for toml in sorted((ROOT / "mise/conf.d").glob("*.toml")):
        mise_keys |= set(tomllib.loads(toml.read_text()).get("tools", {}))

    for name, e in registry.items():
        if "source" not in e or "config" not in e:
            errors.append(f"tools.toml [{name}]: needs `source` and `config`")
            continue
        kind, _, what = e["source"].partition(":")
        if kind not in {"mise", "rpm", "standalone", "manual"} or not what:
            errors.append(f"tools.toml [{name}]: bad source {e['source']!r}")
        if kind == "mise" and what not in mise_keys:
            errors.append(f"tools.toml [{name}]: {what!r} is not declared in mise/conf.d")
        for c in e["config"]:
            if not (ROOT / c).exists():
                errors.append(f"tools.toml [{name}]: path {c!r} does not exist")

    for f in files:
        parts = Path(f).parts
        if any(p in deny for p in parts):
            errors.append(f"{f}: denylisted (a tool we do not use)")
        if f in REPO_FILES:
            continue
        owners = covered_by(f, registry)
        if not owners:
            errors.append(f"{f}: not covered by any tools.toml entry")
        elif len(owners) > 1:
            errors.append(f"{f}: covered by several tools.toml entries: {', '.join(owners)}")

        if Path(f).name.startswith(SCAN_SKIP) or f.endswith(SCAN_SKIP):
            continue
        try:
            text = (ROOT / f).read_text()
        except (UnicodeDecodeError, OSError):
            continue
        for label, rx in PATTERNS.items():
            for m in rx.finditer(text):
                line = text.count("\n", 0, m.start()) + 1
                errors.append(f"{f}:{line}: {label}: {m.group(0)}")

    if errors:
        print("\n".join(errors))
        print(f"\n{len(errors)} problem(s)")
        return 1
    print(f"repo checks OK ({len(files)} files, {len(registry)} tools)")
    return 0


def verify_host():
    """Check that each rpm:/standalone: tool in tools.toml is installed here."""
    import shutil
    registry = tomllib.loads((ROOT / "tools.toml").read_text())
    missing = 0
    for name, e in registry.items():
        kind, _, what = e["source"].partition(":")
        if kind == "rpm":
            ok = subprocess.run(["rpm", "-q", what], capture_output=True).returncode == 0
        elif kind == "standalone":
            ok = shutil.which(what) is not None
        else:
            continue
        print(("ok      " if ok else "MISSING ") + f"{name}: {e['source']}")
        missing += not ok
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(verify_host() if "--verify-host" in sys.argv[1:] else main())
