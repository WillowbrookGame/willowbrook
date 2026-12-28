"""Regenerate the streamed Island sectors from the original Island art."""
from pathlib import Path
import re

root = Path(__file__).parent
parts = re.split(r"(?m)(?=^\[(?:node|ext_resource|sub_resource) )",
                 (root.parent / "beach_scenery.tscn").read_text(encoding="utf8"))
resources = {re.search(r'id="([^"]+)"', p)[1]: p for p in parts
             if p.startswith(("[ext_resource", "[sub_resource"))}


def extract(name, groups):
    nodes = []
    for p in parts:
        if not p.startswith("[node "):
            continue
        match = re.search(r'parent="([^"]+)"', p)
        if not match:
            continue
        path = match[1].split("/")[0]
        if path == ".":
            path = re.search(r'name="([^"]+)"', p)[1]
        if path in groups:
            nodes.append(p)
    body = "".join(nodes)
    used = set()
    while True:
        missing = set(re.findall(r'(?:Ext|Sub)Resource\("([^"]+)"\)', body)) - used
        if not missing:
            break
        used.update(missing)
        body += "".join(resources[k] for k in sorted(missing))
    scene = "[gd_scene format=4]\n\n"
    scene += "".join(p for k, p in resources.items() if k in used)
    scene += f'[node name="{name}" type="Node3D"]\n\n'
    scene += "".join(nodes)
    (root / (name + ".tscn")).write_bytes((scene.rstrip() + "\n").encode())


extract("ArrivalPier", {"FerryPier", "PathToFerry"})
extract("Shoreline", {"Palms", "LoungeAreas"})
extract("IslandServices", {"Shops", "LoanerFishingRod"})
extract("IslandFishing", {"FishingPier"})
extract("IslandCharter", {"CharterDock"})
extract("IslandBoats", {"MooredBoats"})
extract("IslandCove", {"Cove"})
extract("IslandHorizon", {"GannetPoint", "BeachSeabirds"})
