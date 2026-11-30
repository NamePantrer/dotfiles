#!/usr/bin/env python3
"""Check every package name in packages/*.txt against archlinux.org and the AUR,
and look for pacman conflicts inside the planned set.

  python3 scripts/check-packages.py           # online check (needs network)

Official packages: https://archlinux.org/packages/search/json/?name=<pkg>
AUR packages:      https://aur.archlinux.org/rpc/v5/info?arg[]=<pkg>
Requests are sequential (archlinux.org rate-limits parallel clients).
"""
from __future__ import annotations

import json
import re
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PKG = ROOT / "packages"
UA = {"User-Agent": "sakura-dotfiles-verify/1.0"}


def read_list(path: Path) -> list[str]:
    out: list[str] = []
    for line in path.read_text(encoding="utf-8").splitlines():
        out += line.split("#", 1)[0].split()
    return out


def get_json(url: str) -> dict:
    for attempt in range(6):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=30) as r:
                return json.loads(r.read().decode())
        except (ValueError, OSError):
            time.sleep(2 + attempt * 3)  # HTML rate-limit page or network hiccup
    raise SystemExit(f"could not fetch {url}")


def bare(dep: str) -> str:
    return re.split(r"[<>=]", dep, maxsplit=1)[0]


def main() -> int:
    official = read_list(PKG / "pacman.txt") + read_list(PKG / "multilib.txt") + read_list(PKG / "security.txt")
    aur = read_list(PKG / "aur.txt") + read_list(PKG / "aur-msi.txt")
    removed = read_list(PKG / "remove-conflicts.txt")
    errors: list[str] = []
    info: dict[str, dict] = {}

    dupes = sorted({p for p in official if official.count(p) > 1})
    if dupes:
        errors.append(f"listed twice: {', '.join(dupes)}")

    print(f"Official packages: {len(set(official))}")
    for i, name in enumerate(sorted(set(official)), 1):
        data = get_json("https://archlinux.org/packages/search/json/?name=" + urllib.parse.quote(name))
        hits = [r for r in data.get("results", []) if r["pkgname"] == name and r["repo"] in ("core", "extra", "multilib")]
        if not hits:
            errors.append(f"not in core/extra/multilib: {name}")
            print(f"  [{i:3}] {name:34} MISSING")
        else:
            r = hits[0]
            info[name] = r
            print(f"  [{i:3}] {name:34} {r['repo']:8} {r['pkgver']}-{r['pkgrel']}")
        time.sleep(0.25)

    print(f"\nAUR packages: {len(aur)}")
    q = "&".join("arg[]=" + urllib.parse.quote(p) for p in aur)
    res = {r["Name"]: r for r in get_json("https://aur.archlinux.org/rpc/v5/info?" + q).get("results", [])}
    for name in aur:
        r = res.get(name)
        if not r:
            errors.append(f"not in the AUR: {name}")
            print(f"  {name:34} MISSING")
            continue
        flag = "  (flagged out-of-date)" if r.get("OutOfDate") else ""
        print(f"  {name:34} {r['Version']}{flag}")
        info[name] = {"conflicts": r.get("Conflicts", []), "provides": r.get("Provides", []), "replaces": r.get("Replaces", [])}
        if name in info and name in official:
            errors.append(f"{name} is both official and AUR")

    # conflicts inside the planned set
    names = set(info)
    provided: dict[str, set[str]] = {}
    for n, r in info.items():
        for p in [n] + [bare(x) for x in r.get("provides", [])]:
            provided.setdefault(p, set()).add(n)
    print("\nConflict check:")
    clashes = 0
    for n, r in sorted(info.items()):
        for c in (bare(x) for x in r.get("conflicts", [])):
            for other in sorted(provided.get(c, set()) - {n}):
                errors.append(f"conflict: {n} conflicts with {c} (provided by {other})")
                clashes += 1
    print(f"  {clashes} conflicting pairs inside the set of {len(names)} packages")

    for p in removed:
        if p in names:
            errors.append(f"{p} is in remove-conflicts.txt but also planned for install")
    print(f"  packages removed first (if installed): {', '.join(removed)}")

    print()
    if errors:
        print("ERRORS:")
        for e in errors:
            print("  -", e)
        print("\nRESULT: FAIL")
        return 1
    print("RESULT: PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
