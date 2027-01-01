// Verify normal walking envelopes at the same 10 Hz as the two peers.
import {readFileSync} from 'node:fs';
import assert from 'node:assert/strict';
import {join} from 'node:path';
import {mainland} from '../mainland_m3a/land.mjs';
const dir=process.argv[2],land=mainland(join(dir,'data'));
for(const name of ['coast','reverse','west','north']){
 const samples=readFileSync(join(dir,name+'.csv'),'utf8').trim().split(/\r?\n/).slice(1);
 let first,prev,errors=0;
 for(const line of samples){
  const [x,y,z,zone,frame]=line.split(',');
  const m={zone,mainland:true,grounded:true,x:+x,y:+y,z:+z};
  assert.equal(zone,'town');
  if(Math.max(Math.abs(x),Math.abs(z))>240&&!land.accepts(m)){
   if(!errors) console.error(name,'first refused sample',line,prev);
   errors++;
  }
  if(prev)assert(Math.hypot(x-prev.x,y-prev.y,z-prev.z)<1.1,frame);
  if(!first)first=m;
  prev=m;
 }
 console.log(name,samples.length,'positions',errors,'rejected');
 assert.equal(errors,0);
 if(name==='coast'||name==='reverse')assert(Math.hypot(first.x-prev.x,first.z-prev.z)<1.5,'incomplete circuit');
 assert(samples.length>(name==='north'?1600:name==='west'?2900:10400));
}
