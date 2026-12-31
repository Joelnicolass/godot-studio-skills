#!/usr/bin/env python3
"""Checks that every kit can be found: by a person in the READMEs, by an agent in the skills, by the installer.

    python3 tools/check_kits.py

A kit is a folder of addons/ that ends in _kit. The table of skills/godot-kits/SKILL.md says which skill and which
command belong to each one; everything else is checked against it. The skills that end in -direction are checked too:
that they can be found, that they have their files, and that the skills next to them point back
(docs/direction-skills.md).
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TABLE = "skills/godot-kits/SKILL.md"
# An agent may see only the start of a description, so that part has to say what the kit is for.
SEEN_CHARS = 95
MAX_CHARS = 1024
WASTED = ("en un juego Godot", "in a Godot", "para un juego Godot", "for a Godot")
# Installed from another repo.
NOT_HERE = {"agent_kit"}

problems: list[str] = []


def check(ok: bool, message: str) -> None:
    if not ok:
        problems.append(message)


def read(path: str) -> str:
    file = ROOT / path
    return file.read_text(encoding="utf-8") if file.exists() else ""


def description_of(path: str) -> str:
    found = re.search(r"^description:[ \t]*(>-\n(?:[ \t]+.*\n)+|.*\n)", read(path), re.M)
    return " ".join(found.group(1).replace(">-", "", 1).split()).strip('"') if found else ""


def rows() -> list[tuple[str, str, str, str]]:
    """Kit folder, skill, command and example of each row of the table."""
    pattern = r"^\|.*\]\(\.\./([\w-]+)/SKILL\.md\) \| `/([\w-]+)` \|.*\| `addons/((\w+)/[^`]+)` \|$"
    return [(m[4], m[1], m[2], m[3]) for m in re.finditer(pattern, read(TABLE), re.M)]


def check_direction(folder: str) -> None:
    """A direction skill: how something is made to feel, with no addon."""
    text = read(f"skills/{folder}/SKILL.md")
    check(f"](../{folder}/SKILL.md)" in read(TABLE), f"{folder}: no row in {TABLE}")
    for file in ("recipes.md", "discarded.md"):
        check(f"]({file})" in text and (ROOT / "skills" / folder / file).exists(), f"{folder}: no {file}, or no link")
    sections = re.findall(r"^## (\d)\. ", text, re.M)
    check(sections == list("1234567"), f"{folder}: its sections are not the seven of docs/direction-skills.md")
    for near in sorted(set(re.findall(r"\]\(\.\./([\w-]+)/SKILL\.md", text))):
        if not near.endswith(("-kit", "-kits")):
            check(folder in read(f"skills/{near}/SKILL.md"), f"{near}: {folder} names it, and it does not name it back")


def names_in(script: str) -> set[str]:
    return set(re.findall(r"^  ([\w.-]+)$", read(script), re.M))


def main() -> int:
    kits = {path.name for path in (ROOT / "addons").glob("*_kit") if path.is_dir()} - NOT_HERE
    table = rows()
    installer, uninstaller = read("install.sh"), names_in("uninstall.sh")
    for kit in sorted(kits):
        check(any(row[0] == kit for row in table), f"{kit}: no row in {TABLE}")
        check(f'copy_one_addon "$project" "{kit}"' in installer, f"{kit}: install.sh does not copy it")
        check(f"`addons/{kit}/`" in read("README.md"), f"{kit}: no row in README.md")
        check(f"`{kit}`" in read("addons/README.md"), f"{kit}: no row in addons/README.md")
        check(bool(re.search(r'^version="[\d.]+"$', read(f"addons/{kit}/plugin.cfg"), re.M)), f"{kit}: no version")
        for file in ("README.md", "CHANGELOG.md"):
            check((ROOT / "addons" / kit / file).exists(), f"{kit}: no {file}")
    for kit, skill, command, example in table:
        check(kit in kits, f"{TABLE}: {kit} is not in addons/")
        check((ROOT / "addons" / example).exists(), f"{TABLE}: addons/{example} does not exist")
        check((ROOT / f"skills/{skill}/SKILL.md").exists(), f"{kit}: no skill {skill}")
        check((ROOT / f"commands/{command}.md").exists(), f"{kit}: no command /{command}")
        check(f"{command}.md" in uninstaller, f"{kit}: uninstall.sh leaves /{command}")
        check("godot-kits" in read(f"commands/{command}.md"), f"/{command}: does not say where to install from")

    for folder in sorted(path.parent.name for path in (ROOT / "skills").glob("*/SKILL.md")):
        check(folder in names_in("install.sh"), f"{folder}: install.sh does not install it")
        check(folder in uninstaller, f"{folder}: uninstall.sh leaves it")
        text = description_of(f"skills/{folder}/SKILL.md")
        check(0 < len(text) <= MAX_CHARS, f"{folder}: a description of {len(text)} characters (1 to {MAX_CHARS})")
        if folder.endswith("-direction"):
            check_direction(folder)
        if any(row[1] == folder for row in table) or folder.endswith("-direction"):
            start = text[:SEEN_CHARS]
            check(not any(words in start for words in WASTED), f"{folder}: starts with words that say nothing: {start}")

    # From an installed command or agent these links lead nowhere, and a game has no install.sh.
    for folder in ("commands", "agents"):
        for path in sorted((ROOT / folder).glob("*.md")):
            check("](../" not in read(f"{folder}/{path.name}"), f"{folder}/{path.name}: links to a file; name the skill")
    for folder in ("skills", "commands", "agents"):
        for path in sorted((ROOT / folder).rglob("*.md")):
            name = str(path.relative_to(ROOT))
            check(not re.search(r"^\./install\.sh", read(name), re.M), f"{name}: ./install.sh is not in the game")

    for problem in problems:
        print("FAIL", problem)
    print(f"KITS CHECK {'FAIL' if problems else 'PASS'} ({len(kits)} kits, {len(problems)} problems)")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
