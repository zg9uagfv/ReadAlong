#!/usr/bin/env python3
import json
import os
from pathlib import Path
import sys


REQUIRED = (
    "poteto-mode", "architect", "swarm", "interrogate", "blast-radius",
    "no-comments", "principle-prove-it-works", "technical-writing", "unslop",
)


def main():
    codex_home = Path(os.environ.get("CODEX_HOME", Path.home() / ".codex"))
    override = os.environ.get("PSTACK_PLUGIN_ROOT")
    roots = [Path(override)] if override else list(
        (codex_home / "plugins/cache/pstack-claude/pstack").glob("*")
    )
    candidates = []
    for root in roots:
        try:
            manifest = json.loads((root / ".codex-plugin/plugin.json").read_text())
            version = tuple(int(part) for part in manifest["version"].split("."))
            if manifest["name"] == "pstack":
                candidates.append((version, root))
        except (OSError, ValueError, KeyError):
            continue
    if not candidates:
        print("FAIL: Codex pstack plugin manifest not found", file=sys.stderr)
        return 1
    version, root = max(candidates)
    print(f"pstack {'.'.join(map(str, version))}: {root}")
    missing = []
    for skill in REQUIRED:
        try:
            if not (root / "skills" / skill / "SKILL.md").read_text().strip():
                missing.append(skill)
        except OSError:
            missing.append(skill)
    if missing:
        print(f"FAIL: missing or unreadable skills: {', '.join(missing)}", file=sys.stderr)
        return 1
    print(f"PASS: {len(REQUIRED)} required skill files are readable")
    print("Agent must also confirm pstack skills are enabled in its session catalog.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
