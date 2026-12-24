#!/usr/bin/env python3
"""Run behaviour tests with the standalone `luau` CLI (from the Luau releases page).

Each tests/*.spec.luau lists the templates it needs with lines such as:
    --@load Signal=templates/Signal.luau
The runner wraps each template in a function that receives fake Roblox globals (tests/mock.luau),
joins everything into one temporary file and runs it. It proves logic, not engine behaviour:
physics, replication and real services still need a Studio playtest.

Usage: python3 tests/run.py [name filter]
"""
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TESTS = ROOT / "tests"
LOAD = re.compile(r"^--@load\s+(\w+)=(\S+)\s*$", re.M)
# Globals a template may use that the mock replaces.
SHADOWED = ["game", "workspace", "script", "require", "task", "os", "warn", "Instance", "Enum", "typeof"]


def wrap(name, path):
    source = (ROOT / path).read_text(encoding="utf-8")
    # Type declarations are legal inside a function body, but `export` is not.
    source = re.sub(r"^export type", "type", source, flags=re.M)
    names = ", ".join(SHADOWED)
    return f"local function __load_{name}(env)\nlocal {names} = {', '.join('env.' + n for n in SHADOWED)}\n{source}\nend\n"


def build(spec):
    text = spec.read_text(encoding="utf-8")
    parts = [(TESTS / "mock.luau").read_text(encoding="utf-8")]
    parts += [wrap(name, path) for name, path in LOAD.findall(text)]
    parts.append(text)
    return "\n".join(parts)


def main():
    luau = shutil.which("luau")
    if not luau:
        print("SKIPPED: the luau CLI is not installed (https://github.com/luau-lang/luau/releases)")
        return 2
    wanted = sys.argv[1] if len(sys.argv) > 1 else ""
    specs = [path for path in sorted(TESTS.glob("*.spec.luau")) if wanted in path.name]
    if not specs:
        print(f"No spec matches {wanted!r}")
        return 1
    failed = 0
    for spec in specs:
        with tempfile.TemporaryDirectory(prefix="rayluau-test-") as temp:
            combined = Path(temp) / "combined.luau"
            combined.write_text(build(spec), encoding="utf-8")
            result = subprocess.run([luau, "combined.luau"], cwd=temp, capture_output=True, text=True, timeout=60)
        ok = result.returncode == 0 and "DONE" in result.stdout
        failed += not ok
        print(f"{'PASS' if ok else 'FAIL'} {spec.name}")
        if not ok:
            print((result.stdout + result.stderr).strip())
    print(f"RESULT: {len(specs) - failed}/{len(specs)} spec files passed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
