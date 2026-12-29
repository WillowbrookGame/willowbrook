"""Loopback-only Web trial using the same authoritative host as the desktop build."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import argparse
import json
from pathlib import Path
import socket
import subprocess
import threading
import time
from websockets.sync.server import serve
from websockets.exceptions import ConnectionClosed

parser = argparse.ArgumentParser()
parser.add_argument('stage', type=Path)
parser.add_argument('web', type=Path)
parser.add_argument('log', type=Path)
parser.add_argument('--port',type=int,default=18343)
mode=parser.add_mutually_exclusive_group()
mode.add_argument('--pier',action='store_true')
mode.add_argument('--islands',action='store_true')
mode.add_argument('--cross',action='store_true')
mode.add_argument('--bay',action='store_true')
mode.add_argument('--fleet',action='store_true')
args=parser.parse_args()
local='127.0.0.1'
origin=f'http://{local}:{args.port}'
lock=threading.Lock()
def record(data,role):
    with lock, args.log.open('a',encoding='utf8') as out:
        row=[time.time(),data]
        if args.fleet or args.bay or args.cross or args.islands: row.append(role)
        out.write(json.dumps(row,separators=(',',':'))+'\n')

files={'index.js':'application/javascript','index.wasm':'application/wasm','index.pck':'application/octet-stream',
       'index.audio.worklet.js':'application/javascript','index.audio.position.worklet.js':'application/javascript'}
page=b"""<!doctype html><meta name=viewport content="width=device-width,initial-scale=1,user-scalable=no">
<style>body{margin:0;background:#103646;color:white;font:20px system-ui}canvas{position:absolute;inset:0;touch-action:none}p{position:absolute;top:37%;width:100%;text-align:center}</style>
<canvas id="canvas"></canvas><p id="load">Preparing Willowbrook...</p><script src="/index.js"></script>
<script>
window.WillowbrookMovement={padConnected:i=>!!navigator.getGamepads?.()[i]?.connected};
const label=document.getElementById('load');
window.sample=s=>fetch('/trace',{method:'POST',headers:{'X-Role':new URLSearchParams(location.search).has('watch')?'watch':new URLSearchParams(location.search).has('mate')?'mate':'lead'},body:s}).catch(()=>{});
const report=(s)=>{sample(JSON.stringify(['message',performance.now(),String(s).slice(0,600)]))};
window.onerror=report;
const engine=new Engine({executable:"index",canvas:document.getElementById('canvas'),args:["--","--willowbrook-lazy-scene"],
 canvasResizePolicy:2,focusCanvas:true,experimentalVK:true,gdextensionLibs:[],
 onPrint:s=>{if(!s.startsWith("I3 "))report(s)},onPrintError:report});
report('launch');
engine.startGame().then(()=>{label.remove();report('started')}).catch(e=>{label.textContent=String(e);report(e)});
</script>"""
class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        name=self.path.split('?')[0].lstrip('/')
        if self.path=='/?standby':
            data,mime=b'<body style="background:#103646;color:white;font:20px system-ui">Willowbrook | Preparing the charter...</body>','text/html'
        elif name in ['', 'index.html']:
            data,mime=page,'text/html; charset=utf-8'
        elif name in files:
            data,mime=(args.web/name).read_bytes(),files[name]
        else:
            return self.send_error(404)
        self.send_response(200)
        self.send_header('Content-Type',mime)
        self.send_header('Content-Length',str(len(data)))
        self.send_header('Cache-Control','no-store')
        self.end_headers()
        self.wfile.write(data)
    def do_POST(self):
        size=int(self.headers.get('Content-Length','0'))
        if self.path!='/trace' or self.headers.get('Origin')!=origin or not 0<size<100000:
            return self.send_error(400)
        data=json.loads(self.rfile.read(size))
        record(data,self.headers.get('X-Role','lead'))
        self.send_response(204)
        self.end_headers()
    def log_message(self,*a):
        pass

def connect(ws):
    if ws.request.path!='/voyage':
        return
    with socket.create_connection((local,port)) as stream:
        stream.setsockopt(socket.IPPROTO_TCP,socket.TCP_NODELAY,1)
        def snapshots():
            try:
                with stream.makefile() as lines:
                    for line in lines:
                        ws.send(line.strip())
            except (OSError,RuntimeError,ConnectionClosed):
                pass
            finally:
                ws.close()
        threading.Thread(target=snapshots,daemon=True).start()
        try:
            for message in ws:
                if not isinstance(message,str) or '\n' in message: break
                stream.sendall(message.encode()+b'\n')
        except (OSError,ConnectionClosed):
            pass
        finally:
            try:
                stream.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass

host=subprocess.Popen(['node',Path(__file__).with_name('host.mjs'),args.stage,'--islands' if args.islands else '--cross' if args.cross else '--bay' if args.bay else '--fleet' if args.fleet else '--voyage']+(['--pier'] if args.pier else []),stdout=subprocess.PIPE,text=True)
try:
    port=int(host.stdout.readline())
    with serve(connect,local,args.port+1,origins=[origin],max_size=512,compression=None) as ws:
        threading.Thread(target=ws.serve_forever,daemon=True).start()
        with ThreadingHTTPServer((local,args.port),Handler) as http:
            http.timeout=.5
            print(origin,flush=True)
            while not args.log.with_suffix('.stop').exists() and host.poll() is None:
                http.handle_request()
        ws.shutdown()
finally:
    host.terminate()
    host.wait()
