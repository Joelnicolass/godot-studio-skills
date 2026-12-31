#!/usr/bin/env python3
"""Checks that the code the skills hand out to be copied into a game loads in an empty project, and does what it says.

    python3 tools/check_skill_code.py [--draw] [path to Godot]

It makes a project in a temporary folder, copies into it every skill's .gd, .gdshader and .gdshaderinc with the kits
they name, imports it and runs tools/skill_code/. With --draw it also opens a small window, in Compatibility and in
Forward+, to compile the shaders and look at what they draw: without it no shader is tried.
"""

import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# The kits that code names.
KITS = ("filter_kit", "grass_kit", "impostor_kit")
KINDS = {".gd", ".gdshader", ".gdshaderinc"}
MAC = "/Applications/Godot.app/Contents/MacOS/Godot"
SETTINGS = """config_version=5

[application]

config/name="Skill code"
config/features=PackedStringArray("4.8")

[display]

window/size/viewport_width=320
window/size/viewport_height=180
"""


def godot() -> str:
    named = [one for one in sys.argv[1:] if not one.startswith("--")]
    return (named or [shutil.which("godot") or MAC])[0]


def run(project: Path, *args: str) -> tuple[int, str]:
    done = subprocess.run([godot(), "--path", str(project), *args], capture_output=True, text=True, timeout=180)
    return done.returncode, done.stdout + done.stderr


def main() -> int:
    if not os.path.exists(godot()):
        print("Godot is not there: give its path.")
        return 1
    with tempfile.TemporaryDirectory(prefix="skill_code_") as folder:
        project = Path(folder)
        (project / "project.godot").write_text(SETTINGS, encoding="utf-8")
        for kit in KITS:
            shutil.copytree(ROOT / "addons" / kit, project / "addons" / kit)
        shutil.copytree(ROOT / "tools" / "skill_code", project / "checks")
        (project / "code").mkdir()
        files = [path for path in sorted((ROOT / "skills").rglob("*")) if path.suffix in KINDS]
        for path in files:
            # In a game they land in one place, so two of the same name would clash there too.
            if (project / "code" / path.name).exists():
                print(f"FAIL {path.name}: two skills hand out a file with this name")
                return 1
            shutil.copy(path, project / "code" / path.name)
        # Some of it does more in a game with a kit, once the slashes of a line are out: that is tried too.
        (project / "code_with_kits").mkdir()
        for path in files:
            if path.suffix != ".gd":
                text = path.read_text(encoding="utf-8").replace("\n//#define WITH_", "\n#define WITH_")
                (project / "code_with_kits" / path.name).write_text(text, encoding="utf-8")
        run(project, "--headless", "--import")
        tries = [("--headless",)]
        if "--draw" in sys.argv:
            tries += [("--rendering-method", "gl_compatibility"), ("--rendering-method", "forward_plus")]
        fails = 0
        for args in tries:
            # Every frame lasts the same, so what moves can be measured.
            code, said = run(project, *args, "--fixed-fps", "60", "--script", "res://checks/check.gd")
            print("\n".join(line for line in said.splitlines() if line.startswith("a hit of")))
            wrong = [line for line in said.splitlines() if "ERROR" in line or line.startswith("FAIL")]
            for line in wrong:
                print(f"{' '.join(args)}: {line}")
            if code != 0 or wrong or "SKILL CODE PASS" not in said:
                fails += 1
                print(f"FAIL {' '.join(args)}")
    print(f"SKILL CODE CHECK {'FAIL' if fails else 'PASS'} ({len(files)} files, {len(tries)} runs)")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
