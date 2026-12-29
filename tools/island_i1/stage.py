"""Build a disposable, offline Godot project for the I1 survey and I2 helm."""
from pathlib import Path
import hashlib
import json
import platform
import re
import shutil
import subprocess
import sys

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "game"


def stage(target):
    target.mkdir(exist_ok=True, parents=True)
    if target.is_relative_to(GAME.parent) or (any(target.iterdir()) and not (target / ".i1").exists()):
        raise ValueError("Choose an empty directory outside the repository.")
    (target / ".i1").touch()
    inputs = {}

    def asset(src, dest=None):
        inputs[src.relative_to(GAME.parent).as_posix()] = hashlib.sha256(src.read_bytes()).hexdigest()
        if dest:
            dst = target / dest
            dst.parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(src, dst)
        return src

    for name in ["project.godot", "ocean.gd", "model.gd", "ocean.tscn", "geography.json", "survey.gd"]:
        asset(HERE / name, name)
    for name in ["helm.gd", "helm.tscn"]:
        asset(HERE / name, name)
    for name in ["helm_world.mjs", "host.mjs", "play.py", "test_helm.mjs"]:
        asset(HERE / name)
    for name in ["fishing_progress_preview.mjs", "fishing_catalog_preview.mjs"]:
        asset(GAME / "network/browser" / name)
    asset(HERE / "stage.py")
    asset(HERE / "trial.py", "trial.py")
    for name in ["snowbell/course.gd", "scuba/reef_events.gd", "network/browser/reef_events.json",
                 "network/browser/reef_cargo.json", "network/browser/reef_deep.json"]:
        asset(GAME / name, "game/" + name)
    for model in ["beach_art/charter_boats/island-offshore-charter", "beach_art/charter_boats/island-inshore-charter",
                  "beach_art/deep_sea_charters/deep-sea-charters", "ferry_art/willowbrook-shuttle"]:
        asset(GAME / (model + ".glb"), Path(model).name + ".glb")
    for name in ["snowbell/island_art.gd", "airfield/flight.gd", "airfield/link.gd", "town_scenery.tscn",
                 "beach_scenery.tscn", "beach_runtime.gd", "ferry_link.gd", "scuba/reef_bounds.gd"]:
        asset(GAME / name)
    coast = asset(GAME / "bake_island_coast.gd").read_text(encoding="utf-8").split("const OUTLINE = [")[1].split("]")[0]
    points = [[float(a), float(b)] for a, b in re.findall(r"Vector2\(([^,]+),([^)]+)\)", coast)]
    assert len(points) == 55
    # Match the two rounds in bake_island_coast.gd. FerryLink rotates the Island by PI.
    for _ in range(2):
        points = [[x + (u-x)*t, y + (v-y)*t] for (x,y),(u,v) in zip(points, points[1:]+points[:1]) for t in (.22,.78)]
    (target / "coast.json").write_text(json.dumps([[-5-x,144-z] for x,z in points]))
    meta = dict(base=subprocess.check_output(["git","rev-parse","HEAD"], cwd=HERE, text=True).strip(),
                platform=platform.platform(), python=platform.python_version(), sha256=inputs)
    (target / "inputs.json").write_text(json.dumps(meta, indent=2))


if __name__ == "__main__":
    stage(Path(sys.argv[1]).resolve())
