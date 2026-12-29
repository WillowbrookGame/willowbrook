"""Run the I2 loopback host and one or two desktop clients in an I1 staging folder."""
from pathlib import Path
import argparse
import os
import subprocess
import sys
import time

here = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument('folder', type=Path)
parser.add_argument('godot', type=Path)
parser.add_argument('--pair', action='store_true')
parser.add_argument('--smoke', action='store_true')
parser.add_argument('--channel', action='store_true')
parser.add_argument('--voyage',action='store_true')
parser.add_argument('--pier',action='store_true')
parser.add_argument('--quick-walk',action='store_true')
parser.add_argument('--roundtrip',action='store_true')
parser.add_argument('--fault',action='store_true')
parser.add_argument('--timing', action='store_true', help='Skip screenshot readbacks during trials')
parser.add_argument('--headless', action='store_true')
args = parser.parse_args()
if args.channel and args.pair:
    parser.error('Use one client for the channel run.')
if (args.pier or args.roundtrip or args.fault or args.quick_walk) and not args.voyage:
    parser.error('Use --voyage for the Snowbell trial.')
if args.voyage and (args.smoke or args.channel or args.pair):
    parser.error('Use one client for I3. I2 has the two-client helm test.')
if args.quick_walk and not (args.roundtrip and args.pier and args.headless):
    parser.error('Quick walk requires --roundtrip --pier --headless.')
folder = args.folder.resolve()
assert (folder / '.i1').is_file() and (folder / 'routes.json').is_file()
clients = []
host = subprocess.Popen(['node', here/'host.mjs', folder]+(['--voyage'] if args.voyage else [])
                        +(['--pier'] if args.pier else []), stdout=subprocess.PIPE, text=True)
try:
    port = int(host.stdout.readline())
    print(f'Local harbor on {port}', flush=True)
    for role in (['captain', 'angler'] if args.pair else ['captain']):
        cmd = [args.godot.resolve(), '--path', folder, '--audio-driver', 'Dummy',
               '--log-file', f'i2-{role}.log', '--resolution', '1280x720', '--windowed',
               '--max-fps', '60', 'res://voyage.tscn' if args.voyage else 'res://helm.tscn']
        if args.headless:
            cmd.insert(1, '--headless')
        if args.quick_walk:
            cmd[cmd.index('--max-fps')+1]='0'
            cmd[1:1]=['--fixed-fps','60']
        # Simultaneous renderers must not race on the same shader cache.
        profile = str(folder.parent / (folder.name + '-' + role + '-profile'))
        env = dict(os.environ, APPDATA=profile, LOCALAPPDATA=profile,
                   XDG_DATA_HOME=profile, XDG_CACHE_HOME=profile)
        clients.append(subprocess.Popen(cmd + ['--', f'--port={port}', f'--{role}']
                                        + (['--smoke'] if args.smoke else [])
                                        + (['--channel'] if args.channel else [])
                                        + (['--timing'] if args.timing else [])
                                        + (['trial'] if args.roundtrip else [])
                                        + (['fault'] if args.fault else [])
                                        + (['pictures'] if args.roundtrip and not args.timing else [])
                                        + (['walk-only'] if args.quick_walk else []), env=env))
    start = time.monotonic()
    while any(client.poll() is None for client in clients):
        if host.poll() is not None or any(c.returncode for c in clients):
            sys.exit('Harbor or client failed')
        if (args.smoke or args.channel) and time.monotonic()-start > 65:
            sys.exit('Smoke test timed out')
        if args.roundtrip and time.monotonic()-start > 205:
            sys.exit('Voyage timed out')
        time.sleep(.1)
    if any(c.returncode for c in clients):
        sys.exit('Client failed')
finally:
    for child in [*clients, host]:
        if child.poll() is None:
            child.terminate()
        child.wait()
