"""Copy tracked game dependencies into a disposable project for isolated travel or the opt-in connected game."""
from pathlib import Path
import hashlib
import json
import shutil
import subprocess
import sys
sys.dont_write_bytecode = True
from stage import HERE, GAME, stage

target = Path(sys.argv[1]).resolve()
stage(target)
root = GAME.parent
names = subprocess.check_output(['git','ls-files','-z','game','export_presets.cfg'],cwd=root).decode().split('\0')
for name in names:
    if not name or 'standalone-runtime' in name:
        continue
    src = root/name
    if not src.is_file():
        continue
    dest = target/name
    if not dest.exists() or dest.stat().st_mtime_ns != src.stat().st_mtime_ns:
        dest.parent.mkdir(exist_ok=True,parents=True)
        shutil.copy2(src,dest)
proj = target/'project.godot'
scene = 'voyage_islands.tscn' if '--islands' in sys.argv else 'voyage_cross.tscn' if '--cross' in sys.argv else 'voyage_bay.tscn' if '--bay' in sys.argv else 'voyage_crew.tscn' if '--fleet' in sys.argv else 'voyage.tscn'
proj.write_text(proj.read_text().replace('ocean.tscn',scene).replace('I1 Survey','I7 Islands' if '--islands' in sys.argv else 'I6 Snowbell' if '--cross' in sys.argv else 'I5 Bay' if '--bay' in sys.argv else 'I3 Village')+
                '\ndriver/depth_prepass/enable.web=false\nshading/overrides/force_vertex_shading.web=true\n')
meta = json.loads((target/'inputs.json').read_text())
for src in HERE.glob('voyage*'):
    if not src.is_file():
        continue
    meta['sha256'][src.relative_to(root).as_posix()] = hashlib.sha256(src.read_bytes()).hexdigest()
    if src.suffix in {'.gd','.tscn'} or src.name in {'voyage_ports.json','voyage_basin.json','voyage_shallows.res','voyage_fish.res'}:
        shutil.copy2(src,target/src.name)
for name in ['stage_voyage.py','host.mjs','play.py']:
    src=HERE/name
    meta['sha256'][src.relative_to(root).as_posix()]=hashlib.sha256(src.read_bytes()).hexdigest()
for name in ['town_distance.res','home/neighborhood/street_layout.gd','snowbell/shapes.gd',
             'airfield/strip.glb','airfield/hangar.glb','airfield/tower.glb','airfield/propeller.glb',
             'airfield/courier_0.glb','airfield/pilot_license.gd','snowbell/island_art.gd','snowbell/island.gd','snowbell/race.gd','snowbell/club.gd',
             'network/browser/activity_saves.mjs']:
    meta['sha256']['game/'+name]=hashlib.sha256((GAME/name).read_bytes()).hexdigest()
if '--connected' in sys.argv:
    # Keep routes.json in the stage for the host and replays, outside the Web pack.
    preset = target/'export_presets.cfg'
    filters = preset.read_text()
    preset.write_text(filters.replace('exclude_filter="', 'exclude_filter="routes.json,', 1))
    # Ordinary Web export, kept outside the checkout. Do not copy account
    # stores, an editor profile, untracked files or the server runtime.
    names = subprocess.check_output(
        ['git','ls-files','-z','browser-preview','web-arcade','project.godot',
         'LICENSE','LICENSING.md','THIRD_PARTY_ART.md'], cwd=root).decode().split('\0')
    for name in names:
        if not name:
            continue
        src = root/name
        dest = target/name
        dest.parent.mkdir(exist_ok=True,parents=True)
        shutil.copy2(src,dest)
    # These files are resolved at the project root by the shared beach
    # and rescue scripts. A clean stage must work without a prior ocean build.
    ocean = ['ocean_field.gd', 'ocean_grid.json', 'ocean_pickup.gd']
    for src in [*HERE.glob('connected*'), HERE/'shared_flight.gd', HERE/'flight_controls.gd',
                *(HERE/name for name in ocean)]:
        meta['sha256'][src.relative_to(root).as_posix()] = hashlib.sha256(src.read_bytes()).hexdigest()
        if src.suffix == '.gd' or src.name in ocean:
            shutil.copy2(src,target/src.name)
(target/'inputs.json').write_text(json.dumps(meta,indent=2))
