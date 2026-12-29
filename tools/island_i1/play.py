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
parser.add_argument('--timing', action='store_true', help='Skip screenshot readbacks during trials')
parser.add_argument('--headless', action='store_true')
args = parser.parse_args()
if args.channel and args.pair:
    parser.error('Use one client for the channel run.')
folder = args.folder.resolve()
assert (folder / '.i1').is_file() and (folder / 'routes.json').is_file()
clients = []
host = subprocess.Popen(['node', here/'host.mjs', folder], stdout=subprocess.PIPE, text=True)
try:
    port = int(host.stdout.readline())
    print(f'Local harbor on {port}', flush=True)
    for role in (['captain', 'angler'] if args.pair else ['captain']):
        cmd = [args.godot.resolve(), '--path', folder, '--audio-driver', 'Dummy',
               '--log-file', f'i2-{role}.log', '--resolution', '1280x720', '--windowed',
               '--max-fps', '60', 'res://helm.tscn']
        if args.headless:
            cmd.insert(1, '--headless')
        # Simultaneous renderers must not race on the same shader cache.
        profile = str(folder.parent / (folder.name + '-' + role + '-profile'))
        env = dict(os.environ, APPDATA=profile, LOCALAPPDATA=profile,
                   XDG_DATA_HOME=profile, XDG_CACHE_HOME=profile)
        clients.append(subprocess.Popen(cmd + ['--', f'--port={port}', f'--{role}']
                                        + (['--smoke'] if args.smoke else [])
                                        + (['--channel'] if args.channel else [])
                                        + (['--timing'] if args.timing else []), env=env))
    start = time.monotonic()
    while any(client.poll() is None for client in clients):
        if host.poll() is not None or any(c.returncode for c in clients):
            sys.exit('Harbor or client failed')
        if (args.smoke or args.channel) and time.monotonic()-start > 65:
            sys.exit('Smoke test timed out')
        time.sleep(.1)
    if any(c.returncode for c in clients):
        sys.exit('Client failed')
finally:
    for child in [*clients, host]:
        if child.poll() is None:
            child.terminate()
        child.wait()
