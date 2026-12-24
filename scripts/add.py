#!/usr/bin/env python3
"""Copy script templates, and everything they require, into a Rojo project.

Each template says where it goes in a "(Rojo: src/...)" header line, and its require() calls name the
other templates it needs, so nothing has to be listed by hand. Existing files are never overwritten
unless --force is given.

Usage:
  add.py --list
  add.py MeleeService Sprint.client --project path/to/game
"""
import argparse
import re
import shutil
import sys
from pathlib import Path

TEMPLATES = Path(__file__).resolve().parent.parent / "templates"
ROJO_PATH = re.compile(r"\(Rojo:\s*(src/[^)\s]+)\)")
REQUIRE = re.compile(r"require\((?:ReplicatedStorage\.Shared|script\.Parent|ServerScriptService\.Server)\.(\w+)\)")
# Templates that are useless without a partner they do not require.
PARTNERS = {"MeleeService": ["Melee.client"], "Melee.client": ["MeleeService"]}
PROJECT_FILES = ["default.project.json", ".luaurc", "selene.toml", "stylua.toml"]
HEADER_LINES = 10


def templates():
    """Name -> (file, destination relative to the project)."""
    found = {}
    for path in sorted(TEMPLATES.glob("*.luau")):
        header = "\n".join(path.read_text(encoding="utf-8").splitlines()[:HEADER_LINES])
        match = ROJO_PATH.search(header)
        if match and "<" not in match.group(1):
            found[path.stem] = (path, match.group(1))
    return found


def description(path):
    for line in path.read_text(encoding="utf-8").splitlines()[:HEADER_LINES]:
        if line.startswith("-- ") and ":" in line:
            return line.split(":", 1)[1].strip()
    return ""


def resolve(names, catalog):
    """Names plus partners, requirements and, for services, the server bootstrap."""
    wanted, queue = [], list(names)
    while queue:
        name = queue.pop(0)
        if name in wanted:
            continue
        wanted.append(name)
        path, destination = catalog[name]
        needs = REQUIRE.findall(path.read_text(encoding="utf-8")) + PARTNERS.get(name, [])
        if destination.startswith("src/server/Services/"):
            needs.append("Main.server")
        queue += [need for need in needs if need in catalog]
    return wanted


def copy(source, target, force):
    if target.exists() and not force:
        return False
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, target)
    return True


def add(names, project, force):
    catalog = templates()
    unknown = [name for name in names if name not in catalog]
    if unknown:
        print(f"Unknown template(s): {', '.join(unknown)}. Run with --list to see them.")
        return 1
    for name in PROJECT_FILES:
        if copy(TEMPLATES / name, project / name, False):
            print(f"  added   {name}")
    for folder in ("src/shared", "src/server", "src/client"):
        (project / folder).mkdir(parents=True, exist_ok=True)
    for name in resolve(names, catalog):
        source, destination = catalog[name]
        state = "added  " if copy(source, project / destination, force) else "kept   "
        print(f"  {state} {destination}")
    print("Next: read the header of each added file and replace example IDs, then run check on the project.")
    return 0


def main():
    parser = argparse.ArgumentParser(description="Copy Luau templates and their requirements into a project.")
    parser.add_argument("names", nargs="*", help="template names without .luau, such as Cooldown or Sprint.client")
    parser.add_argument("--project", default=".", help="project folder (default: current folder)")
    parser.add_argument("--list", action="store_true", help="list the templates")
    parser.add_argument("--force", action="store_true", help="overwrite files that already exist")
    args = parser.parse_args()
    if args.list or not args.names:
        for name, (path, destination) in templates().items():
            print(f"{name:20} {destination:45} {description(path)}")
        return 0
    return add(args.names, Path(args.project), args.force)


if __name__ == "__main__":
    sys.exit(main())
