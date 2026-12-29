import {createServer} from 'node:net';
import {Harbor,loadSea,dt} from './helm_world.mjs';

// Desktop transport only. No HTTP endpoints, accounts or shared game process.
const islands=process.argv.includes('--islands');
const cross=islands||process.argv.includes('--cross');
const bay=process.argv.includes('--bay');
const fleet=cross||bay||process.argv.includes('--fleet');
const World=cross?(await import('./voyage_cross.mjs')).Crossing:
  bay?(await import('./voyage_bay.mjs')).Bay:fleet?(await import('./voyage_fleet.mjs')).Fleet:
  process.argv.includes('--voyage')?(await import('./voyage_world.mjs')).Voyage:Harbor;
const harbor=new World(loadSea(process.argv[2],islands,cross));
const peers=new Map();
const server=createServer(socket=>{
  let p=fleet?null:harbor.join();
  if (process.argv.includes('--pier') && harbor.unload) {
    harbor.command(p,{op:'board'});
    harbor.unload();
  }
  if (p) peers.set(socket,p);
  socket.setNoDelay(true);
  socket.setTimeout(6000,()=>socket.destroy());
  socket.on('error',()=>socket.destroy());
  socket.on('close',()=>{
    peers.delete(socket);
    if (p) harbor.leave(p);
  });
  let data='';
  socket.on('data',bytes=>{
    data+=bytes.toString();
    let end;
    while ((end=data.indexOf('\n'))>=0) {
      if (end>512) return socket.destroy();
      let message;
      try { message=JSON.parse(data.slice(0,end)); }
      catch { return socket.destroy(); }
      if (!p) {
        if (message?.op!=='hello') return socket.destroy();
        p=harbor.join(message.key);
        if (!p) return socket.destroy();
        peers.set(socket,p);
      } else harbor.command(p,message);
      data=data.slice(end+1);
    }
    if (data.length>512) socket.destroy();
  });
});
server.listen(0,'127.0.0.1',()=>console.log(server.address().port));
let then=performance.now(), due=0;
setInterval(()=>{
  const now=performance.now();
  due+=Math.min(100,now-then);
  then=now;
  if (due<dt*1000) return;
  while (due>=dt*1000) {
    harbor.advance();
    due-=dt*1000;
  }
  for (const [socket,p] of peers) {
    if (!socket.writable || socket.writableLength>8192) continue;
    const snapshot=harbor.view(p);
    if (fleet) snapshot.ticket=p.key;
    socket.write(JSON.stringify(snapshot)+'\n');
  }
},5);
