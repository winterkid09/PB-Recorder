#!/usr/bin/env python3
"""Checks that need no game or plugin manager: python tools/check.py

info.toml lists every script on one line, the changelog has its version, no script uses Console::, no built files are
committed, and the links between the documents work."""
import re
import subprocess
import sys
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUILT = {".dll", ".exe", ".zip", ".7z", ".pak", ".so"}


def problems():
    text = (ROOT / "info.toml").read_text(encoding="utf-8")
    manifest = tomllib.loads(text)
    listed = manifest["script"]["files"]
    scripts = {p.relative_to(ROOT).as_posix() for p in ROOT.rglob("*.as")}
    if not re.search(r"^files = \[.*\]\s*$", text, re.M):
        yield "info.toml: files must be on one line (the plugin manager reads no longer lists)"
    for name in sorted(set(listed) ^ scripts):
        yield f"{name}: " + ("listed in info.toml but missing" if name in listed else "not listed in info.toml")

    version = manifest["meta"]["version"]
    if f"## [{version}]" not in (ROOT / "CHANGELOG.md").read_text(encoding="utf-8"):
        yield f"CHANGELOG.md has no entry for {version}, the version in info.toml"

    for name in sorted(scripts):
        for number, line in enumerate((ROOT / name).read_text(encoding="utf-8").splitlines(), 1):
            if re.search(r"\bConsole\s*::", line):
                yield f"{name}:{number}: uses Console::, which plugins may not"

    tracked = subprocess.run(["git", "ls-files"], cwd=ROOT, capture_output=True, text=True, check=True).stdout.splitlines()
    for name in tracked:
        if Path(name).suffix.lower() in BUILT:
            yield f"{name}: built files don't belong in the repository"

    for page in [*ROOT.glob("*.md"), *ROOT.glob("docs/*.md")]:
        for link in re.findall(r"\]\(([^)#\s]+)[^)]*\)", page.read_text(encoding="utf-8")):
            if "://" not in link and not (page.parent / link).exists():
                yield f"{page.relative_to(ROOT).as_posix()}: links to {link}, which doesn't exist"


found = list(problems())
print("\n".join(found) or "all checks passed")
sys.exit(1 if found else 0)
