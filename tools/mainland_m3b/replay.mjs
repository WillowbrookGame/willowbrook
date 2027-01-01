// Replay native physics at 10 Hz with every send offset. No host mutations.
import {mainland} from '../mainland_m3a/land.mjs';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import assert from 'node:assert/strict';
const dir=process.argv[2],land=mainland(dir);
const walks=JSON.parse(readFileSync(join(dir,'traces.json')));
assert.equal(Object.keys(walks).length,7);
for(const [name,path] of Object.entries(walks)){
 let wet=0, bad=0;
 for(let offset=0;offset<6;offset++){
  const p={zone:'town',mainland:true,profile:{platformGear:true,diveIntroduction:true}};
  for(let i=offset;i<path.length;i+=6){
   const [x,y,z,floor,d]=path[i];
   const m={zone:'town',mainland:true,x,y,z,grounded:d===null&&floor};
   if(d!==null){m.coastDepth=d;wet++;}
   const ok=(Math.max(Math.abs(x),Math.abs(z))<=240&&d===null||land.accepts(m))&&land.transition(p,m,i*1000/60);
   if(!ok){
    if(!bad)console.log(name,'first refused at',i,p,m);
    bad++;
    continue;
   }
   if(d===null&&p.coastDepth==null&&land.bank(m))p.lastBank={x,z};
   Object.assign(p,m,{updated:i*1000/60,coastDepth:m.coastDepth});
  }
  assert(p.coastDepth==null,'Stuck in water '+name);
 }
 console.log(name,path.length,'frames',wet,'wet',bad,'rejected');
 assert(wet>0 && !bad);
}
